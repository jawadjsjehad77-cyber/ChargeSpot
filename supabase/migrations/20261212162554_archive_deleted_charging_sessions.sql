alter table public.charging_sessions
  add column if not exists is_deleted boolean not null default false;

create index if not exists charging_sessions_user_deleted_created_idx
  on public.charging_sessions (user_id, is_deleted, created_at desc);
