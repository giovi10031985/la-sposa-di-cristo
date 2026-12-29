alter table public.room_push_deliveries
  add column if not exists subscription_id uuid references public.room_push_subscriptions(id) on delete cascade;

alter table public.room_push_deliveries
  drop constraint if exists room_push_deliveries_room_id_user_id_notification_kind_key;

create unique index if not exists room_push_deliveries_room_subscription_kind_uidx
  on public.room_push_deliveries(room_id,subscription_id,notification_kind)
  where subscription_id is not null;

grant select, insert, update, delete on table public.room_push_deliveries to service_role;