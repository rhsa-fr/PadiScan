import '../models/diagnosis_result.dart';
import '../models/recommendation.dart';

/// Panduan dasar yang selalu tersedia tanpa jaringan.
///
/// Dipakai saat Edge Function belum dikonfigurasi, offline, atau gagal.
/// Kontennya sengaja diberi label `offline` agar tidak pernah disajikan
/// sebagai hasil model bahasa.
class OfflineRecommendations {
  const OfflineRecommendations._();

  static String _severityPhrase(DiagnosisResult result) {
    switch (result.severityScore) {
      case 0:
        return 'Tidak ada lesi berarti pada daun yang dipindai.';
      case 1:
        return 'Lesi masih ringan, tetapi perlu dipantau agar tidak meluas.';
      case 2:
        return 'Lesi sudah sedang dan berpotensi menurunkan hasil bila dibiarkan.';
      case 3:
        return 'Lesi tergolong berat; penanganan perlu dilakukan segera.';
      default:
        return 'Lesi sangat berat; risiko kehilangan hasil tinggi bila tindakan ditunda.';
    }
  }

  static RiskLevel _risk(DiagnosisResult result) {
    if (result.severityScore >= 3) return RiskLevel.tinggi;
    if (result.severityScore >= 1) return RiskLevel.sedang;
    return RiskLevel.rendah;
  }

