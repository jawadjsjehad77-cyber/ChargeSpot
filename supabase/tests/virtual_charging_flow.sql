-- Integration exercise: all test users, station, reservations and payments are rolled back.
begin;
do $$
declare
  admin_id uuid:=gen_random_uuid(); driver_id uuid:=gen_random_uuid();
  sid text; pid uuid; pid2 uuid; first_booking uuid; second_booking uuid; expired_booking uuid; auto_booking uuid; distant_booking uuid;
  row_data jsonb; conflict_blocked boolean:=false; forbidden boolean:=false;
  station jsonb;
begin
  insert into auth.users(id,aud,role,email,created_at,updated_at)
    values(admin_id,'authenticated','authenticated','cs-test-'||admin_id||'@example.invalid',now(),now()),
          (driver_id,'authenticated','authenticated','cs-test-'||driver_id||'@example.invalid',now(),now());
  insert into public.user_profiles(id,full_name,email) values(admin_id,'Integration admin','cs-test-'||admin_id||'@example.invalid'),(driver_id,'Integration driver','cs-test-'||driver_id||'@example.invalid')
    on conflict(id) do nothing;
  perform set_config('request.jwt.claim.sub',admin_id::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',admin_id,'role','authenticated','app_metadata',jsonb_build_object('role','admin'))::text,true);
  station:=jsonb_build_object('name','Integration station','address','Test','latitude',24.7,'longitude',46.7);
  sid:=public.cs_admin_station(station);
  pid:=public.cs_admin_port(sid,null,'Port 1','CCS2',50,1.5,'available');
  pid2:=public.cs_admin_port(sid,null,'Port 2','Type 2',22,2.00,'available');
  station:=station||jsonb_build_object('id',sid);
  first_booking:=public.cs_book_session(station,pid,now()+interval '2 minutes',now()+interval '1 hour');
  begin
    perform public.cs_book_session(station,pid2,now()+interval '5 minutes',now()+interval '30 minutes');
    raise exception 'Driver overlap accepted';
  exception when others then
    if sqlerrm not like 'You already have a charging reservation%' then raise; end if;
  end;
  distant_booking:=public.cs_book_session(station,pid2,now()+interval '3 hours',now()+interval '4 hours');
  begin
    perform public.cs_session_action(distant_booking,'start');
    raise exception 'Early check-in accepted';
  exception when others then
    if sqlerrm not like 'Check-in has not opened%' then raise; end if;
  end;
  begin
    perform public.cs_session_action(distant_booking,'reschedule',now()+interval '5 minutes',now()+interval '30 minutes');
    raise exception 'Driver overlap on edit accepted';
  exception when others then
    if sqlerrm not like 'You already have a charging reservation%' then raise; end if;
  end;
  perform public.cs_session_action(distant_booking,'cancel');
  perform set_config('request.jwt.claim.sub',driver_id::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',driver_id,'role','authenticated','app_metadata',jsonb_build_object('role','driver'))::text,true);
  begin
    perform public.cs_admin_station(station);
  exception when others then
    if sqlerrm='Administrator access required' then forbidden:=true; else raise; end if;
  end;
  if not forbidden then raise exception 'Driver was allowed to alter the station'; end if;
  begin
    perform public.cs_book_session(station,pid,now()+interval '5 minutes',now()+interval '30 minutes');
  exception when others then
    if sqlerrm like 'This charger is already reserved%' then conflict_blocked:=true; else raise; end if;
  end;
  if not conflict_blocked then raise exception 'Overlapping booking was not rejected'; end if;
  perform set_config('request.jwt.claim.sub',admin_id::text,true);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',admin_id,'role','authenticated','app_metadata',jsonb_build_object('role','admin'))::text,true);
  row_data:=public.cs_session_action(first_booking,'reschedule',now()+interval '3 minutes',now()+interval '1 hour');
  if (row_data->>'start_time')::timestamptz<>now()+interval '3 minutes' then raise exception 'Reschedule did not persist'; end if;
  row_data:=public.cs_session_action(first_booking,'start');
  if row_data->>'status'<>'charging' then raise exception 'Check-in failed'; end if;
  row_data:=public.cs_session_action(first_booking,'finish',p_energy=>20);
  if (row_data->>'total_cost')::numeric<>30 then raise exception 'Incorrect simulated cost'; end if;
  row_data:=public.cs_session_action(first_booking,'pay',p_success=>false);
  if row_data->>'payment_status'<>'failed' then raise exception 'Payment failure not recorded'; end if;
  row_data:=public.cs_session_action(first_booking,'pay',p_success=>true);
  if row_data->>'payment_status'<>'succeeded' or row_data->>'receipt_id' is null then raise exception 'Receipt missing'; end if;
  if public.cs_port_status(pid)<>'available' then raise exception 'Port still held after completion'; end if;
  second_booking:=public.cs_book_session(station,pid,now()+interval '30 minutes',now()+interval '1 hour');
  row_data:=public.cs_session_action(second_booking,'cancel');
  if row_data->>'status'<>'cancelled' then raise exception 'Cancellation not persisted'; end if;
  expired_booking:=public.cs_book_session(station,pid,now()+interval '2 hours',now()+interval '3 hours');
  update public.charging_sessions set start_time=now()-interval '20 minutes',end_time=now()+interval '30 minutes' where id=expired_booking;
  update public.reservations set start_at=now()-interval '20 minutes',end_at=now()+interval '30 minutes' where charging_session_id=expired_booking;
  perform public.cs_expire_reservations();
  if (select status from public.charging_sessions where id=expired_booking)<>'cancelled' then raise exception 'Missed check-in not released'; end if;
  auto_booking:=public.cs_book_session(station,pid2,now()+interval '1 minute',now()+interval '30 minutes');
  perform public.cs_session_action(auto_booking,'start');
  update public.charging_sessions set checked_in_at=now()-interval '1 hour',start_time=now()-interval '1 hour',end_time=now()-interval '1 minute' where id=auto_booking;
  perform public.cs_expire_reservations();
  if not exists(select 1 from public.charging_sessions where id=auto_booking and status='completed' and payment_status='pending' and energy_kwh>0 and total_cost>0) then raise exception 'Automatic finish failed'; end if;
  if public.cs_port_status(pid2)<>'available' then raise exception 'Automatically finished charger not released'; end if;
  if public.cs_archive_sessions(array[first_booking])<>1 then raise exception 'Archive failed'; end if;
  if not exists(select 1 from public.charging_sessions where id=first_booking and is_deleted and status='completed') then raise exception 'Archived history lost'; end if;
  raise notice 'PASS: administrator permissions, booking overlap, edit, check-in, cost, payment failure/retry, receipt, cancel, expiry, driver overlap, early check-in, automatic finish and history';
end $$;
rollback;
