-- ChargeSpot schema. Already applied to project bitgdkdmfkatwnjngrxf.
-- Safe to re-run: policies are dropped before recreation.
create table if not exists public.user_profiles (id uuid primary key references auth.users(id) on delete cascade, full_name text not null default '', email text, role text not null default 'user', is_blocked boolean not null default false, created_at timestamptz not null default now());
create table if not exists public.vehicles (id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade, make text not null, model text not null, year text, plate text, created_at timestamptz not null default now());
create table if not exists public.charging_sessions (id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade, station_id text, station_name text not null, station_address text, operator_name text, latitude double precision, longitude double precision, status text not null default 'planned' check (status in ('planned','charging','completed','cancelled')), created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table if not exists public.station_reports (id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade, title text not null, description text not null default '', status text not null default 'Submitted', created_at timestamptz not null default now());
create table if not exists public.notification_preferences (user_id uuid primary key references auth.users(id) on delete cascade, mode text not null default 'all_changes' check (mode in ('off','session_end','all_changes')), updated_at timestamptz not null default now());

-- Tables and columns that were originally configured in the hosted database.
alter table public.vehicles add column if not exists connector_type text;
alter table public.vehicles add column if not exists battery_capacity_kwh numeric;
alter table public.charging_sessions add column if not exists scheduled_at timestamptz;
alter table public.charging_sessions add column if not exists is_demo boolean not null default false;
alter table public.charging_sessions add column if not exists is_deleted boolean not null default false;
create table if not exists public.payment_methods (id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade, provider text not null default 'manual', provider_payment_method_id text, brand text, cardholder_name text not null, last4 text check (last4 ~ '^[0-9]{4}$'), exp_month integer check (exp_month between 1 and 12), exp_year integer, is_default boolean not null default false, created_at timestamptz not null default now());
create table if not exists public.reservations (id uuid primary key default gen_random_uuid(), user_id uuid references auth.users(id) on delete cascade, station_id text, station_name text not null, start_at timestamptz not null, end_at timestamptz, status text not null default 'reserved' check (status in ('reserved','cancelled','completed')), created_at timestamptz not null default now(), is_demo boolean not null default false);
create table if not exists public.chargers (id uuid primary key default gen_random_uuid(), station_name text not null, station_address text not null default '', connector_type text, power_kw numeric, status text not null default 'active' check (status in ('active','flagged','out_of_service')), occupancy_rate numeric not null default 0 check (occupancy_rate between 0 and 100), created_at timestamptz not null default now(), updated_at timestamptz not null default now(), is_demo boolean not null default false);
create table if not exists public.payment_transactions (id uuid primary key default gen_random_uuid(), user_id uuid references auth.users(id) on delete cascade, amount numeric not null default 0, currency text not null default 'SAR', status text not null default 'pending' check(status in ('pending','succeeded','failed','refunded')), created_at timestamptz not null default now(), is_demo boolean not null default false);
alter table public.payment_methods enable row level security;
alter table public.reservations enable row level security;
alter table public.chargers enable row level security;
alter table public.payment_transactions enable row level security;
create or replace function public.is_chargespot_admin() returns boolean language sql stable set search_path='' as $$ select coalesce((auth.jwt()->'app_metadata'->>'role')='admin',false) $$;
revoke all on function public.is_chargespot_admin() from public,anon;
grant execute on function public.is_chargespot_admin() to authenticated;
drop policy if exists "payment methods are private to owner" on public.payment_methods;
create policy "payment methods are private to owner" on public.payment_methods for all to authenticated using ((select auth.uid())=user_id) with check ((select auth.uid())=user_id);
drop policy if exists "reservations are private to owner" on public.reservations;
create policy "reservations are private to owner" on public.reservations for all to authenticated using ((select auth.uid())=user_id) with check ((select auth.uid())=user_id);
drop policy if exists "admins manage chargers" on public.chargers;
create policy "admins manage chargers" on public.chargers for all to authenticated using ((select public.is_chargespot_admin())) with check ((select public.is_chargespot_admin()));
drop policy if exists "drivers can read active chargers" on public.chargers;
create policy "drivers can read active chargers" on public.chargers for select to authenticated using (status='active');
grant select,insert,update,delete on public.payment_methods,public.reservations,public.chargers to authenticated;
grant select on public.payment_transactions to authenticated;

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



-- Administrator read permissions for operational reporting.
drop policy if exists "admins read all profiles" on public.user_profiles;
create policy "admins read all profiles" on public.user_profiles for select to authenticated using ((select public.is_chargespot_admin()));
drop policy if exists "admins read all vehicles" on public.vehicles;
create policy "admins read all vehicles" on public.vehicles for select to authenticated using ((select public.is_chargespot_admin()));
drop policy if exists "admins read all sessions" on public.charging_sessions;
create policy "admins read all sessions" on public.charging_sessions for select to authenticated using ((select public.is_chargespot_admin()));
drop policy if exists "admins read all reports" on public.station_reports;
create policy "admins read all reports" on public.station_reports for select to authenticated using ((select public.is_chargespot_admin()));
drop policy if exists "admins read all reservations" on public.reservations;
create policy "admins read all reservations" on public.reservations for select to authenticated using ((select public.is_chargespot_admin()));
drop policy if exists "admins read all payments" on public.payment_transactions;
create policy "admins read all payments" on public.payment_transactions for select to authenticated using ((select public.is_chargespot_admin()));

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
