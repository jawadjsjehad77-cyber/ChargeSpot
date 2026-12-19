-- Do not let an early check-in interrupt another driver's active reservation.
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

-- This helper only reads trusted JWT metadata and does not need elevated SQL privileges.
alter function public.is_chargespot_admin() security invoker;
revoke all on function public.is_chargespot_admin() from public,anon;
grant execute on function public.is_chargespot_admin() to authenticated;
