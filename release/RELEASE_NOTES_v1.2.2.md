# Catatan Rilis PadiScan v1.2.2

**Tanggal Rilis:** 7 Desember 2026
**Fokus:** Akun pengguna, backend Supabase, sinkronisasi riwayat dan gambar

---

### Perubahan Utama

1. **Akun pengguna**
   - Daftar dan masuk dengan email + kata sandi.
   - Login Google native di Android (`google_sign_in` + ID token), tanpa browser.
   - Sesi dikelola Riverpod dan dipulihkan otomatis saat aplikasi dibuka.

2. **Riwayat tersinkron**
   - Riwayat dan gambar diagnosis disimpan ke Supabase (Postgres + Storage privat).
   - Riwayat lokal yang sudah ada diimpor otomatis pada login pertama.
   - Tarik data cloud saat sesi aktif, unggah hasil baru di latar belakang.
   - Ubah nama petak, hapus satu riwayat, atau hapus semua.

3. **Keamanan data**
   - RLS per `auth.uid()` pada tabel `diagnoses`.
   - Bucket privat; path gambar diawali ID pengguna.
   - Publishable key hanya; service role tidak dipakai di aplikasi.

4. **Inferensi tetap lokal**
   - Pipeline CV dan CNN TFLite tidak berubah.
   - Backend hanya untuk akun, riwayat, dan gambar.

### Berkas Unduhan

| Berkas | Ukuran | Arsitektur Target |
| :--- | :--- | :--- |
| `PadiScan-v1.2.2-arm64-v8a.apk` | 31,3 MB | 64-bit ARM — mayoritas HP modern |
| `PadiScan-v1.2.2-armeabi-v7a.apk` | 27,1 MB | 32-bit ARM — HP lama |

### Catatan

- Login dan sinkronisasi memerlukan internet. Pemindaian tetap diproses di perangkat.
- Konfirmasi email Supabase masih aktif untuk pendaftaran email; login Google tidak terpengaruh.
- APK masih ditandatangani debug key (sama seperti rilis sebelumnya).
- Hapus riwayat saat offline dapat muncul kembali setelah sinkron berikutnya.
