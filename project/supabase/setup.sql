-- ============================================================
-- CAMPUS LOST & FOUND — COMPLETE DATABASE SETUP
-- Jalankan SEMUA isi file ini di Supabase SQL Editor (satu kali)
-- Urutan: schema → seed → migrasi 002 s.d. 008
-- ============================================================

-- ============================================================
-- 1. SCHEMA (tabel, trigger kode, RLS, bucket, helper security definer)
-- ============================================================

-- Extensions
create extension if not exists "uuid-ossp";

-- ============ TABLES ============
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nim text unique,
  nama text not null,
  email text,
  phone text,
  semester text,
  prodi text,
  staff_no text,
  role text not null default 'USER' check (role in ('USER','LOST_FOUND_OFFICER','ADMIN')),
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table if not exists public.categories (
  id uuid primary key default uuid_generate_v4(),
  name text unique not null,
  description text,
  created_at timestamptz default now()
);

create table if not exists public.items (
  id uuid primary key default uuid_generate_v4(),
  item_code text unique,
  category_id uuid references public.categories(id) on delete set null,
  name text not null,
  description text not null,
  ciri_khusus text,
  color text,
  brand text,
  model text,
  serial_number text,
  image_url text,
  status text not null default 'DILAPORKAN'
    check (status in ('DILAPORKAN','DIVERIFIKASI','MENUNGGU_PENCOCOKAN','DITEMUKAN','MENUNGGU_VERIFIKASI_PEMILIK','KLAIM_DIAJUKAN','KLAIM_DIVERIFIKASI','MENUNGGU_PENGAMBILAN','SUDAH_DIAMBIL','SELESAI','DITOLAK')),
  storage_location text,
  condition text,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table if not exists public.lost_reports (
  id uuid primary key default uuid_generate_v4(),
  report_code text unique,
  user_id uuid not null references public.profiles(id) on delete cascade,
  item_id uuid not null references public.items(id) on delete cascade,
  lost_location text not null,
  lost_at timestamptz not null,
  description text,
  status text not null default 'DILAPORKAN'
    check (status in ('DILAPORKAN','DIVERIFIKASI','MENUNGGU_PENCOCOKAN','DITEMUKAN','MENUNGGU_VERIFIKASI_PEMILIK','KLAIM_DIAJUKAN','KLAIM_DIVERIFIKASI','MENUNGGU_PENGAMBILAN','SUDAH_DIAMBIL','SELESAI','DITOLAK')),
  rejection_reason text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table if not exists public.found_reports (
  id uuid primary key default uuid_generate_v4(),
  report_code text unique,
  user_id uuid not null references public.profiles(id) on delete cascade,
  item_id uuid references public.items(id) on delete set null,
  found_location text not null,
  found_at timestamptz not null,
  description text,
  status text not null default 'DILAPORKAN'
    check (status in ('DILAPORKAN','DIVERIFIKASI','MENUNGGU_PENCOCOKAN','DITEMUKAN','MENUNGGU_VERIFIKASI_PEMILIK','KLAIM_DIAJUKAN','KLAIM_DIVERIFIKASI','MENUNGGU_PENGAMBILAN','SUDAH_DIAMBIL','SELESAI','DITOLAK')),
  rejection_reason text,
  received_at timestamptz,
  received_by uuid references public.profiles(id) on delete set null,
  condition text,
  storage_location text,
  note text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

create table if not exists public.claims (
  id uuid primary key default uuid_generate_v4(),
  claim_code text unique,
  item_id uuid not null references public.items(id) on delete cascade,
  claimant_id uuid not null references public.profiles(id) on delete cascade,
  lost_report_id uuid references public.lost_reports(id) on delete set null,
  hubungan text not null,
  detail_khusus text not null,
  catatan text,
  status text not null default 'KLAIM_DIAJUKAN'
    check (status in ('KLAIM_DIAJUKAN','KLAIM_DIVERIFIKASI','MENUNGGU_PENGAMBILAN','SUDAH_DIAMBIL','SELESAI','DITOLAK')),
  rejection_reason text,
  submitted_at timestamptz default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz default now()
);

create table if not exists public.verifications (
  id uuid primary key default uuid_generate_v4(),
  claim_id uuid not null unique references public.claims(id) on delete cascade,
  type text not null default 'OWNERSHIP',
  evidence_ref text,
  evidence_meta jsonb,
  result text not null default 'PENDING' check (result in ('PENDING','APPROVED','REJECTED')),
  reviewed_by uuid references public.profiles(id) on delete set null,
  reviewed_at timestamptz,
  notes text
);

create table if not exists public.pickups (
  id uuid primary key default uuid_generate_v4(),
  item_id uuid not null references public.items(id) on delete cascade,
  claim_id uuid not null unique references public.claims(id) on delete cascade,
  recipient_id uuid references public.profiles(id) on delete set null,
  recipient_nim text,
  picked_up_at timestamptz default now(),
  handled_by uuid references public.profiles(id) on delete set null,
  handover_note text,
  created_at timestamptz default now()
);

create table if not exists public.notifications (
  id uuid primary key default uuid_generate_v4(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  type text not null,
  title text not null,
  message text not null,
  read_at timestamptz,
  created_at timestamptz default now()
);
create index if not exists idx_notifications_user on public.notifications(user_id, created_at desc);

create table if not exists public.audit_logs (
  id uuid primary key default uuid_generate_v4(),
  actor_id uuid references public.profiles(id) on delete set null,
  entity_type text not null,
  entity_id text not null,
  action text not null,
  old_value jsonb,
  new_value jsonb,
  created_at timestamptz default now()
);
create index if not exists idx_audit_entity on public.audit_logs(entity_type, entity_id, created_at desc);

-- ============ CODE GENERATION (trigger) ============
create or replace function public.gen_code(prefix text, seq_name text)
returns text language plpgsql as $$
declare n int;
begin
  execute format('select nextval(%L)', seq_name) into n;
  return prefix || '-' || lpad(n::text, 5, '0');
end $$;

do $$ begin
  create sequence if not exists seq_lnf start 1;
  create sequence if not exists seq_fnd start 1;
  create sequence if not exists seq_itm start 1;
  create sequence if not exists seq_clm start 1;
exception when duplicate_table then null; end $$;

create or replace function public.trg_items_code()
returns trigger language plpgsql as $$
begin
  if NEW.item_code is null then
    NEW.item_code := public.gen_code('ITM', 'seq_itm');
  end if;
  NEW.updated_at := now();
  return NEW;
end $$;

create or replace function public.trg_lost_code()
returns trigger language plpgsql as $$
begin
  if NEW.report_code is null then
    NEW.report_code := public.gen_code('LNF', 'seq_lnf');
  end if;
  NEW.updated_at := now();
  return NEW;
end $$;

create or replace function public.trg_found_code()
returns trigger language plpgsql as $$
begin
  if NEW.report_code is null then
    NEW.report_code := public.gen_code('FND', 'seq_fnd');
  end if;
  NEW.updated_at := now();
  return NEW;
end $$;

create or replace function public.trg_claim_code()
returns trigger language plpgsql as $$
begin
  if NEW.claim_code is null then
    NEW.claim_code := public.gen_code('CLM', 'seq_clm');
  end if;
  return NEW;
end $$;

drop trigger if exists trg_codes_items on public.items;
drop trigger if exists trg_items_code on public.items;
create trigger trg_items_code before insert or update on public.items for each row execute function public.trg_items_code();
drop trigger if exists trg_codes_lost on public.lost_reports;
drop trigger if exists trg_lost_code on public.lost_reports;
create trigger trg_lost_code before insert or update on public.lost_reports for each row execute function public.trg_lost_code();
drop trigger if exists trg_codes_found on public.found_reports;
drop trigger if exists trg_found_code on public.found_reports;
create trigger trg_found_code before insert or update on public.found_reports for each row execute function public.trg_found_code();
drop trigger if exists trg_codes_claims on public.claims;
drop trigger if exists trg_claim_code on public.claims;
create trigger trg_claim_code before insert on public.claims for each row execute function public.trg_claim_code();
drop function if exists public.assign_codes();

-- ============ RLS ============
alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.items enable row level security;
alter table public.lost_reports enable row level security;
alter table public.found_reports enable row level security;
alter table public.claims enable row level security;
alter table public.verifications enable row level security;
alter table public.pickups enable row level security;
alter table public.notifications enable row level security;
alter table public.audit_logs enable row level security;

-- Helper RLS: SECURITY DEFINER (mencegah infinite recursion → HTTP 500)
create or replace function public.current_role()
returns text language sql stable security definer set search_path = public as $$
  select role from public.profiles where id = auth.uid()
$$;
create or replace function public.is_officer()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role in ('LOST_FOUND_OFFICER','ADMIN'))
$$;

-- profiles: user read own + officer/admin read all; user update own non-role
drop policy if exists p_profiles_select on public.profiles;
create policy p_profiles_select on public.profiles for select using (
  auth.uid() = id or public.is_officer()
);
drop policy if exists p_profiles_update on public.profiles;
create policy p_profiles_update on public.profiles for update using (auth.uid() = id or public.current_role() = 'ADMIN');
drop policy if exists p_profiles_insert on public.profiles;
create policy p_profiles_insert on public.profiles for insert with check (auth.uid() = id);

-- categories: public read, admin write
drop policy if exists p_cat_select on public.categories;
create policy p_cat_select on public.categories for select using (true);
drop policy if exists p_cat_write on public.categories;
create policy p_cat_write on public.categories for all using (public.current_role() = 'ADMIN');

-- items
drop policy if exists p_items_select on public.items;
create policy p_items_select on public.items for select using (true);
drop policy if exists p_items_insert on public.items;
create policy p_items_insert on public.items for insert with check (auth.uid() = created_by or public.is_officer());
drop policy if exists p_items_update on public.items;
create policy p_items_update on public.items for update using (public.is_officer() or auth.uid() = created_by);

-- lost_reports
drop policy if exists p_lost_select on public.lost_reports;
create policy p_lost_select on public.lost_reports for select using (auth.uid() = user_id or public.is_officer());
drop policy if exists p_lost_insert on public.lost_reports;
create policy p_lost_insert on public.lost_reports for insert with check (auth.uid() = user_id);
drop policy if exists p_lost_update on public.lost_reports;
create policy p_lost_update on public.lost_reports for update using (public.is_officer() or auth.uid() = user_id);

-- found_reports
drop policy if exists p_found_select on public.found_reports;
create policy p_found_select on public.found_reports for select using (true);
drop policy if exists p_found_insert on public.found_reports;
create policy p_found_insert on public.found_reports for insert with check (auth.uid() = user_id);
drop policy if exists p_found_update on public.found_reports;
create policy p_found_update on public.found_reports for update using (public.is_officer() or auth.uid() = user_id);

-- claims
drop policy if exists p_claims_select on public.claims;
create policy p_claims_select on public.claims for select using (auth.uid() = claimant_id or public.is_officer());
drop policy if exists p_claims_insert on public.claims;
create policy p_claims_insert on public.claims for insert with check (auth.uid() = claimant_id);
drop policy if exists p_claims_update on public.claims;
create policy p_claims_update on public.claims for update using (public.is_officer());

-- verifications
drop policy if exists p_ver_select on public.verifications;
create policy p_ver_select on public.verifications for select using (public.is_officer() or exists (select 1 from public.claims c where c.id = claim_id and c.claimant_id = auth.uid()));
drop policy if exists p_ver_write on public.verifications;
create policy p_ver_write on public.verifications for all using (public.is_officer());

-- pickups
drop policy if exists p_pick_select on public.pickups;
create policy p_pick_select on public.pickups for select using (public.is_officer() or exists (select 1 from public.claims c where c.id = claim_id and c.claimant_id = auth.uid()));
drop policy if exists p_pick_insert on public.pickups;
create policy p_pick_insert on public.pickups for insert with check (public.is_officer());

-- notifications: owner read/update; officer/admin can insert for any user
drop policy if exists p_notif_all on public.notifications;
create policy p_notif_select on public.notifications for select using (auth.uid() = user_id or public.is_officer());
create policy p_notif_insert on public.notifications for insert with check (auth.uid() = user_id or public.is_officer());
create policy p_notif_update on public.notifications for update using (auth.uid() = user_id);

-- audit: officer/admin read, authenticated insert
drop policy if exists p_audit_select on public.audit_logs;
create policy p_audit_select on public.audit_logs for select using (public.is_officer());
drop policy if exists p_audit_insert on public.audit_logs;
create policy p_audit_insert on public.audit_logs for insert with check (auth.uid() = actor_id or public.is_officer());

-- ============ STORAGE BUCKETS ============
insert into storage.buckets (id, name, public) values ('item-photos','item-photos', true) on conflict (id) do nothing;
insert into storage.buckets (id, name, public) values ('evidence','evidence', false) on conflict (id) do nothing;

drop policy if exists sp_item_read on storage.objects;
create policy sp_item_read on storage.objects for select using (bucket_id = 'item-photos');
drop policy if exists sp_item_write on storage.objects;
create policy sp_item_write on storage.objects for insert with check (bucket_id = 'item-photos' and auth.role() = 'authenticated');
drop policy if exists sp_item_update on storage.objects;
create policy sp_item_update on storage.objects for update using (bucket_id = 'item-photos' and auth.role() = 'authenticated');

drop policy if exists sp_ev_read on storage.objects;
create policy sp_ev_read on storage.objects for select using (bucket_id = 'evidence' and auth.role() = 'authenticated');
drop policy if exists sp_ev_write on storage.objects;
create policy sp_ev_write on storage.objects for insert with check (bucket_id = 'evidence' and auth.role() = 'authenticated');

-- ============================================================
-- 2. SEED DATA (kategori)
-- ============================================================
insert into public.categories (name, description) values
  ('Elektronik','HP, laptop, charger, earphone, dll'),
  ('Dompet & Surat','Dompet, KTP, KTM, STNK, kartu'),
  ('Tas & Koper','Tas ransel, selempang, koper'),
  ('Kunci','Kunci motor, mobil, loker, kos'),
  ('Pakaian & Aksesoris','Jaket, topi, jam, kacamata'),
  ('Dokumen & Buku','Buku, modul, sertifikat, map'),
  ('Lainnya','Barang lain yang relevan kampus')
on conflict (name) do nothing;

-- ============================================================
-- 3. MIGRASI 002 — Application logs + monitoring views
-- ============================================================
create table if not exists public.app_logs (
  id uuid primary key default uuid_generate_v4(),
  level text not null default 'ERROR' check (level in ('DEBUG','INFO','WARN','ERROR','FATAL')),
  scope text not null default 'frontend',
  message text not null,
  details jsonb,
  user_id uuid references public.profiles(id) on delete set null,
  url text,
  user_agent text,
  created_at timestamptz default now()
);
create index if not exists idx_app_logs_created on public.app_logs(created_at desc);
create index if not exists idx_app_logs_level on public.app_logs(level, created_at desc);

alter table public.app_logs enable row level security;

drop policy if exists p_applogs_insert on public.app_logs;
create policy p_applogs_insert on public.app_logs for insert with check (true);

drop policy if exists p_applogs_select on public.app_logs;
create policy p_applogs_select on public.app_logs for select using (
  public.is_officer() or auth.uid() = user_id
);

create or replace view public.v_ops_queue as
select
  (select count(*) from public.lost_reports where status = 'DILAPORKAN') as lost_pending_validation,
  (select count(*) from public.found_reports where status = 'DILAPORKAN') as found_pending_validation,
  (select count(*) from public.claims where status = 'KLAIM_DIAJUKAN') as claims_pending,
  (select count(*) from public.items where status = 'MENUNGGU_PENGAMBILAN') as pending_pickup,
  (select count(*) from public.items where status = 'DITEMUKAN') as found_ready;

create or replace view public.v_claims_without_verification as
select c.id, c.claim_code, c.created_at
from public.claims c
left join public.verifications v on v.claim_id = c.id
where v.claim_id is null;

create or replace view public.v_items_without_report as
select i.id, i.item_code, i.created_at
from public.items i
left join public.lost_reports lr on lr.item_id = i.id
left join public.found_reports fr on fr.item_id = i.id
where lr.id is null and fr.id is null;

-- ============================================================
-- 4. MIGRASI 003 — Auto-create profiles saat signup (trigger auth.users)
-- ============================================================
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, nim, nama, email, phone, semester, prodi, staff_no, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'nim', split_part(new.email, '@', 1)),
    coalesce(new.raw_user_meta_data ->> 'nama', split_part(new.email, '@', 1)),
    coalesce(new.raw_user_meta_data ->> 'email', new.email),
    new.raw_user_meta_data ->> 'phone',
    new.raw_user_meta_data ->> 'semester',
    new.raw_user_meta_data ->> 'prodi',
    new.raw_user_meta_data ->> 'staff_no',
    'USER'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ============================================================
-- 5. MIGRASI 004 — Anti role escalation (hanya ADMIN yang boleh ubah role)
-- ============================================================
create or replace function public.prevent_role_escalation()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  actor_role text;
begin
  if new.role = old.role then
    return new;
  end if;
  if auth.uid() is null then
    return new;
  end if;
  select role into actor_role from public.profiles where id = auth.uid();
  if actor_role is distinct from 'ADMIN' then
    raise exception 'Perubahan role hanya dapat dilakukan oleh ADMIN';
  end if;
  return new;
end;
$$;

drop trigger if exists trg_no_role_escalation on public.profiles;
create trigger trg_no_role_escalation
  before update of role on public.profiles
  for each row execute function public.prevent_role_escalation();

-- ============================================================
-- 6. MIGRASI 005 — Fix trigger kode (perbaiki "record new has no field report_code")
-- ============================================================
-- (sudah tercover di bagian 1 di atas, sisa hanya memastikan tidak ada duplikasi)

-- ============================================================
-- 7. MIGRASI 006 — Kolom profil per role (sudah tercover di bagian 1)
-- ============================================================
-- (semester, prodi, staff_no sudah ada di tabel profiles di atas)

-- ============================================================
-- 8. MIGRASI 007 — Helper SECURITY DEFINER (sudah tercover di bagian 1)
-- ============================================================
-- (current_role dan is_officer sudah security definer di atas)

-- ============================================================
-- 9. MIGRASI 008 — Realtime publication
-- ============================================================
do $$ begin
  if not exists (
    select 1 from pg_publication where pubname = 'supabase_realtime'
  ) then
    create publication supabase_realtime;
  end if;
end $$;

do $$ begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'items'
  ) then alter publication supabase_realtime add table public.items; end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'lost_reports'
  ) then alter publication supabase_realtime add table public.lost_reports; end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'found_reports'
  ) then alter publication supabase_realtime add table public.found_reports; end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'claims'
  ) then alter publication supabase_realtime add table public.claims; end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'notifications'
  ) then alter publication supabase_realtime add table public.notifications; end if;
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'pickups'
  ) then alter publication supabase_realtime add table public.pickups; end if;
end $$;

-- ============================================================
-- SELESAI. Selanjutnya:
--   1. Matikan Confirm email di Supabase (Auth → Providers → Email → OFF)
--   2. Isi frontend/.env dari .env.example
--   3. cd frontend && npm install && npm run build
-- ============================================================