  static Recommendation forResult(DiagnosisResult result) {
    final disease = result.predictedClass.toLowerCase();
    final risk = _risk(result);
    final summary =
        '${_severityPhrase(result)} Luas lesi terukur ${(result.lesionRatio * 100).toStringAsFixed(1)}% '
        'dari area daun. Panduan ini disusun dari aturan dasar, bukan dari model bahasa.';

    if (disease.contains('sehat') || disease.contains('healthy')) {
      return Recommendation(
        headline: 'Daun sehat, pertahankan pengelolaan yang ada',
        summary:
            'Tidak ditemukan gejala penyakit berarti pada sampel ini. '
            'Pengamatan rutin tetap penting karena gejala awal sering belum terlihat.',
        riskLevel: RiskLevel.rendah,
        actionWindow: 'Pantau 7 hari',
        immediateActions: const [
          'Catat tanggal pemindaian dan lokasi petak agar tren mudah dilacak.',
          'Periksa 10–15 rumpun lain di sekitar titik pemindaian, bukan hanya satu daun.',
          'Bersihkan gulma dan sisa jerami yang menempel di pematang.',
        ],
        treatment: const [
          TreatmentStep(
            kind: TreatmentKind.kultur,
            title: 'Pemupukan berimbang',
            detail:
                'Pertahankan dosis N-P-K sesuai umur tanaman. Hindari menambah urea '
                'hanya karena daun terlihat pucat tanpa cek hara.',
          ),
          TreatmentStep(
            kind: TreatmentKind.air,
            title: 'Pengairan teratur',
            detail:
                'Jaga genangan dangkal dan sirkulasi air. Hindari menggenang terus '
                'menerus karena meningkatkan kelembapan kanopi.',
          ),
        ],
        prevention: const [
          'Gunakan varietas dan benih yang jelas asalnya.',
          'Lakukan pengamatan mingguan pada pagi hari saat embun masih ada.',
        ],
        whenToEscalate:
            'Hubungi PPL bila muncul bercak baru, daun menguning, atau tanaman mengering '
            'tanpa sebab yang jelas dalam 7 hari ke depan.',
        disclaimer:
            'Panduan dasar bawaan aplikasi. Bukan pengganti pengamatan lapangan.',
        source: 'offline',
        generatedAt: DateTime.now(),
      );
    }

    if (disease.contains('blas') || disease.contains('blast')) {
      return Recommendation(
        headline: 'Blas daun: tekan penyebaran sebelum fase malai',
        summary: summary,
        riskLevel: risk,
        actionWindow: risk == RiskLevel.tinggi ? '24 jam' : '24–48 jam',
        immediateActions: const [
          'Hentikan pupuk urea atau nitrogen tinggi untuk sementara.',
          'Tandai titik serangan dan jangan mengalirkan air dari petak itu ke petak lain.',
          'Ambil 5–10 daun bergejala untuk memastikan pola bercak belah ketupat.',
          'Siapkan fungisida berbahan aktif trisiklazol atau difenokonazol sesuai label.',
        ],
        treatment: const [
          TreatmentStep(
            kind: TreatmentKind.kimia,
            title: 'Fungisida sistemik',
            detail:
                'Aplikasikan trisiklazol atau difenokonazol sesuai dosis pada label. '
                'Semprot pagi atau sore, arahkan ke bagian bawah daun.',
            caution:
                'Jangan mencampur lebih dari dua bahan aktif. Patuhi interval '
                'sebelum panen pada label.',
          ),
          TreatmentStep(
            kind: TreatmentKind.kultur,
            title: 'Kurangi nitrogen, tambah kalium',
            detail:
                'Nitrogen berlebih membuat daun lunak dan mudah terinfeksi. '
                'Tambahkan kalium sesuai rekomendasi setempat untuk memperkuat jaringan.',
          ),
          TreatmentStep(
            kind: TreatmentKind.air,
            title: 'Pengairan berselang',
            detail:
                'Keringkan petak 2–3 hari lalu genangi kembali secara bergilir untuk '
                'menurunkan kelembapan kanopi.',
          ),
        ],
        prevention: const [
          'Gunakan varietas yang tahan blas bila tersedia di wilayah Anda.',
          'Musnahkan jerami dan sisa tanaman terinfeksi, jangan dibiarkan di pematang.',
          'Hindari jarak tanam terlalu rapat agar kanopi cepat kering.',
        ],
        whenToEscalate:
            'Segera hubungi PPL bila bercak menyebar ke leher malai, atau meluas '
            'lebih dari 10% dalam 3 hari.',
        disclaimer:
            'Panduan dasar bawaan aplikasi. Dosis dan bahan aktif tetap harus '
            'diverifikasi dengan label produk dan PPL setempat.',
        source: 'offline',
        generatedAt: DateTime.now(),
      );
    }

    if (disease.contains('kresek') ||
        disease.contains('hawar daun bakteri') ||
        (disease.contains('blight') && disease.contains('bacterial'))) {
      return Recommendation(
        headline: 'Hawar daun bakteri: fungisida tidak akan bekerja',
        summary: summary,
        riskLevel: risk,
        actionWindow: risk == RiskLevel.tinggi ? '24 jam' : '24–48 jam',
        immediateActions: const [
          'Pastikan gejala: lesi memanjang dari tepi daun, kuning keputihan, lalu mengering.',
          'Hentikan pengaliran air antar petak dan tutup saluran keluar petak terinfeksi.',
          'Kurangi urea hingga sekitar 30% dari dosis biasa.',
          'Cabut dan musnahkan daun yang terserang berat, jangan ditumpuk di pematang.',
        ],
        treatment: const [
          TreatmentStep(
            kind: TreatmentKind.kimia,
            title: 'Bakterisida berbasis tembaga',
            detail:
                'Gunakan bakterisida tembaga hidroksida atau oksitetrasiklin sesuai label. '
                'Aplikasi pagi hari saat stomata terbuka.',
            caution:
                'Fungisida biasa tidak efektif terhadap bakteri. Hindari campuran '
                'tembaga dengan bahan yang bersifat asam.',
          ),
          TreatmentStep(
            kind: TreatmentKind.kultur,
            title: 'Sanitasi dan isolasi',
            detail:
                'Buang daun bergejala berat dari petak. Bersihkan alat dan sepatu '
                'sebelum berpindah petak untuk menekan penyebaran.',
          ),
          TreatmentStep(
            kind: TreatmentKind.air,
            title: 'Putus jalur air',
            detail:
                'Bakteri menyebar lewat air. Keringkan petak terinfeksi dan hindari '
                'aliran bersama dengan petak sehat.',
          ),
        ],
        prevention: const [
          'Gunakan benih sehat dan varietas yang lebih tahan.',
          'Hindari luka mekanis pada daun saat pemupukan atau penyiangan.',
        ],
        whenToEscalate:
            'Hubungi PPL segera bila anakan muda layu mendadak atau gejala muncul '
            'serentak pada banyak rumpun.',
        disclaimer:
            'Panduan dasar bawaan aplikasi. Konfirmasi diagnosis bakteri dengan PPL '
            'sebelum aplikasi bakterisida.',
        source: 'offline',
        generatedAt: DateTime.now(),
      );
    }

    if (disease.contains('bercak') || disease.contains('brown')) {
      return Recommendation(
        headline: 'Bercak cokelat: cek hara dan drainase',
        summary: summary,
        riskLevel: risk,
        actionWindow: '3–5 hari',
        immediateActions: const [
          'Periksa apakah bercak tersebar merata atau hanya di bagian teduh dan lembap.',
          'Cek riwayat pemupukan kalium dan pH tanah bila data tersedia.',
          'Buang daun dengan bercak paling parah agar sumber inokulum berkurang.',
          'Perbaiki drainase pada bagian petak yang tergenang.',
        ],
        treatment: const [
          TreatmentStep(
            kind: TreatmentKind.kimia,
            title: 'Fungisida protektif bila perlu',
            detail:
                'Mankozeb atau propineb dapat dipakai sesuai label bila bercak terus '
                'bertambah. Aplikasi saat cuaca tidak hujan.',
            caution: 'Jangan aplikasi berulang tanpa jeda sesuai label.',
          ),
          TreatmentStep(
            kind: TreatmentKind.kultur,
            title: 'Perbaiki keseimbangan hara',
            detail:
                'Tambahkan kalium dan silika sesuai rekomendasi. Bercak cokelat sering '
                'muncul pada tanah masam atau tanaman kekurangan kalium.',
          ),
          TreatmentStep(
            kind: TreatmentKind.air,
            title: 'Jaga genangan dangkal',
            detail:
                'Pertahankan air 2–3 cm agar akar tidak stres, tetapi hindari genangan '
                'dalam yang berkepanjangan.',
          ),
        ],
        prevention: const [
          'Lakukan pemupukan berimbang berdasarkan hasil uji tanah bila ada.',
          'Rotasi tanaman atau jaga sanitasi sisa panen.',
        ],
        whenToEscalate:
            'Hubungi PPL bila bercak membesar cepat, daun menguning menyeluruh, '
            'atau tanaman kerdil.',
        disclaimer:
            'Panduan dasar bawaan aplikasi. Bukan pengganti pengamatan lapangan.',
        source: 'offline',
        generatedAt: DateTime.now(),
      );
    }

    if (disease.contains('pelepah') || disease.contains('sheath')) {
      return Recommendation(
        headline: 'Hawar pelepah: kurangi kelembapan kanopi',
        summary: summary,
        riskLevel: risk,
        actionWindow: '2–3 hari',
        immediateActions: const [
          'Periksa pelepah bagian bawah dekat permukaan air.',
          'Kurangi kepadatan rumpun dan gulma di sekitar kanopi.',
          'Hindari pemupukan nitrogen tinggi saat cuaca lembap.',
        ],
        treatment: const [
          TreatmentStep(
            kind: TreatmentKind.kimia,
            title: 'Fungisida sesuai label',
            detail:
                'Azoksistrobin atau difenokonazol dapat digunakan sesuai label, '
                'diarahkan ke pangkal batang dan pelepah bawah.',
          ),
          TreatmentStep(
            kind: TreatmentKind.kultur,
            title: 'Jarak tanam dan sanitasi',
            detail:
                'Buka kanopi agar sinar masuk. Angkat sisa jerami yang menempel '
                'pada pangkal tanaman.',
          ),
          TreatmentStep(
            kind: TreatmentKind.air,
            title: 'Turunkan kelembapan',
            detail:
                'Terapkan pengairan berselang dan keringkan petak 2–3 hari bila '
                'kondisi memungkinkan.',
          ),
        ],
        prevention: const [
          'Gunakan jarak tanam yang cukup dan hindari populasi terlalu rapat.',
          'Bersihkan gulma inang di pematang.',
        ],
        whenToEscalate:
            'Hubungi PPL bila hawar naik ke daun bendera atau muncul pada banyak rumpun.',
        disclaimer:
            'Panduan dasar bawaan aplikasi. Bukan pengganti pengamatan lapangan.',
        source: 'offline',
        generatedAt: DateTime.now(),
      );
    }

    return Recommendation(
      headline: 'Pantau dan konfirmasi gejala di lapangan',
      summary: summary,
      riskLevel: risk,
      actionWindow: '48–72 jam',
      immediateActions: const [
        'Catat gejala yang terlihat: warna, bentuk, dan posisi lesi pada daun.',
        'Periksa minimal 10 rumpun lain untuk melihat apakah gejala menyebar.',
        'Bawa sampel daun ke PPL bila gejala tidak cocok dengan panduan aplikasi.',
      ],
      treatment: const [
        TreatmentStep(
          kind: TreatmentKind.kultur,
          title: 'Sanitasi dan pengamatan',
          detail:
              'Buang daun yang paling parah dan jaga kebersihan pematang. '
              'Jangan aplikasikan pestisida sebelum penyebabnya jelas.',
        ),
        TreatmentStep(
          kind: TreatmentKind.air,
          title: 'Kelola kelembapan',
          detail:
              'Atur pengairan bergilir agar kanopi tidak lembap terus-menerus.',
        ),
      ],
      prevention: const [
        'Gunakan benih sehat dan lakukan pengamatan rutin.',
        'Hindari pemupukan nitrogen berlebihan.',
      ],
      whenToEscalate:
          'Hubungi PPL bila gejala meluas dalam 3 hari atau tanaman mulai mengering.',
      disclaimer:
          'Panduan dasar bawaan aplikasi. Bukan pengganti pengamatan lapangan.',
      source: 'offline',
      generatedAt: DateTime.now(),
    );
  }
}
