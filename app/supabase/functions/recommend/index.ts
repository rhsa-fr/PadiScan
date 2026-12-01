// Edge Function: recommend
// Menyusun rencana penanganan padi dari hasil diagnosis CNN + fitur CV.
// Provider LLM bersifat OpenAI-compatible (OpenAI, OpenRouter, Groq, DeepSeek, dll).
//
// Variabel lingkungan yang wajib diisi lewat Dashboard Supabase:
//   LLM_API_KEY   - API key provider
//   LLM_MODEL     - nama model, mis. "google/gemini-2.0-flash-001"
//   LLM_BASE_URL  - opsional, default https://api.openai.com/v1
//   ALLOWED_ORIGIN - opsional, origin web yang diizinkan; default "*"

const CORS_HEADERS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

// Origin default tetap "*" supaya deployment web yang sudah jalan tidak putus;
// isi ALLOWED_ORIGIN bila ingin membatasi ke satu origin.
const corsHeaders = (): Record<string, string> => ({
  ...CORS_HEADERS,
  "Access-Control-Allow-Origin": Deno.env.get("ALLOWED_ORIGIN") ?? "*",
});

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders(),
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
  /// null bila model tidak menyebutkannya; UI menyembunyikan bagian tersebut.
  actionWindow: string | null;
  immediateActions: string[];
  treatment: Treatment[];
  prevention: string[];
  /// null bila model tidak menyebutkannya; UI menyembunyikan bagian tersebut.
  whenToEscalate: string | null;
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

// null (bukan string kosong) supaya klien bisa membedakan "tidak disebut model"
// dari "model memberi teks".
const optionalText = (value: unknown, max: number): string | null => {
  const text = clamp(value, max);
  return text.length > 0 ? text : null;
};

// Model bebas menyalin takaran dan merek dari data latihnya. Satu pelanggaran
// membatalkan seluruh rencana: rencana yang separuh aman justru lebih
// berbahaya daripada tidak ada rencana sama sekali.
const DOSE_PATTERN = /\d+(?:[.,]\d+)?\s*(ml|l|liter|gram|gr|g|kg|cc)\b/i;
const ABSOLUTE_PATTERN = /pasti\s+(sembuh|berhasil|hilang)|dijamin|100\s*%/i;
const BRAND_PATTERN = /\b(roundup|gramoxone|dursban|antracol|furadan|regent|amistartop)\b/i;
const PESTICIDE_PATTERN = /semprot|pestisida|fungisida|insektisida|bakterisida/i;

const hasUnsafeClaim = (text: string): boolean =>
  DOSE_PATTERN.test(text) ||
  ABSOLUTE_PATTERN.test(text) ||
  BRAND_PATTERN.test(text);

const isHealthyDiagnosis = (input: DiagnosisInput): boolean =>
  /sehat|healthy/i.test(input.disease) || input.severityScore === 0;

