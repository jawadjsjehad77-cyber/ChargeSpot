-- Reject already-ended time windows and archive multiple Activity items atomically.
create or replace function public.cs_validate_window(p_start timestamptz,p_end timestamptz) returns void language plpgsql stable set search_path='' as $$
begin
 if p_start is null or p_end is null or p_start < now()-interval '5 minutes' or p_end <= now() or p_end <= p_start or p_end-p_start > interval '12 hours' or p_start > now()+interval '90 days' then
  raise exception 'Choose a future charging window of up to 12 hours within 90 days';
 end if;
end $$;
create or replace function public.cs_archive_sessions(p_ids uuid[]) returns integer language plpgsql security definer set search_path='' as $$
declare sid uuid; affected integer:=0;
begin
 perform public.cs_require_user();
 for sid in select distinct unnest(p_ids) loop
   perform public.cs_session_action(sid,'archive');
   affected:=affected+1;
 end loop;
 return affected;
end $$;
revoke all on function public.cs_archive_sessions(uuid[]) from public,anon;
grant execute on function public.cs_archive_sessions(uuid[]) to authenticated;
-- The catalogue and booking APIs also perform expiry on demand.
-- Cron ensures missed check-ins are released even when no app is open.
create extension if not exists pg_cron with schema pg_catalog;
select cron.schedule('chargespot-release-expired-reservations','* * * * *','select public.cs_expire_reservations()');
