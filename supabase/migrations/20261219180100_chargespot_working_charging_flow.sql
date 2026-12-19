-- Additive migration: original users, cards, vehicles and session history remain intact.
-- The virtual charging network is a simulation; no real hardware or money is involved.
create table if not exists public.cs_stations (
  id text primary key,
  name text not null check (length(btrim(name)) between 1 and 180),
  address text not null default '',
  city text not null default '',
  operator_name text not null default '',
  latitude double precision not null check (latitude between -90 and 90),
  longitude double precision not null check (longitude between -180 and 180),
  archived boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.cs_ports (
  id uuid primary key default gen_random_uuid(),
  station_id text not null references public.cs_stations(id),
  label text not null check (length(btrim(label)) between 1 and 80),
  connector text not null check (length(btrim(connector)) between 1 and 80),
  power_kw numeric not null check (power_kw > 0 and power_kw <= 500),
  price_per_kwh numeric(8,2) not null check (price_per_kwh >= 0 and price_per_kwh <= 100),
  sensor_status text not null default 'available' check (sensor_status in ('available','occupied','out_of_service')),
  archived boolean not null default false,
  unique (station_id,label)
);
alter table public.cs_stations enable row level security;
alter table public.cs_ports enable row level security;
revoke all on public.cs_stations, public.cs_ports from anon, authenticated;
-- All catalogue reads and writes are performed via the authorized RPCs.
alter table public.charging_sessions add column if not exists charger_port_id uuid references public.cs_ports(id);
alter table public.charging_sessions add column if not exists rate_per_kwh numeric(8,2);
alter table public.charging_sessions add column if not exists energy_kwh numeric(10,3);
alter table public.charging_sessions add column if not exists total_cost numeric(12,2);
alter table public.charging_sessions add column if not exists checked_in_at timestamptz;
alter table public.charging_sessions add column if not exists finished_at timestamptz;
alter table public.charging_sessions add column if not exists payment_status text;
alter table public.charging_sessions add column if not exists receipt_id uuid;
alter table public.charging_sessions add column if not exists charger_label text;
alter table public.reservations add column if not exists charger_port_id uuid references public.cs_ports(id);
alter table public.reservations add column if not exists charging_session_id uuid references public.charging_sessions(id);
alter table public.payment_transactions add column if not exists station_id text;
alter table public.payment_transactions add column if not exists charging_session_id uuid references public.charging_sessions(id);
alter table public.payment_transactions add column if not exists is_simulated boolean not null default false;
create unique index if not exists cs_one_reservation_per_session on public.reservations(charging_session_id) where charging_session_id is not null;
create index if not exists cs_reservation_port_window on public.reservations(charger_port_id,start_at,end_at) where status='reserved';
create index if not exists cs_session_port_status on public.charging_sessions(charger_port_id,status);
create unique index if not exists cs_one_successful_payment on public.payment_transactions(charging_session_id) where charging_session_id is not null and status='succeeded';
create index if not exists cs_payment_station_date on public.payment_transactions(station_id,created_at);

-- Existing app versions can still manage their old session records, but only
-- trusted server functions can change a new reservation or simulated payment.
create or replace function public.cs_protect_booking() returns trigger
language plpgsql set search_path='' as $$
begin
  if current_user in ('anon','authenticated') then
    if tg_op='DELETE' then
      if old.charger_port_id is not null or old.rate_per_kwh is not null then raise exception 'Use the ChargeSpot session actions'; end if;
    elsif tg_op='INSERT' then
      if new.charger_port_id is not null or new.rate_per_kwh is not null or new.energy_kwh is not null or new.total_cost is not null or new.payment_status is not null or new.receipt_id is not null then raise exception 'Use the ChargeSpot reservation API'; end if;
    else
      if old.charger_port_id is not null or new.charger_port_id is not null or old.rate_per_kwh is not null or new.rate_per_kwh is not null or new.energy_kwh is not null or new.total_cost is not null or new.payment_status is not null or new.receipt_id is not null then raise exception 'Use the ChargeSpot session actions'; end if;
    end if;
  end if;
  if tg_op='DELETE' then return old; end if;
  return new;
end $$;
drop trigger if exists cs_protect_booking on public.charging_sessions;
create trigger cs_protect_booking before insert or update or delete on public.charging_sessions for each row execute function public.cs_protect_booking();
revoke insert,update,delete on public.reservations,public.payment_transactions from authenticated,anon;

create or replace function public.cs_require_user() returns uuid language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or not public.is_chargespot_account_active() then raise exception 'Sign in with an active account'; end if;
 return auth.uid();
end $$;
create or replace function public.cs_require_admin() returns void language plpgsql stable security definer set search_path='' as $$
begin
 perform public.cs_require_user();
 if not public.is_chargespot_admin() then raise exception 'Administrator access required'; end if;
end $$;
create or replace function public.cs_expire_reservations() returns void language plpgsql security definer set search_path='' as $$
begin
  with expired as (
    select s.id from public.charging_sessions s
    where s.status='planned' and s.charger_port_id is not null
      and least(s.start_time + interval '15 minutes',s.end_time) <= now()
    for update skip locked
  ), changed as (
    update public.charging_sessions s set status='cancelled',updated_at=now()
    from expired e where s.id=e.id returning s.id
  )
  update public.reservations r set status='cancelled'
  from changed c where r.charging_session_id=c.id and r.status='reserved';
end $$;
create or replace function public.cs_port_status(p_port uuid) returns text language sql stable security definer set search_path='' as $$
  select case
    when p.archived or t.archived or p.sensor_status='out_of_service' then 'out_of_service'
    when p.sensor_status='occupied' or exists(select 1 from public.charging_sessions s where s.charger_port_id=p.id and s.status='charging') then 'occupied'
    when exists(select 1 from public.reservations r join public.charging_sessions s on s.id=r.charging_session_id
      where r.charger_port_id=p.id and r.status='reserved' and s.status='planned'
      and now() >= r.start_at - interval '15 minutes' and now() < least(r.start_at+interval '15 minutes',r.end_at)) then 'reserved'
    else 'available' end
  from public.cs_ports p join public.cs_stations t on t.id=p.station_id where p.id=p_port;
$$;
create or replace function public.cs_catalog() returns jsonb language plpgsql security definer set search_path='' as $$
begin
 perform public.cs_require_user();
 perform public.cs_expire_reservations();
 return coalesce((select jsonb_agg(to_jsonb(t)||jsonb_build_object('ports',coalesce((
   select jsonb_agg(to_jsonb(p)||jsonb_build_object('availability',public.cs_port_status(p.id)) order by p.label)
   from public.cs_ports p where p.station_id=t.id and not p.archived
 ),'[]'::jsonb)) order by t.name) from public.cs_stations t),'[]'::jsonb);
end $$;
create or replace function public.cs_validate_window(p_start timestamptz,p_end timestamptz) returns void language plpgsql stable set search_path='' as $$
begin
 if p_start is null or p_end is null or p_start < now()-interval '5 minutes' or p_end <= p_start or p_end-p_start > interval '12 hours' or p_start > now()+interval '90 days' then
  raise exception 'Choose a future charging window of up to 12 hours within 90 days';
 end if;
end $$;
create or replace function public.cs_book_session(p_station jsonb,p_port uuid,p_start timestamptz,p_end timestamptz) returns uuid language plpgsql security definer set search_path='' as $$
declare
 u uuid; sid text; st public.cs_stations%rowtype; port public.cs_ports%rowtype; session_id uuid; inserted_id text;
begin
 u:=public.cs_require_user(); perform public.cs_expire_reservations(); perform public.cs_validate_window(p_start,p_end);
 sid:=p_station->>'id';
 if sid is null or length(sid)>100 then raise exception 'Invalid station'; end if;
 -- A previously unmapped OSM station gets exactly one virtual port, at the
 -- fixed simulated tariff. Users cannot alter the configuration of existing ports.
 if sid ~ '^osm-(node|way|relation)-[0-9]+$' then
   insert into public.cs_stations(id,name,address,city,operator_name,latitude,longitude)
   values(sid,left(coalesce(nullif(btrim(p_station->>'name'),''),'EV charging station'),180),left(coalesce(p_station->>'address',''),200),left(coalesce(p_station->>'city',''),100),left(coalesce(p_station->>'operator',''),100),(p_station->>'latitude')::double precision,(p_station->>'longitude')::double precision)
   on conflict(id) do nothing returning id into inserted_id;
   if inserted_id is not null then
     insert into public.cs_ports(station_id,label,connector,power_kw,price_per_kwh)
     values(sid,'Port 1',left(coalesce(nullif(btrim(p_station->>'virtual_connector'),''),'CCS2'),80),50,1.00);
   end if;
 end if;
 select * into st from public.cs_stations where id=sid for update;
 if not found or st.archived then raise exception 'This station is unavailable'; end if;
 select * into port from public.cs_ports where station_id=sid and not archived and (p_port is null or id=p_port) order by label limit 1 for update;
 if not found or port.sensor_status<>'available' then raise exception 'This virtual charger is unavailable; choose another port'; end if;
 if exists(select 1 from public.reservations r join public.charging_sessions s on s.id=r.charging_session_id
  where r.charger_port_id=port.id and r.status='reserved'
  and ((s.status='planned' and r.start_at<p_end and r.end_at>p_start and least(r.start_at+interval '15 minutes',r.end_at)>now())
       or (s.status='charging' and (r.end_at>p_start or p_start<=now()+interval '15 minutes'))))
 then raise exception 'This charger is already reserved for this time; choose another window'; end if;
 insert into public.charging_sessions(user_id,station_id,station_name,station_address,operator_name,latitude,longitude,status,start_time,end_time,charger_port_id,charger_label,rate_per_kwh)
 values(u,st.id,st.name,st.address,st.operator_name,st.latitude,st.longitude,'planned',p_start,p_end,port.id,port.label,port.price_per_kwh) returning id into session_id;
 insert into public.reservations(user_id,station_id,station_name,start_at,end_at,status,charger_port_id,charging_session_id)
 values(u,st.id,st.name,p_start,p_end,'reserved',port.id,session_id);
 return session_id;
end $$;
create or replace function public.cs_session_action(p_session uuid,p_action text,p_start timestamptz default null,p_end timestamptz default null,p_energy numeric default null,p_success boolean default true) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid; s public.charging_sessions%rowtype; port public.cs_ports%rowtype; tx uuid; amount numeric;
begin
 u:=public.cs_require_user();
 perform public.cs_expire_reservations();
 select * into s from public.charging_sessions where id=p_session and user_id=u for update;
 if not found then raise exception 'Session not found'; end if;
 if s.charger_port_id is not null then select * into port from public.cs_ports where id=s.charger_port_id for update; end if;
 if p_action='reschedule' then
   if s.status<>'planned' or s.is_deleted then raise exception 'Only planned sessions can be changed'; end if;
   perform public.cs_validate_window(p_start,p_end);
   if s.charger_port_id is not null then
     if port.archived or port.sensor_status<>'available' or exists(select 1 from public.cs_stations t where t.id=port.station_id and t.archived) then raise exception 'This charger is unavailable'; end if;
     if exists(select 1 from public.reservations r join public.charging_sessions other on other.id=r.charging_session_id
       where r.charger_port_id=port.id and r.status='reserved' and other.id<>s.id
       and ((other.status='planned' and r.start_at<p_end and r.end_at>p_start and least(r.start_at+interval '15 minutes',r.end_at)>now())
         or (other.status='charging' and (r.end_at>p_start or p_start<=now()+interval '15 minutes')))) then raise exception 'Another driver has reserved this charger for that time'; end if;
     update public.reservations set start_at=p_start,end_at=p_end where charging_session_id=s.id and status='reserved';
   end if;
   update public.charging_sessions set start_time=p_start,end_time=p_end,updated_at=now() where id=s.id;
 elsif p_action in ('cancel','archive') then
   if s.status='charging' then raise exception 'End the charging session before removing it'; end if;
   if p_action='cancel' and s.status<>'planned' then raise exception 'Only planned sessions may be cancelled'; end if;
   if s.status='planned' then
     update public.reservations set status='cancelled' where charging_session_id=s.id;
     update public.charging_sessions set status='cancelled',updated_at=now() where id=s.id;
   end if;
   if p_action='archive' then update public.charging_sessions set is_deleted=true,updated_at=now() where id=s.id; end if;
 elsif p_action='start' then
   if s.status<>'planned' or s.is_deleted then raise exception 'Only planned sessions may check in'; end if;
   if s.start_time is null or s.end_time is null or now()<s.start_time-interval '15 minutes' or now()>=least(s.start_time+interval '15 minutes',s.end_time) then raise exception 'Check in within 15 minutes of the reserved start time'; end if;
   if s.charger_port_id is not null and (port.archived or port.sensor_status<>'available' or exists(select 1 from public.cs_stations t where t.id=port.station_id and t.archived) or exists(select 1 from public.charging_sessions other where other.charger_port_id=port.id and other.id<>s.id and other.status='charging')) then raise exception 'This charger is occupied or out of service'; end if;
   update public.charging_sessions set status='charging',checked_in_at=now(),rate_per_kwh=coalesce(rate_per_kwh,1.00),updated_at=now() where id=s.id;
 elsif p_action='finish' then
   if s.status<>'charging' or p_energy is null or p_energy<=0 or p_energy>300 or p_energy::text='NaN' then raise exception 'Enter simulated delivered energy between 0 and 300 kWh'; end if;
   amount:=round(p_energy*coalesce(s.rate_per_kwh,1.00),2);
   update public.charging_sessions set status='completed',energy_kwh=p_energy,total_cost=amount,finished_at=now(),payment_status='pending',updated_at=now() where id=s.id;
   update public.reservations set status='completed' where charging_session_id=s.id;
 elsif p_action='pay' then
   if s.status<>'completed' or s.total_cost is null or s.payment_status='succeeded' then raise exception 'No unpaid charging bill is available'; end if;
   insert into public.payment_transactions(user_id,station_id,charging_session_id,amount,currency,status,is_simulated)
   values(u,s.station_id,s.id,s.total_cost,'SAR',case when p_success then 'succeeded' else 'failed' end,true) returning id into tx;
   update public.charging_sessions set payment_status=case when p_success then 'succeeded' else 'failed' end,receipt_id=case when p_success then tx else null end,updated_at=now() where id=s.id;
 else raise exception 'Unknown charging session action';
 end if;
 select * into s from public.charging_sessions where id=p_session;
 return to_jsonb(s);
end $$;
create or replace function public.cs_admin_station(p_station jsonb,p_archive boolean default false) returns text language plpgsql security definer set search_path='' as $$
declare sid text; existing public.cs_stations%rowtype;
begin
 perform public.cs_require_admin(); perform public.cs_expire_reservations();
 sid:=coalesce(nullif(p_station->>'id',''),'managed-'||gen_random_uuid()::text);
 select * into existing from public.cs_stations where id=sid for update;
 if p_archive then
   if not found then
     insert into public.cs_stations(id,name,address,city,operator_name,latitude,longitude,archived)
     values(sid,left(p_station->>'name',180),coalesce(p_station->>'address',''),coalesce(p_station->>'city',''),coalesce(p_station->>'operator',''),(p_station->>'latitude')::double precision,(p_station->>'longitude')::double precision,true);
   else
     if exists(select 1 from public.charging_sessions s where s.station_id=sid and s.charger_port_id is not null and s.status in ('planned','charging') and not s.is_deleted) then raise exception 'Cancel or complete active reservations before removing this station'; end if;
     update public.cs_stations set archived=true where id=sid;
   end if;
 else
   insert into public.cs_stations(id,name,address,city,operator_name,latitude,longitude,archived)
   values(sid,btrim(p_station->>'name'),coalesce(p_station->>'address',''),coalesce(p_station->>'city',''),coalesce(p_station->>'operator',''),(p_station->>'latitude')::double precision,(p_station->>'longitude')::double precision,false)
   on conflict(id) do update set name=excluded.name,address=excluded.address,city=excluded.city,operator_name=excluded.operator_name,latitude=excluded.latitude,longitude=excluded.longitude,archived=false;
 end if;
 return sid;
end $$;
create or replace function public.cs_admin_port(p_station text,p_port uuid,p_label text,p_connector text,p_power numeric,p_price numeric,p_status text,p_archive boolean default false) returns uuid language plpgsql security definer set search_path='' as $$
declare pid uuid; old public.cs_ports%rowtype;
begin
 perform public.cs_require_admin(); perform public.cs_expire_reservations();
 perform 1 from public.cs_stations where id=p_station and not archived for update;
 if not found then raise exception 'Save an active station before adding a charger'; end if;
 if p_port is not null then
   select * into old from public.cs_ports where id=p_port and station_id=p_station for update;
   if not found then raise exception 'Charger not found'; end if;
 end if;
 if p_archive then
   if p_port is null then raise exception 'No charger selected'; end if;
   if exists(select 1 from public.charging_sessions s where s.charger_port_id=p_port and s.status in ('planned','charging') and not s.is_deleted) then raise exception 'This charger has active reservations'; end if;
   update public.cs_ports set archived=true where id=p_port; return p_port;
 end if;
 if p_port is null then
   insert into public.cs_ports(station_id,label,connector,power_kw,price_per_kwh,sensor_status)
   values(p_station,btrim(p_label),btrim(p_connector),p_power,p_price,p_status) returning id into pid;
 else
   update public.cs_ports set label=btrim(p_label),connector=btrim(p_connector),power_kw=p_power,price_per_kwh=p_price,sensor_status=p_status where id=p_port returning id into pid;
 end if;
 return pid;
end $$;
-- Only the authenticated API entry points are callable from the app.
revoke all on function public.cs_require_user(), public.cs_require_admin(),public.cs_expire_reservations(),public.cs_port_status(uuid),public.cs_validate_window(timestamptz,timestamptz) from public,anon,authenticated;
revoke all on function public.cs_catalog(),public.cs_book_session(jsonb,uuid,timestamptz,timestamptz),public.cs_session_action(uuid,text,timestamptz,timestamptz,numeric,boolean),public.cs_admin_station(jsonb,boolean),public.cs_admin_port(text,uuid,text,text,numeric,numeric,text,boolean) from public,anon;
grant execute on function public.cs_catalog(),public.cs_book_session(jsonb,uuid,timestamptz,timestamptz),public.cs_session_action(uuid,text,timestamptz,timestamptz,numeric,boolean),public.cs_admin_station(jsonb,boolean),public.cs_admin_port(text,uuid,text,text,numeric,numeric,text,boolean) to authenticated;
-- Own payment receipts are readable for ordinary drivers; writes stay server-side.
drop policy if exists "drivers read own payments" on public.payment_transactions;
create policy "drivers read own payments" on public.payment_transactions for select to authenticated using ((select auth.uid())=user_id);
grant select on public.payment_transactions to authenticated;
