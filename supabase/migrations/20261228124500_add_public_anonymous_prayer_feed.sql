-- La bacheca pubblica riceve esclusivamente i campi anonimi.
-- user_id rimane interno e non viene restituito dalla funzione.
create or replace function public.list_approved_prayer_requests()
returns table (
  id uuid,
  content text,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $function$
  select r.id, r.content, r.created_at
  from public.community_prayer_requests as r
  where r.approved = true
  order by r.created_at desc;
$function$;

revoke all on function public.list_approved_prayer_requests() from public, anon, authenticated;
grant execute on function public.list_approved_prayer_requests() to anon, authenticated;