function normalize(raw: unknown, input: DiagnosisInput): Recommendation | null {
  if (!raw || typeof raw !== "object") return null;
  const data = raw as Record<string, unknown>;

  const headline = clamp(data.headline, 140);
  const summary = clamp(data.summary, 700);
  const actionWindow = optionalText(data.actionWindow, 80);
  const whenToEscalate = optionalText(data.whenToEscalate, 400);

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

  const guardedText = [
    headline,
    summary,
    ...immediateActions,
    ...prevention,
    ...treatment.flatMap((item) => [item.detail, item.caution ?? ""]),
  ];
  const unsafeText = guardedText.find(hasUnsafeClaim);
  if (unsafeText !== undefined) {
    console.error("Model output ditolak: klaim berbahaya", unsafeText.slice(0, 200));
    return null;
  }

  // Diagnosis sehat tidak boleh berakhir dengan jadwal penyemprotan.
  if (isHealthyDiagnosis(input)) {
    const pesticide = treatment.find((item) => PESTICIDE_PATTERN.test(item.detail));
    if (pesticide) {
      console.error(
        "Model output ditolak: pestisida untuk diagnosis sehat",
        pesticide.detail.slice(0, 200),
      );
      return null;
    }
  }

  return {
    headline,
    summary,
    riskLevel,
    actionWindow,
    immediateActions,
    treatment,
    prevention,
    whenToEscalate,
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
    "3. Jangan menulis angka dosis atau takaran apa pun (ml, liter, gram, kg, cc). Sebut hanya nama bahan aktif, lalu minta pengguna mengikuti label produk dan berkonsultasi dengan PPL.",
    "4. Jangan mengarang merek dagang, dan jangan menyarankan bahan terlarang atau takaran di atas label.",
    "5. Dilarang klaim pasti: jangan tulis kata pasti sembuh, dijamin, atau 100%.",
    "6. Bila kelas diagnosis sehat atau skor keparahan 0, jangan menyarankan aplikasi pestisida apa pun. Cukup pemantauan dan pencegahan.",
    "7. Isi actionWindow dan whenToEscalate hanya bila yakin dari data yang diberikan. Bila tidak, tulis null; jangan mengarang jendela waktu atau ambang eskalasi.",
    "8. Jika mode prediksi simulasi, tulis di summary bahwa kelas perlu diverifikasi ulang.",
    "9. Sertakan langkah diagnosis ulang (amati gejala, cek hama, cek hara) bila relevan.",
    "",
    "SKEMA JSON:",
    "{",
    '  "headline": "judul singkat, maksimal 90 karakter",',
    '  "summary": "2-3 kalimat: apa yang terdeteksi, seberapa parah, risiko utama",',
    '  "riskLevel": "rendah | sedang | tinggi",',
    '  "actionWindow": "mis. 24-48 jam, atau null bila tidak yakin",',
    '  "immediateActions": ["3-5 langkah hari ini, berurutan"],',
    '  "treatment": [',
    '    {"type":"kimia|biologi|kultur|air","title":"...","detail":"...","caution":"opsional"}',
    "  ],",
    '  "prevention": ["2-4 langkah pencegahan musim ini"],',
    '  "whenToEscalate": "kapan harus hubungi PPL / BPP, atau null bila tidak yakin",',
    '  "disclaimer": "satu kalimat peringatan"',
    "}",
  ].join("\n");
}

// Penghitung per-isolate: cukup untuk menahan satu klien yang membanjiri
// fungsi ini dari satu IP. Bukan kuota global, dan reset saat isolate dingin.
const RATE_LIMIT_MAX = 10;
const RATE_LIMIT_WINDOW_MS = 60_000;
const rateHits = new Map<string, { count: number; resetAt: number }>();

const clientIp = (req: Request): string => {
  const forwarded = req.headers.get("x-forwarded-for") ?? "";
  const first = forwarded.split(",")[0]?.trim() ?? "";
  return first || req.headers.get("x-real-ip")?.trim() || "unknown";
};

const isRateLimited = (ip: string): boolean => {
  const now = Date.now();
  const entry = rateHits.get(ip);
  if (!entry || now >= entry.resetAt) {
    if (rateHits.size > 1000) {
      for (const [key, value] of rateHits) {
        if (now >= value.resetAt) rateHits.delete(key);
      }
    }
    rateHits.set(ip, { count: 1, resetAt: now + RATE_LIMIT_WINDOW_MS });
    return false;
  }
  entry.count += 1;
  return entry.count > RATE_LIMIT_MAX;
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders() });
  }
  if (req.method !== "POST") {
    return json({ error: "method_not_allowed" }, 405);
  }

  // Dibatasi sebelum panggilan LLM supaya biaya token tidak ikut terbakar.
  if (isRateLimited(clientIp(req))) {
    return json({ error: "rate_limited", retryAfterSeconds: 60 }, 429);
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
