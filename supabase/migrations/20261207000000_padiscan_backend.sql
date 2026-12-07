-- Backend PadiScan: riwayat diagnosis + gambar privat per akun.
-- Jalankan sekali di Supabase Dashboard > SQL Editor untuk project jfqxhwjrhqotomytrkjg.
-- Idempoten: aman dijalankan ulang.

create table if not exists public.diagnoses (
  user_id uuid not null references auth.users (id) on delete cascade,
  id text not null,
  payload jsonb not null,
  image_path text,
  overlay_path text,
  exg_path text,
  leaf_mask_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, id)
);

alter table public.diagnoses enable row level security;

drop policy if exists "diagnoses_select_own" on public.diagnoses;
create policy "diagnoses_select_own" on public.diagnoses
  for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "diagnoses_insert_own" on public.diagnoses;
create policy "diagnoses_insert_own" on public.diagnoses
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "diagnoses_update_own" on public.diagnoses;
create policy "diagnoses_update_own" on public.diagnoses
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "diagnoses_delete_own" on public.diagnoses;
create policy "diagnoses_delete_own" on public.diagnoses
  for delete to authenticated
  using ((select auth.uid()) = user_id);

create index if not exists diagnoses_user_created_idx
  on public.diagnoses (user_id, created_at desc);

-- Bucket privat. Path selalu diawali user_id, mis. <uuid>/<scan_id>-image.jpg.
insert into storage.buckets (id, name, public)
values ('diagnoses', 'diagnoses', false)
on conflict (id) do nothing;

drop policy if exists "diagnoses_storage_select_own" on storage.objects;
create policy "diagnoses_storage_select_own" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'diagnoses'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "diagnoses_storage_insert_own" on storage.objects;
create policy "diagnoses_storage_insert_own" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'diagnoses'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "diagnoses_storage_update_own" on storage.objects;
create policy "diagnoses_storage_update_own" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'diagnoses'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'diagnoses'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "diagnoses_storage_delete_own" on storage.objects;
create policy "diagnoses_storage_delete_own" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'diagnoses'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
