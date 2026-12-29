create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;

create or replace function public.get_room_push_vapid_config()
returns jsonb
language sql
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'public_key', (select decrypted_secret from vault.decrypted_secrets where name = 'room_push_vapid_public'),
    'private_key', (select decrypted_secret from vault.decrypted_secrets where name = 'room_push_vapid_private'),
    'subject', (select decrypted_secret from vault.decrypted_secrets where name = 'room_push_vapid_subject'),
    'cron_token', (select decrypted_secret from vault.decrypted_secrets where name = 'room_push_cron_token')
  );
$$;
revoke all on function public.get_room_push_vapid_config() from public, anon, authenticated;
grant execute on function public.get_room_push_vapid_config() to service_role;

select cron.schedule(
  'room-push-dispatch-every-minute',
  '* * * * *',
  $job$
    select net.http_post(
      url := 'https://zpjbyimdznyjfrmkblwn.supabase.co/functions/v1/room-push-dispatch',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || (select decrypted_secret from vault.decrypted_secrets where name = 'room_push_cron_token')
      ),
      body := '{}'::jsonb,
      timeout_milliseconds := 10000
    );
  $job$
);