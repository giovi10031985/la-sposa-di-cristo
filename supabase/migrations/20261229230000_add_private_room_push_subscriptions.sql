create table if not exists public.room_push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  endpoint text not null unique,
  p256dh text not null,
  auth text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint room_push_endpoint_length check (char_length(endpoint) between 1 and 2048),
  constraint room_push_p256dh_length check (char_length(p256dh) between 1 and 256),
  constraint room_push_auth_length check (char_length(auth) between 1 and 256)
);
create index if not exists room_push_subscriptions_user_id_idx on public.room_push_subscriptions(user_id);
alter table public.room_push_subscriptions enable row level security;
revoke all on table public.room_push_subscriptions from public, anon, authenticated;
grant all on table public.room_push_subscriptions to service_role;

create table if not exists public.room_push_deliveries (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.studio_biblico_rooms(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  notification_kind text not null check (notification_kind in ('reminder_15m','scheduled_now','live_started')),
  created_at timestamptz not null default now(),
  unique(room_id,user_id,notification_kind)
);
alter table public.room_push_deliveries enable row level security;
revoke all on table public.room_push_deliveries from public, anon, authenticated;
grant all on table public.room_push_deliveries to service_role;