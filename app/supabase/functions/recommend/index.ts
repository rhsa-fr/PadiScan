// Edge Function: recommend
// Menyusun rencana penanganan padi dari hasil diagnosis CNN + fitur CV.
// Provider LLM bersifat OpenAI-compatible (OpenAI, OpenRouter, Groq, DeepSeek, dll).
//
// Variabel lingkungan yang wajib diisi lewat Dashboard Supabase:
//   LLM_API_KEY   - API key provider
//   LLM_MODEL     - nama model, mis. "google/gemini-2.0-flash-001"
//   LLM_BASE_URL  - opsional, default https://api.openai.com/v1

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: {
      ...CORS_HEADERS,
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });

type DiagnosisInput = {
  disease: string;
  confidence: number;
  severityScore: number;
  severityLabel: string;
  lesionRatio: number;
  qualityPassed: boolean;
  isLeaf: boolean;
  isSimulated: boolean;
  plotName: string;
};

type Treatment = {
  type: "kimia" | "biologi" | "kultur" | "air";
  title: string;
  detail: string;
  caution?: string;
};

type Recommendation = {
  headline: string;
  summary: string;
  riskLevel: "rendah" | "sedang" | "tinggi";
  actionWindow: string;
  immediateActions: string[];
  treatment: Treatment[];
  prevention: string[];
  whenToEscalate: string;
  disclaimer: string;
};

const clamp = (value: unknown, max: number): string =>
  typeof value === "string" ? value.trim().slice(0, max) : "";

const asStringArray = (value: unknown, max: number, limit: number): string[] => {
  if (!Array.isArray(value)) return [];
  return value
    .map((item) => clamp(item, max))
    .filter((item) => item.length > 0)
    .slice(0, limit);
};

function normalize(raw: unknown, input: DiagnosisInput): Recommendation | null {
  if (!raw || typeof raw !== "object") return null;
  const data = raw as Record<string, unknown>;

  const headline = clamp(data.headline, 140);
  const summary = clamp(data.summary, 700);
  const actionWindow = clamp(data.actionWindow, 80);
  const whenToEscalate = clamp(data.whenToEscalate, 400);

  const riskRaw = clamp(data.riskLevel, 12).toLowerCase();
  const riskLevel = riskRaw === "tinggi" || riskRaw === "sedang" || riskRaw === "rendah"
    ? riskRaw
    : input.severityScore >= 3
      ? "tinggi"
      : input.severityScore >= 1
        ? "sedang"
        : "rendah";

  const immediateActions = asStringArray(data.immediateActions, 260, 6);
  const prevention = asStringArray(data.prevention, 260, 4);

  const treatmentRaw = Array.isArray(data.treatment) ? data.treatment : [];
  const allowedTypes = new Set(["kimia", "biologi", "kultur", "air"]);
  const treatment: Treatment[] = treatmentRaw
    .map((item) => {
      if (!item || typeof item !== "object") return null;
      const row = item as Record<string, unknown>;
      const type = clamp(row.type, 12).toLowerCase();
      const title = clamp(row.title, 90);
      const detail = clamp(row.detail, 500);
      if (!title || !detail) return null;
      const parsed: Treatment = {
        type: (allowedTypes.has(type) ? type : "kultur") as Treatment["type"],
        title,
        detail,
      };
      const caution = clamp(row.caution, 300);
      if (caution) parsed.caution = caution;
      return parsed;
    })
    .filter((item): item is Treatment => item !== null)
    .slice(0, 5);

  // Kontrak minimum supaya UI tidak pernah menerima kartu kosong.
  if (!headline || !summary || immediateActions.length < 2 || treatment.length < 1) {
    return null;
  }

  return {
    headline,
    summary,
    riskLevel,
    actionWindow: actionWindow || "Pantau 24–72 jam",
    immediateActions,
    treatment,
    prevention,
    whenToEscalate:
      whenToEscalate ||
      "Hubungi PPL atau BPP setempat bila gejala meluas ke petak lain dalam 3 hari.",
    disclaimer:
      "Rencana ini disusun otomatis oleh AI dari hasil foto dan skor keparahan. " +
      "Bukan pengganti pengamatan lapangan. Ikuti label produk dan konsultasikan " +
      "dosis pestisida dengan PPL setempat.",
  };
}

