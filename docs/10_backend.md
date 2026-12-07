# 10 — Backend Supabase (Akun, Riwayat, Gambar)

Status: **diterapkan di kode, menunggu migrasi SQL di dashboard.**
Tanggal: 7 Desember 2026.

## Bentuk backend

| Lapisan | Teknologi | Fungsi |
|---|---|---|
| Auth | Supabase Auth (GoTrue) | Daftar/masuk email + kata sandi, login Google |
| Database | Postgres `public.diagnoses` | CRUD riwayat diagnosis per akun |
| Storage | Bucket privat `diagnoses` | Foto asli + overlay + ExG + mask lesi |
| API | PostgREST (otomatis Supabase) | REST CRUD; RLS membatasi per `auth.uid()` |
| Model | TFLite di perangkat | Tetap lokal; backend tidak melakukan inferensi |

Alasan: backend harus ada untuk memenuhi ketentuan akademik, tetapi inference
tetap on-device agar aplikasi tidak bergantung pada GPU server. Supabase
menyediakan auth, database, storage, dan REST API tanpa server terpisah.
Rekomendasi LLM tetap memakai Edge Function/ Vercel yang sudah ada.

## Skema

`supabase/migrations/20261207000000_padiscan_backend.sql`:

- `public.diagnoses` — PK `(user_id, id)`, `payload jsonb`, empat kolom path
  gambar, `created_at`, `updated_at`.
- RLS aktif; policy SELECT/INSERT/UPDATE/DELETE hanya untuk baris milik
  `auth.uid()`.
- Bucket privat `diagnoses`; policy Storage membaca folder pertama path
  sebagai `user_id`, sehingga pengguna tidak dapat membuka folder akun lain.
- `on delete cascade` ke `auth.users`: menghapus akun menghapus riwayat.

## Setup yang harus dilakukan manusia

1. **Jalankan SQL.** Buka Supabase Dashboard → SQL Editor → tempel isi
   `supabase/migrations/20261207000000_padiscan_backend.sql` → Run.
   Project: `jfqxhwjrhqotomytrkjg`.
2. **Konfirmasi email.** Authentication → Providers → Email. Untuk demo,
   matikan **Confirm email** agar akun langsung aktif. Untuk produksi,
   biarkan aktif dan siapkan SMTP.
3. **Google login (native Android).**
   - Google Cloud Console → Credentials → **Create OAuth client ID**.
   - Buat **Web application** client. Redirect URI:
     `https://jfqxhwjrhqotomytrkjg.supabase.co/auth/v1/callback`.
     Simpan Client ID + Client Secret untuk Supabase.
   - Buat **Android** client:
     - Package name: `com.visikom.app`
     - SHA-1 debug:
       `52:15:3A:20:0E:99:CB:2B:9A:47:26:52:1F:FE:9C:B8:4E:30:F5:F5`
     - SHA-1 release: ambil dari keystore rilis Anda.
   - Supabase → Authentication → Providers → Google: isi **Web Client ID**
     dan Client Secret.
   - Build dengan Web Client ID:
     `--dart-define=GOOGLE_WEB_CLIENT_ID=<...>.apps.googleusercontent.com`
   - Android memakai `google_sign_in` + `signInWithIdToken`; tidak ada browser
     atau deep link. Web build tetap memakai redirect OAuth, jadi tambahkan
     origin web ke Authorized JavaScript Origins bila web dipakai.
4. **Redirect web (opsional).** Bila build web dipakai, Authentication →
   URL Configuration: Site URL `http://localhost:8080` (atau domain produksi).
   Android native tidak memakai redirect URL.

Kredensial publik sudah menjadi default di `app/lib/config/app_config.dart`.
Nilai dapat ditimpa saat build:

```bash
flutter build apk --dart-define=SUPABASE_URL=https://... \
  --dart-define=SUPABASE_ANON_KEY=sb_publishable_... \
  --dart-define=GOOGLE_WEB_CLIENT_ID=xxxx.apps.googleusercontent.com
```

Service role key tidak boleh masuk aplikasi.

## Alur data

1. Pengguna masuk. `authUserProvider` (Riverpod) mengikuti stream sesi.
2. `syncProvider` berjalan: tarik baris cloud → unduh gambar yang belum ada →
   gabungkan ke riwayat lokal; lalu unggah hasil lokal yang belum tersinkron.
3. Pemindaian baru disimpan lokal dulu, lalu `SyncService.pushOne` mengunggah
   gambar + baris di latar belakang. Gagal → dicoba lagi pada sinkron berikut.
4. Ubah nama petak = UPDATE lokal + `upsert` cloud.
5. Hapus satu / hapus semua = DELETE baris + objek Storage.

Id pemindaian adalah timestamp milidetik, jadi unik per perangkat. Upsert
memakai `(user_id, id)` agar idempoten.

## Bukti CRUD (untuk demo)

Dengan JWT pengguna dan `apikey` publishable, PostgREST melayani:

```http
GET    /rest/v1/diagnoses?select=*&user_id=eq.<uuid>
POST   /rest/v1/diagnoses            (header Prefer: resolution=merge-duplicates)
PATCH  /rest/v1/diagnoses?user_id=eq.<uuid>&id=eq.<id>
DELETE /rest/v1/diagnoses?user_id=eq.<uuid>&id=eq.<id>
```

RLS membuat permintaan tanpa JWT atau dengan JWT akun lain menghasilkan nol
baris, bukan data bocor.

## Verifikasi kode

```bash
cd app
flutter analyze     # No issues found
flutter test        # termasuk test pemetaan cloud + merge/update riwayat
flutter build web   # memastikan Supabase + Riverpod ikut terkompilasi
```

Verifikasi E2E memerlukan akun terkonfirmasi dan migrasi SQL di atas.
Setelah keduanya siap:

```powershell
node tools/smoke_backend.mjs   # insert -> select -> update -> delete
```

## Batasan yang diakui

- Hapus saat offline tidak menghasilkan tombstone; baris cloud dapat muncul
  kembali pada sinkron berikutnya. Aplikasi boleh membutuhkan internet, tetapi
  kasus ini belum ditangani.
- Web membatasi 8 riwayat karena gambar disimpan sebagai data URL di
  localStorage; sinkron ulang dapat mengunduh ulang item yang terpotong.
- Belum ada halaman pengaturan akun atau penghapusan akun di UI; penghapusan
  akun masih lewat dashboard.
- Google login belum dapat diuji sampai provider diaktifkan.
