-- ChargeSpot schema. Already applied to project bitgdkdmfkatwnjngrxf.
-- Safe to re-run: policies are dropped before recreation.
create table if not exists public.user_profiles (id uuid primary key references auth.users(id) on delete cascade, full_name text not null default '', email text, role text not null default 'user', is_blocked boolean not null default false, created_at timestamptz not null default now());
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


-- Driver account blocking and trusted administrator control.
alter table public.user_profiles add column if not exists role text not null default 'user';
alter table public.user_profiles add column if not exists is_blocked boolean not null default false;

revoke insert, update on table public.user_profiles from authenticated;
grant insert (id, full_name, email) on table public.user_profiles to authenticated;
grant update (id, full_name, email) on table public.user_profiles to authenticated;

create or replace function public.admin_set_driver_blocked(target_user_id uuid, blocked boolean)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') <> 'admin' then
    raise exception 'Administrator access required' using errcode = '42501';
  end if;
  if target_user_id = auth.uid() then
    raise exception 'Administrators cannot block their own account';
  end if;
  update public.user_profiles set is_blocked = blocked where id = target_user_id;
  if not found then raise exception 'Driver profile not found'; end if;
end;
$$;
revoke all on function public.admin_set_driver_blocked(uuid, boolean) from public, anon;
grant execute on function public.admin_set_driver_blocked(uuid, boolean) to authenticated;

create or replace function public.is_chargespot_account_active()
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.user_profiles p where p.id = auth.uid() and p.is_blocked = false)
$$;
revoke all on function public.is_chargespot_account_active() from public, anon;
grant execute on function public.is_chargespot_account_active() to authenticated;

drop policy if exists "active accounts only sessions" on public.charging_sessions;
create policy "active accounts only sessions" on public.charging_sessions as restrictive for all to authenticated using ((select public.is_chargespot_account_active())) with check ((select public.is_chargespot_account_active()));
drop policy if exists "active accounts only vehicles" on public.vehicles;
create policy "active accounts only vehicles" on public.vehicles as restrictive for all to authenticated using ((select public.is_chargespot_account_active())) with check ((select public.is_chargespot_account_active()));
drop policy if exists "active accounts only reports" on public.station_reports;
create policy "active accounts only reports" on public.station_reports as restrictive for all to authenticated using ((select public.is_chargespot_account_active())) with check ((select public.is_chargespot_account_active()));
drop policy if exists "active accounts only notification preferences" on public.notification_preferences;
create policy "active accounts only notification preferences" on public.notification_preferences as restrictive for all to authenticated using ((select public.is_chargespot_account_active())) with check ((select public.is_chargespot_account_active()));
drop policy if exists "active accounts only payment methods" on public.payment_methods;
create policy "active accounts only payment methods" on public.payment_methods as restrictive for all to authenticated using ((select public.is_chargespot_account_active())) with check ((select public.is_chargespot_account_active()));
drop policy if exists "active accounts only reservations" on public.reservations;
create policy "active accounts only reservations" on public.reservations as restrictive for all to authenticated using ((select public.is_chargespot_account_active())) with check ((select public.is_chargespot_account_active()));
drop policy if exists "active accounts only payment transactions" on public.payment_transactions;
create policy "active accounts only payment transactions" on public.payment_transactions as restrictive for all to authenticated using ((select public.is_chargespot_account_active())) with check ((select public.is_chargespot_account_active()));
drop policy if exists "active accounts only chargers" on public.chargers;
create policy "active accounts only chargers" on public.chargers as restrictive for all to authenticated using ((select public.is_chargespot_account_active())) with check ((select public.is_chargespot_account_active()));

-- Persist planned charging windows.
alter table public.charging_sessions add column if not exists start_time timestamptz;
alter table public.charging_sessions add column if not exists end_time timestamptz;
