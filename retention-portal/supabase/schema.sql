-- =============================================================================
-- Retention Sample Portal — Supabase schema
-- Form 7/28 9a  Follow Retention Sample (Prepack Avocados)
-- Run this in the Supabase SQL Editor (Dashboard > SQL Editor > New query).
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. Enums
-- ---------------------------------------------------------------------------
do $$ begin
  create type pack_type    as enum ('1KG', '5PK');
exception when duplicate_object then null; end $$;

do $$ begin
  create type storage_cond as enum ('AMBIENT', 'COOL_ROOM');
exception when duplicate_object then null; end $$;

do $$ begin
  create type sample_result as enum ('Acceptable', 'Acceptable with conditions', 'Rejected');
exception when duplicate_object then null; end $$;

do $$ begin
  create type sample_status as enum ('OPEN', 'COMPLETED', 'SIGNED_OFF');
exception when duplicate_object then null; end $$;

-- ---------------------------------------------------------------------------
-- 2. Main table
-- ---------------------------------------------------------------------------
create table if not exists public.retention_samples (
  id                uuid primary key default gen_random_uuid(),

  -- Identity / classification
  batch_number      text          not null,
  grower            text,
  variety_count     text,                       -- e.g. "Hass 14"
  customer          text,                        -- WW, ALDI, etc.
  pack_type         pack_type     not null,
  storage_condition storage_cond  not null,

  -- Start (packing day) capture
  packing_date      date          not null,
  target_life_days  integer,
  start_weight_g    numeric(7,1),
  start_pressure    numeric(5,1),                -- densimeter reading
  start_image_path  text,
  correct_label     boolean,

  -- End (best-before + 1) capture
  end_date          date,
  end_weight_g      numeric(7,1),
  end_pressure      numeric(5,1),
  end_image_path    text,

  -- Calculated columns (kept in sync by Postgres)
  weight_loss_g     numeric(7,1)  generated always as (start_weight_g - end_weight_g) stored,
  pressure_loss     numeric(5,1)  generated always as (start_pressure - end_pressure) stored,
  pct_weight_loss   numeric(6,4)  generated always as (
                        case when start_weight_g is null or start_weight_g = 0 then null
                             else (start_weight_g - end_weight_g) / start_weight_g end
                    ) stored,

  -- Assessment / sign-off
  result            sample_result,
  comment           text,
  status            sample_status not null default 'OPEN',

  -- Audit trail
  started_by        uuid          references auth.users(id),
  started_at        timestamptz   default now(),
  ended_by          uuid          references auth.users(id),
  ended_at          timestamptz,
  signed_off_by     uuid          references auth.users(id),
  signed_off_by_name text,                       -- snapshot of initials/name at sign-off
  signed_off_at     timestamptz,

  created_at        timestamptz   not null default now(),
  updated_at        timestamptz   not null default now()
);

create index if not exists idx_rs_batch  on public.retention_samples (batch_number);
create index if not exists idx_rs_status on public.retention_samples (status);
create index if not exists idx_rs_open   on public.retention_samples (batch_number) where status = 'OPEN';

-- ---------------------------------------------------------------------------
-- 3. updated_at trigger
-- ---------------------------------------------------------------------------
create or replace function public.set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

drop trigger if exists trg_rs_updated_at on public.retention_samples;
create trigger trg_rs_updated_at
  before update on public.retention_samples
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 4. Sign-off lock: once SIGNED_OFF, record is immutable (SQF data integrity)
--    Only a service-role / admin override can change it.
-- ---------------------------------------------------------------------------
create or replace function public.prevent_edit_after_signoff()
returns trigger language plpgsql as $$
begin
  if old.status = 'SIGNED_OFF' then
    raise exception 'Record % is signed off and cannot be modified', old.id
      using errcode = 'check_violation';
  end if;
  return new;
end $$;

drop trigger if exists trg_rs_signoff_lock on public.retention_samples;
create trigger trg_rs_signoff_lock
  before update on public.retention_samples
  for each row
  when (old.status = 'SIGNED_OFF')
  execute function public.prevent_edit_after_signoff();

-- ---------------------------------------------------------------------------
-- 5. Row Level Security — internal tool: any authenticated user may read/write,
--    nobody anonymous. Sign-off immutability is enforced by the trigger above.
-- ---------------------------------------------------------------------------
alter table public.retention_samples enable row level security;

drop policy if exists "auth read"   on public.retention_samples;
drop policy if exists "auth insert" on public.retention_samples;
drop policy if exists "auth update" on public.retention_samples;

create policy "auth read"   on public.retention_samples
  for select using (auth.role() = 'authenticated');

create policy "auth insert" on public.retention_samples
  for insert with check (auth.role() = 'authenticated');

create policy "auth update" on public.retention_samples
  for update using (auth.role() = 'authenticated');

-- Deliberately no DELETE policy: records are retained for audit.

-- ---------------------------------------------------------------------------
-- 6. Reference lists (optional convenience dropdowns) — edit freely
-- ---------------------------------------------------------------------------
create table if not exists public.ref_customers (name text primary key);
create table if not exists public.ref_growers   (name text primary key);

insert into public.ref_customers (name) values
  ('WW'), ('ALDI'), ('Coles'), ('Other')
on conflict do nothing;

insert into public.ref_growers (name) values
  ('Mix grower')
on conflict do nothing;

alter table public.ref_customers enable row level security;
alter table public.ref_growers   enable row level security;

drop policy if exists "ref cust read" on public.ref_customers;
drop policy if exists "ref grow read" on public.ref_growers;
create policy "ref cust read" on public.ref_customers for select using (auth.role() = 'authenticated');
create policy "ref grow read" on public.ref_growers   for select using (auth.role() = 'authenticated');

-- ---------------------------------------------------------------------------
-- 7. Storage bucket for sample photos
--    (Bucket creation via SQL; policies below restrict to authenticated users.)
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('retention-images', 'retention-images', false)
on conflict (id) do nothing;

drop policy if exists "rs images read"   on storage.objects;
drop policy if exists "rs images insert" on storage.objects;

create policy "rs images read" on storage.objects
  for select using (bucket_id = 'retention-images' and auth.role() = 'authenticated');

create policy "rs images insert" on storage.objects
  for insert with check (bucket_id = 'retention-images' and auth.role() = 'authenticated');

-- =============================================================================
-- Done. Create your operator users in Authentication > Users (or enable email
-- sign-ups). Pack-type result thresholds live in the app (js/calc.js), not the
-- database, so they are easy to adjust without a migration.
-- =============================================================================
