"""Server tiruan Edge Function `recommend` untuk pengujian UI tanpa API key.

Jalankan:
    python tool/ai_stub_server.py

Lalu build aplikasi web dengan:
    flutter build web --release --pwa-strategy=none \
      --dart-define=SUPABASE_URL=http://localhost:8099

Server ini hanya untuk pengembangan. Jangan dipakai di produksi.
"""

from __future__ import annotations

import json
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, HTTPServer

PORT = 8099

RECOMMENDATION = {
    "headline": "Blas daun fase awal: hentikan penyebaran sebelum malai keluar",
    "summary": (
        "Pola bercak pada foto sesuai dengan blas daun stadium awal. Lesi "
        "menutupi sekitar 11% permukaan daun, jadi penanganan masih punya "
        "jendela sempit sebelum infeksi naik ke leher malai. Risiko terbesar "
        "ada pada petak dengan nitrogen tinggi dan kanopi yang lembap."
    ),
    "riskLevel": "sedang",
    "actionWindow": "24–48 jam",
    "immediateActions": [
        "Hentikan pupuk urea untuk sementara, minimal satu aplikasi ke depan.",
        "Tandai titik serangan dan putus aliran air dari petak ini ke petak lain.",
        "Ambil 5–10 daun bergejala untuk memastikan pola belah ketupat dan "
        "menyingkirkan kemungkinan bercak karena hara.",
        "Siapkan fungisida trisiklazol atau difenokonazol sesuai label, lalu "
        "semprot pada pagi atau sore hari.",
    ],
    "treatment": [
        {
            "type": "kimia",
            "title": "Fungisida sistemik dosis label",
            "detail": (
                "Gunakan trisiklazol atau difenokonazol sesuai dosis pada label. "
                "Arahkan semprotan ke bagian bawah daun dan pastikan seluruh "
                "kanopi terbasahi merata, bukan hanya titik bercak."
            ),
            "caution": (
                "Jangan mencampur lebih dari dua bahan aktif. Patuhi interval "
                "sebelum panen dan rotasi bahan aktif agar tidak membangun "
                "resistensi."
            ),
        },
        {
            "type": "kultur",
            "title": "Seimbangkan nitrogen dengan kalium",
            "detail": (
                "Kurangi nitrogen dan tambahkan kalium sesuai rekomendasi "
                "setempat. Jaringan daun yang terlalu lunak akibat nitrogen "
                "berlebih lebih mudah ditembus jamur."
            ),
        },
        {
            "type": "air",
            "title": "Pengairan berselang 2–3 hari",
            "detail": (
                "Keringkan petak sebentar lalu genangi kembali secara bergilir. "
                "Tujuannya menurunkan kelembapan kanopi, terutama pada sore hari."
            ),
        },
    ],
    "prevention": [
        "Gunakan varietas yang lebih tahan blas bila tersedia di wilayah Anda.",
        "Musnahkan jerami dan sisa tanaman terinfeksi, jangan dibiarkan di pematang.",
        "Atur jarak tanam agar kanopi cepat kering setelah hujan.",
    ],
    "whenToEscalate": (
        "Hubungi PPL bila bercak muncul di leher malai, meluas lebih dari 10% "
        "dalam 3 hari, atau tanaman mulai mengering meski sudah diaplikasi."
    ),
    "disclaimer": (
        "Rencana ini disusun otomatis dari foto dan skor keparahan. Bukan "
        "pengganti pengamatan lapangan. Ikuti label produk dan konsultasikan "
        "dosis dengan PPL setempat."
    ),
}


RECOMMENDATION_BACTERIAL = {
    "headline": "Hawar daun bakteri: putus aliran air, bukan dengan fungisida",
    "summary": (
        "Lesi memanjang dari tepi daun dengan warna kuning keputihan sesuai "
        "pola hawar daun bakteri. Karena penyebarannya lewat air, langkah "
        "pertama adalah mengisolasi petak, bukan menyemprot fungisida."
    ),
    "riskLevel": "tinggi",
    "actionWindow": "24 jam",
    "immediateActions": [
        "Pastikan gejala: lesi memanjang dari tepi daun, bukan bercak bulat.",
        "Tutup saluran keluar petak ini agar air tidak mengalir ke petak sehat.",
        "Kurangi urea sekitar 30% dari dosis biasa untuk satu aplikasi.",
        "Cabut dan musnahkan daun yang paling parah, jangan ditumpuk di pematang.",
    ],
    "treatment": [
        {
            "type": "kimia",
            "title": "Bakterisida berbasis tembaga",
            "detail": (
                "Gunakan tembaga hidroksida atau oksitetrasiklin sesuai label. "
                "Aplikasi pagi hari saat stomata terbuka dan angin tenang."
            ),
            "caution": (
                "Fungisida biasa tidak efektif terhadap bakteri. Jangan campur "
                "tembaga dengan bahan bersifat asam."
            ),
        },
        {
            "type": "kultur",
            "title": "Sanitasi dan isolasi",
            "detail": (
                "Buang daun bergejala berat dan bersihkan alat sebelum pindah "
                "petak. Bakteri mudah terbawa air, lumpur, dan alat."
            ),
        },
        {
            "type": "air",
            "title": "Keringkan petak terinfeksi",
            "detail": (
                "Hentikan penggenangan sementara dan hindari aliran bersama "
                "dengan petak sehat. Genangi kembali setelah 3–4 hari."
            ),
        },
    ],
    "prevention": [
        "Gunakan benih sehat dan varietas yang lebih tahan hawar bakteri.",
        "Hindari luka daun saat penyiangan dan pemupukan.",
        "Bersihkan saluran irigasi dari lumpur dan sisa tanaman.",
    ],
    "whenToEscalate": (
        "Hubungi PPL bila anakan muda layu mendadak atau gejala muncul "
        "serentak pada banyak rumpun."
    ),
    "disclaimer": (
        "Rencana ini disusun otomatis dari foto dan skor keparahan. Bukan "
        "pengganti pengamatan lapangan. Ikuti label produk dan konsultasikan "
        "dosis dengan PPL setempat."
    ),
}


def plan_for(disease: str) -> dict:
    d = disease.lower()
    if "kresek" in d or "bakteri" in d or "bacterial" in d:
        return RECOMMENDATION_BACTERIAL
    return RECOMMENDATION


class Handler(BaseHTTPRequestHandler):
    def _cors(self) -> None:
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header(
            "Access-Control-Allow-Headers",
            "authorization, x-client-info, apikey, content-type",
        )
        self.send_header("Access-Control-Allow-Methods", "POST, OPTIONS")

    def do_OPTIONS(self) -> None:  # noqa: N802
        self.send_response(204)
        self._cors()
        self.end_headers()

    def do_POST(self) -> None:  # noqa: N802
        if not self.path.endswith("/functions/v1/recommend"):
            self.send_response(404)
            self._cors()
            self.end_headers()
            return

        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(length) if length else b"{}"
        try:
            payload = json.loads(raw)
        except json.JSONDecodeError:
            payload = {}

        disease = payload.get("disease", "Leaf Blast")
        body = json.dumps(
            {
                "source": "llm",
                "model": "stub-model (dev)",
                "generatedAt": datetime.now(timezone.utc).isoformat(),
                "recommendation": plan_for(disease),
            }
        ).encode()

        self.send_response(200)
        self._cors()
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, fmt: str, *args: object) -> None:
        print("[stub]", fmt % args)


if __name__ == "__main__":
    print(f"Rekomendasi stub aktif di http://localhost:{PORT}/functions/v1/recommend")
    HTTPServer(("0.0.0.0", PORT), Handler).serve_forever()
