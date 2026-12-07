// Smoke test backend PadiScan: login -> insert -> select -> update -> delete.
// Jalankan setelah migrasi SQL diterapkan dan akun uji sudah dikonfirmasi:
//
//   $env:SUPABASE_URL="https://jfqxhwjrhqotomytrkjg.supabase.co"
//   $env:SUPABASE_PUBLISHABLE_KEY="sb_publishable_..."
//   $env:SMOKE_EMAIL="akun@contoh.id"
//   $env:SMOKE_PASSWORD="kata-sandi"
//   node tools/smoke_backend.mjs
//
// Skrip ini hanya memakai publishable key + JWT pengguna, jadi RLS tetap
// diuji: baris tanpa pemilik yang cocok tidak akan terlihat.

const url = process.env.SUPABASE_URL;
const key = process.env.SUPABASE_PUBLISHABLE_KEY;
const email = process.env.SMOKE_EMAIL;
const password = process.env.SMOKE_PASSWORD;

if (!url || !key || !email || !password) {
  console.error("Set SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, SMOKE_EMAIL, SMOKE_PASSWORD.");
  process.exit(2);
}

const fail = (step, status, body) => {
  console.error(`FAIL ${step} (HTTP ${status}): ${body.slice(0, 400)}`);
  process.exit(1);
};

const login = await fetch(`${url}/auth/v1/token?grant_type=password`, {
  method: "POST",
  headers: { apikey: key, "Content-Type": "application/json" },
  body: JSON.stringify({ email, password }),
});
const session = await login.json();
if (!login.ok) fail("login", login.status, JSON.stringify(session));

const auth = {
  apikey: key,
  Authorization: `Bearer ${session.access_token}`,
  "Content-Type": "application/json",
};
const userId = session.user.id;
const id = `smoke-${Date.now()}`;
const payload = {
  id,
  predictedClass: "Blas Daun",
  confidence: 0.9,
  severityScore: 2,
  lesionRatio: 0.12,
  qualityPassed: true,
  isLeaf: true,
  blurScore: 120,
  brightness: 0.5,
  leafAreaRatio: 0.4,
  timestamp: new Date().toISOString(),
  plotName: "Petak Smoke",
  isSimulated: false,
  imagePath: null,
  overlayImagePath: null,
  exgImagePath: null,
  leafMaskImagePath: null,
};

const insert = await fetch(`${url}/rest/v1/diagnoses?on_conflict=user_id,id`, {
  method: "POST",
  headers: { ...auth, Prefer: "resolution=merge-duplicates" },
  body: JSON.stringify({
    user_id: userId,
    id,
    payload,
    image_path: null,
    overlay_path: null,
    exg_path: null,
    leaf_mask_path: null,
  }),
});
if (!insert.ok) fail("insert", insert.status, await insert.text());
console.log("PASS insert");

const read = await fetch(
  `${url}/rest/v1/diagnoses?select=id,payload&user_id=eq.${userId}&id=eq.${id}`,
  { headers: auth },
);
const rows = await read.json();
if (!read.ok) fail("select", read.status, JSON.stringify(rows));
if (rows.length !== 1) fail("select", read.status, "baris tidak ditemukan");
console.log("PASS select");

const updatedPayload = { ...payload, plotName: "Petak Smoke Diubah" };
const update = await fetch(
  `${url}/rest/v1/diagnoses?user_id=eq.${userId}&id=eq.${id}`,
  {
    method: "PATCH",
    headers: auth,
    body: JSON.stringify({ payload: updatedPayload, updated_at: new Date().toISOString() }),
  },
);
if (!update.ok) fail("update", update.status, await update.text());

const verify = await fetch(
  `${url}/rest/v1/diagnoses?select=payload&user_id=eq.${userId}&id=eq.${id}`,
  { headers: auth },
);
const updated = await verify.json();
if (updated[0]?.payload?.plotName !== "Petak Smoke Diubah") {
  fail("update", verify.status, "nama petak tidak berubah");
}
console.log("PASS update");

const removed = await fetch(
  `${url}/rest/v1/diagnoses?user_id=eq.${userId}&id=eq.${id}`,
  { method: "DELETE", headers: auth },
);
if (!removed.ok) fail("delete", removed.status, await removed.text());
const after = await fetch(
  `${url}/rest/v1/diagnoses?select=id&user_id=eq.${userId}&id=eq.${id}`,
  { headers: auth },
);
if ((await after.json()).length !== 0) fail("delete", after.status, "baris masih ada");
console.log("PASS delete");
console.log("OK: CRUD backend berjalan dan RLS mengizinkan pemilik baris.");
