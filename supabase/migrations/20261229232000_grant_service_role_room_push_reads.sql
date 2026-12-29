grant select on table public.studio_biblico_rooms to service_role;
grant select on table public.studio_biblico_reservations to service_role;
grant select, insert, update, delete on table public.room_push_subscriptions to service_role;
grant select, insert, update, delete on table public.room_push_deliveries to service_role;