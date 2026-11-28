-- ChargeSpot schema. Already applied to project bitgdkdmfkatwnjngrxf.
-- Safe to re-run: policies are dropped before recreation.
create table if not exists public.user_profiles (id uuid primary key references auth.users(id) on delete cascade, full_name text not null default '', email text, created_at timestamptz not null default now());
create table if not exists public.vehicles (id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade, make text not null, model text not null, year text, plate text, created_at timestamptz not null default now());
create table if not exists public.charging_sessions (id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade, station_id text, station_name text not null, station_address text, operator_name text, latitude double precision, longitude double precision, status text not null default 'planned' check (status in ('planned','charging','completed','cancelled')), created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table if not exists public.station_reports (id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade, title text not null, description text not null default '', status text not null default 'Submitted', created_at timestamptz not null default now());
create table if not exists public.notification_preferences (user_id uuid primary key references auth.users(id) on delete cascade, mode text not null default 'all_changes' check (mode in ('off','session_end','all_changes')), updated_at timestamptz not null default now());

alter table public.user_profiles enable row level security;
alter table public.vehicles enable row level security;
alter table public.charging_sessions enable row level security;
alter table public.station_reports enable row level security;
alter table public.notification_preferences enable row level security;

drop policy if exists "profiles are private to owner" on public.user_profiles;
create policy "profiles are private to owner" on public.user_profiles for all to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);
drop policy if exists "vehicles are private to owner" on public.vehicles;
create policy "vehicles are private to owner" on public.vehicles for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "sessions are private to owner" on public.charging_sessions;
create policy "sessions are private to owner" on public.charging_sessions for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "reports are private to owner" on public.station_reports;
create policy "reports are private to owner" on public.station_reports for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
drop policy if exists "notification settings are private to owner" on public.notification_preferences;
create policy "notification settings are private to owner" on public.notification_preferences for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

grant usage on schema public to authenticated;
grant select, insert, update, delete on public.user_profiles, public.vehicles, public.charging_sessions, public.station_reports, public.notification_preferences to authenticated;

create index if not exists vehicles_user_created_idx on public.vehicles(user_id, created_at);
create index if not exists sessions_user_created_idx on public.charging_sessions(user_id, created_at desc);
create index if not exists reports_user_created_idx on public.station_reports(user_id, created_at desc);