function buildPrompt(input: DiagnosisInput): string {
  return [
    "Susun rencana penanganan penyakit daun padi dalam Bahasa Indonesia.",
    "",
    "DATA DIAGNOSIS:",
    `- Kelas terdeteksi: ${input.disease}`,
    `- Keyakinan model: ${(input.confidence * 100).toFixed(1)}%`,
    `- Skor keparahan: ${input.severityScore}/4 (${input.severityLabel})`,
    `- Rasio luas lesi: ${(input.lesionRatio * 100).toFixed(2)}% dari luas daun`,
    `- Kualitas citra lolos quality gate: ${input.qualityPassed ? "ya" : "tidak"}`,
    `- Objek terverifikasi sebagai daun: ${input.isLeaf ? "ya" : "tidak"}`,
    `- Mode prediksi: ${input.isSimulated ? "simulasi CV di browser (bukan CNN)" : "inferensi CNN TFLite"}`,
    `- Lokasi petak: ${input.plotName}`,
    "",
    "ATURAN:",
    "1. Balas HANYA objek JSON valid, tanpa markdown, tanpa penjelasan di luar JSON.",
    "2. Bahasa Indonesia, ringkas, praktis untuk petani. Maksimal 6 kalimat per bagian.",
    "3. Jangan mengarang merek dagang. Sebut bahan aktif dan kisaran dosis umum, lalu minta pengguna mengikuti label produk.",
    "4. Jangan menyarankan bahan terlarang atau dosis di atas label.",
    "5. Jika mode prediksi simulasi, tulis di summary bahwa kelas perlu diverifikasi ulang.",
    "6. Sertakan langkah diagnosis ulang (amati gejala, cek hama, cek hara) bila relevan.",
    "",
    "SKEMA JSON:",
    "{",
    '  "headline": "judul singkat, maksimal 90 karakter",',
    '  "summary": "2-3 kalimat: apa yang terdeteksi, seberapa parah, risiko utama",',
    '  "riskLevel": "rendah | sedang | tinggi",',
    '  "actionWindow": "mis. 24-48 jam",',
    '  "immediateActions": ["3-5 langkah hari ini, berurutan"],',
    '  "treatment": [',
    '    {"type":"kimia|biologi|kultur|air","title":"...","detail":"...","caution":"opsional"}',
    "  ],",
    '  "prevention": ["2-4 langkah pencegahan musim ini"],',
    '  "whenToEscalate": "kapan harus hubungi PPL / BPP",',
    '  "disclaimer": "satu kalimat peringatan"',
    "}",
  ].join("\n");
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS_HEADERS });
  }
  if (req.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }

  const apiKey = Deno.env.get("LLM_API_KEY");
  const model = Deno.env.get("LLM_MODEL");
  const baseUrl = (Deno.env.get("LLM_BASE_URL") ?? "https://api.openai.com/v1")
    .replace(/\/+$/, "");

  if (!apiKey || !model) {
    return json(
      {
        error: "llm_not_configured",
        message:
          "Edge Function belum punya LLM_API_KEY / LLM_MODEL. " +
          "Set lewat Dashboard Supabase > Project Settings > Edge Functions > Secrets.",
      },
      503,
    );
  }

  let input: DiagnosisInput;
  try {
    const body = await req.json();
    const disease = clamp(body?.disease, 120);
    if (!disease) return json({ error: "disease_required" }, 400);

    input = {
      disease,
      confidence: Math.min(Math.max(Number(body?.confidence) || 0, 0), 1),
      severityScore: Math.min(Math.max(Math.round(Number(body?.severityScore) || 0), 0), 4),
      severityLabel: clamp(body?.severityLabel, 60) || "Tidak diketahui",
      lesionRatio: Math.min(Math.max(Number(body?.lesionRatio) || 0, 0), 1),
      qualityPassed: body?.qualityPassed !== false,
      isLeaf: body?.isLeaf !== false,
      isSimulated: body?.isSimulated === true,
      plotName: clamp(body?.plotName, 120) || "Petak sawah",
    };
  } catch {
    return json({ error: "invalid_json" }, 400);
  }

  const callLlm = (jsonMode: boolean) =>
    fetch(`${baseUrl}/chat/completions`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${apiKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        model,
        temperature: 0.35,
        max_tokens: 1100,
        ...(jsonMode ? { response_format: { type: "json_object" } } : {}),
        messages: [
          {
            role: "system",
            content:
              "Anda ahli patologi tanaman padi dan penyuluh pertanian berpengalaman di Indonesia. " +
              "Anda selalu menjawab dengan JSON valid sesuai skema yang diminta, tanpa markdown.",
          },
          { role: "user", content: buildPrompt(input) },
        ],
      }),
      signal: AbortSignal.timeout(25_000),
    });

  let upstream: Response;
  try {
    upstream = await callLlm(true);

    // Sebagian provider OpenAI-compatible belum mendukung response_format.
    // Ulangi sekali tanpa JSON mode sebelum menyerah.
    if (!upstream.ok && (upstream.status === 400 || upstream.status === 422)) {
      const detail = await upstream.text();
      console.error("LLM JSON mode ditolak", upstream.status, detail.slice(0, 300));
      upstream = await callLlm(false);
    }
  } catch (error) {
    console.error("LLM request failed", error);
    return json({ error: "llm_unreachable" }, 502);
  }

  if (!upstream.ok) {
    const detail = await upstream.text();
    console.error("LLM status", upstream.status, detail.slice(0, 500));
    return json({ error: "llm_error", status: upstream.status }, 502);
  }

  let content = "";
  try {
    const payload = await upstream.json();
    content = payload?.choices?.[0]?.message?.content ?? "";
  } catch {
    return json({ error: "llm_empty_response" }, 502);
  }

  const cleaned = content
    .replace(/^```(?:json)?/i, "")
    .replace(/```$/i, "")
    .trim();

  // Model gratis kadang menambahkan kalimat pembuka/penutup. Ambil blok
  // objek JSON pertama sebelum menyerah.
  const candidates = [cleaned];
  const start = cleaned.indexOf("{");
  const end = cleaned.lastIndexOf("}");
  if (start !== -1 && end > start) {
    candidates.push(cleaned.slice(start, end + 1));
  }

  let parsed: unknown;
  let parseError = true;
  for (const candidate of candidates) {
    try {
      parsed = JSON.parse(candidate);
      parseError = false;
      break;
    } catch {
      // Coba kandidat berikutnya.
    }
  }

  if (parseError) {
    console.error("Unparseable LLM output", cleaned.slice(0, 500));
    return json({ error: "invalid_model_output" }, 502);
  }

  const recommendation = normalize(parsed, input);
  if (!recommendation) {
    return json({ error: "incomplete_model_output" }, 502);
  }

  return json({
    source: "llm",
    model,
    generatedAt: new Date().toISOString(),
    recommendation,
  });
});
