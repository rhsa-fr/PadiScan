# 09 — Rekomendasi Penanganan Berbasis LLM

Dokumen ini menjelaskan fitur rencana penanganan yang disusun oleh model bahasa
(LLM) melalui Supabase Edge Function. Rencana **tidak lagi ditulis sebagai
`if/else` di kode aplikasi**.

## Alur

```
Flutter (Android / Web)
   │  POST { disease, confidence, severityScore, lesionRatio, ... }
   ▼
Supabase Edge Function  functions/v1/recommend
   │  POST /chat/completions  (format OpenAI-compatible)
   ▼
Provider LLM (OpenAI / OpenRouter / Groq / DeepSeek / ...)
   │  JSON terstruktur
   ▼
Edge Function memvalidasi + menormalkan
   │
   ▼
Aplikasi menampilkan kartu rencana penanganan
```

API key provider **hanya** berada di server (Supabase Secrets). Aplikasi hanya
memegang publishable key Supabase yang memang aman untuk publik.

## 1. Isi secret di Supabase

Dashboard Supabase → **Project Settings → Edge Functions → Secrets**, tambahkan:

| Nama | Wajib | Contoh |
|---|---|---|
| `LLM_API_KEY` | ya | `sk-...` / `sk-or-v1-...` |
| `LLM_MODEL` | ya | `openai/gpt-4o-mini`, `llama-3.3-70b-versatile`, `gemini-2.0-flash-001` |
| `LLM_BASE_URL` | tidak | default `https://api.openai.com/v1` |

Contoh base URL:

- OpenAI: `https://api.openai.com/v1`
- OpenRouter: `https://openrouter.ai/api/v1`
- Groq: `https://api.groq.com/openai/v1`
- DeepSeek: `https://api.deepseek.com/v1`
- Ollama di komputer sendiri: `http://localhost:11434/v1` (hanya untuk pengujian
  lokal; Edge Function tidak dapat menjangkau `localhost` mesin Anda)

Setelah secret diisi, **redeploy tidak diperlukan** — function membaca env saat
request berikutnya.

## 2. Deploy Edge Function

Function sudah dideploy dari MCP dengan nama `recommend` (`verify_jwt: true`).
Untuk deploy ulang setelah mengubah `supabase/functions/recommend/index.ts`:

```powershell
# dari root repo, dengan Supabase CLI yang sudah login
supabase functions deploy recommend --project-ref sqkypjmhisqnqzfjxksq
```

Atau lewat MCP `deploy_edge_function` seperti yang dipakai saat pengembangan.

## 3. Konfigurasi aplikasi

Nilai default sudah diisi di `lib/config/app_config.dart`:

- `SUPABASE_URL`
- `SUPABASE_ANON_KEY` (publishable key)

Bisa ditimpa saat build:

```powershell
flutter build apk --dart-define=SUPABASE_URL=https://xxx.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=sb_publishable_xxx

flutter build web --release --pwa-strategy=none `
  --dart-define=SUPABASE_URL=https://xxx.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=sb_publishable_xxx
```

**Jangan** pernah menaruh `LLM_API_KEY`, service role key, atau token rahasia di
`--dart-define`, source code, atau asset.

## 4. Kontrak request dan respons

Request dari aplikasi:

```json
{
  "disease": "Leaf Blast",
  "confidence": 0.92,
  "severityScore": 2,
  "severityLabel": "Tingkat 2 (Sedang)",
  "lesionRatio": 0.11,
  "qualityPassed": true,
  "isLeaf": true,
  "isSimulated": true,
  "plotName": "Sawah Blok Jatibarang, Indramayu"
}
```

Respons sukses:

```json
{
  "source": "llm",
  "model": "openai/gpt-4o-mini",
  "generatedAt": "2026-11-22T10:00:00.000Z",
  "recommendation": {
    "headline": "...",
    "summary": "...",
    "riskLevel": "sedang",
    "actionWindow": "24-48 jam",
    "immediateActions": ["...", "..."],
    "treatment": [
      { "type": "kimia", "title": "...", "detail": "...", "caution": "..." }
    ],
    "prevention": ["..."],
    "whenToEscalate": "...",
    "disclaimer": "..."
  }
}
```

Kode error:

| Status | Arti |
|---|---|
| `400` | Body bukan JSON / `disease` kosong |
| `503` | `LLM_API_KEY` atau `LLM_MODEL` belum diisi |
| `502` | Provider tidak dapat dihubungi, error provider, atau output tidak valid |

## 5. Perilaku di aplikasi

`RecommendationService.fetch()` memanggil Edge Function. Jika gagal:

1. Layar menampilkan pesan error + tombol **Coba lagi**.
2. Pengguna dapat memilih **Pakai panduan offline**.
3. Panduan offline berasal dari `lib/services/offline_recommendations.dart` dan
   selalu diberi label `PANDUAN OFFLINE` — tidak pernah disajikan sebagai hasil AI.

Rencana yang berhasil disusun disimpan ke `DiagnosisResult.recommendation`, jadi
membuka ulang layar tidak memanggil LLM lagi. Tombol **Susun ulang** memaksa
panggilan baru.

## 6. Keamanan dan batasan

- Function memakai `verify_jwt: true`; tanpa `apikey`/JWT Supabase, request ditolak.
- Prompt meminta bahan aktif dan kisaran dosis, bukan merek dagang, dan meminta
  pengguna mengikuti label produk.
- Output divalidasi: field wajib, panjang teks, jumlah langkah, dan tipe
  penanganan. Output tidak valid ditolak `502`, bukan ditampilkan mentah.
- Belum ada rate limit per pengguna dan belum ada cache di server. Untuk produksi,
  tambahkan rate limit (mis. tabel `ai_usage` + `pg_cron`) dan cache berdasarkan
  hash fitur diagnosis.
- Rencana AI bukan pengganti pengamatan lapangan atau arahan PPL. Disclaimer
  selalu ditampilkan di layar.
- Data yang dikirim ke provider: kelas penyakit, confidence, skor keparahan,
  rasio lesi, dan nama petak. Tidak ada foto yang dikirim.

## 7. Uji cepat

```powershell
$key = "sb_publishable_..."
$body = '{"disease":"Leaf Blast","confidence":0.92,"severityScore":2,"severityLabel":"Tingkat 2 (Sedang)","lesionRatio":0.11,"qualityPassed":true,"isLeaf":true,"isSimulated":true,"plotName":"Jatibarang"}'
Invoke-WebRequest -Uri "https://sqkypjmhisqnqzfjxksq.supabase.co/functions/v1/recommend" `
  -Method POST -Headers @{ apikey = $key; Authorization = "Bearer $key" } `
  -ContentType "application/json" -Body $body
```

Tanpa secret, respons yang diharapkan adalah `503 llm_not_configured`.
