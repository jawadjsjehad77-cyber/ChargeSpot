-- Run in Supabase Dashboard > SQL Editor.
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
create policy "profiles are private to owner" on public.user_profiles for all using (auth.uid() = id) with check (auth.uid() = id);
create policy "vehicles are private to owner" on public.vehicles for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "sessions are private to owner" on public.charging_sessions for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "reports are private to owner" on public.station_reports for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "notification settings are private to owner" on public.notification_preferences for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.user_profiles (id, full_name, email) values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''), new.email) on conflict (id) do update set email = excluded.email;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();
