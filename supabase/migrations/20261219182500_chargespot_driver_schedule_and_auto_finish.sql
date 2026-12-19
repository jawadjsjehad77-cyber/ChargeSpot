-- Account-level reservation overlap, clear check-in errors and automatic
-- simulated completion. Existing bookings and payment records are preserved.
create index if not exists cs_session_driver_window on public.charging_sessions(user_id,start_time,end_time) where status in ('planned','charging') and not is_deleted;

create or replace function public.cs_assert_driver_window(p_user uuid,p_start timestamptz,p_end timestamptz,p_exclude uuid)
returns void language plpgsql set search_path='' as $$
begin
 if exists(select 1 from public.charging_sessions s
   where s.user_id=p_user and s.id is distinct from p_exclude and not s.is_deleted
   and s.status in ('planned','charging')
   and s.start_time<p_end and s.end_time>p_start
   and (s.status='charging' or least(s.start_time+interval '15 minutes',s.end_time)>now()))
 then raise exception 'You already have a charging reservation during this time. Choose a different time or modify your existing reservation'; end if;
end $$;
revoke all on function public.cs_assert_driver_window(uuid,timestamptz,timestamptz,uuid) from public,anon,authenticated;

-- The scheduled job and catalogue now also complete charging when the reserved
-- window ends. Estimated energy = virtual power × elapsed hours, capped at
-- 300 kWh; no actual charger or real payment is involved.
create or replace function public.cs_expire_reservations() returns void language plpgsql security definer set search_path='' as $$
begin
 with expired as (
   select s.id from public.charging_sessions s where s.status='planned' and s.charger_port_id is not null
    and least(s.start_time+interval '15 minutes',s.end_time)<=now() for update skip locked
 ), changed as (
   update public.charging_sessions s set status='cancelled',updated_at=now()
   from expired e where s.id=e.id returning s.id
 )
 update public.reservations r set status='cancelled' from changed c where r.charging_session_id=c.id and r.status='reserved';

 with elapsed as (
   select s.id,least(300::numeric,greatest(0::numeric,round(coalesce(p.power_kw,50)*extract(epoch from (s.end_time-s.checked_in_at))/3600,3))) as kwh
   from public.charging_sessions s left join public.cs_ports p on p.id=s.charger_port_id
   where s.status='charging' and s.end_time<=now() and s.checked_in_at is not null
   for update of s skip locked
 ), finished as (
   update public.charging_sessions s set status='completed',energy_kwh=e.kwh,
      total_cost=round(e.kwh*coalesce(s.rate_per_kwh,1.00),2),finished_at=s.end_time,
      payment_status='pending',updated_at=now()
   from elapsed e where s.id=e.id returning s.id
 )
 update public.reservations r set status='completed' from finished f where r.charging_session_id=f.id and r.status='reserved';
end $$;
revoke all on function public.cs_expire_reservations() from public,anon,authenticated;

create or replace function public.cs_book_session(p_station jsonb,p_port uuid,p_start timestamptz,p_end timestamptz) returns uuid language plpgsql security definer set search_path='' as $$
declare
 u uuid; sid text; st public.cs_stations%rowtype; port public.cs_ports%rowtype; session_id uuid; inserted_id text;
begin
 u:=public.cs_require_user();
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(u::text,42));
 perform public.cs_expire_reservations(); perform public.cs_validate_window(p_start,p_end);
 perform public.cs_assert_driver_window(u,p_start,p_end,null);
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
declare u uuid; s public.charging_sessions%rowtype; port public.cs_ports%rowtype; tx uuid; amount numeric; replacement uuid;
begin
 u:=public.cs_require_user();
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(u::text,42));
 perform public.cs_expire_reservations();
 select * into s from public.charging_sessions where id=p_session and user_id=u for update;
 if not found then raise exception 'Session not found'; end if;
 if s.charger_port_id is not null then select * into port from public.cs_ports where id=s.charger_port_id for update; end if;
 if p_action='reschedule' then
   if s.status<>'planned' or s.is_deleted then raise exception 'Only planned sessions can be changed'; end if;
   perform public.cs_validate_window(p_start,p_end);
   perform public.cs_assert_driver_window(u,p_start,p_end,s.id);
   -- Upgrade historical planned activities lacking a virtual port to a real
   -- virtual-network reservation rather than silently charging an unheld port.
   if s.charger_port_id is null then
     update public.charging_sessions set status='cancelled',is_deleted=true,updated_at=now() where id=s.id;
     replacement:=public.cs_book_session(jsonb_build_object('id',s.station_id,'name',s.station_name,'address',s.station_address,'operator',s.operator_name,'latitude',s.latitude,'longitude',s.longitude),null,p_start,p_end);
     select * into s from public.charging_sessions where id=replacement;
     return to_jsonb(s);
   end if;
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
   if s.charger_port_id is null or s.start_time is null or s.end_time is null then raise exception 'Choose a reservation time for this older activity before checking in'; end if;
   if now()<s.start_time-interval '15 minutes' then raise exception 'Check-in has not opened yet. Check in up to 15 minutes before the reserved start time, or modify your reservation'; end if;
   if now()>=least(s.start_time+interval '15 minutes',s.end_time) then raise exception 'Check-in has expired. Please reserve a new time'; end if;
   if exists(select 1 from public.charging_sessions other where other.user_id=u and other.id<>s.id and other.status='charging' and not other.is_deleted) then raise exception 'You already have an active charging session. End it before checking in'; end if;
   if s.charger_port_id is not null and (port.archived or port.sensor_status<>'available' or exists(select 1 from public.cs_stations t where t.id=port.station_id and t.archived) or exists(select 1 from public.charging_sessions other where other.charger_port_id=port.id and other.id<>s.id and other.status='charging')
      or exists(select 1 from public.reservations r join public.charging_sessions other on other.id=r.charging_session_id
        where r.charger_port_id=port.id and other.id<>s.id and r.status='reserved' and other.status='planned'
        and r.start_at<=now() and now()<least(r.start_at+interval '15 minutes',r.end_at))) then raise exception 'This charger is occupied or out of service'; end if;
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

