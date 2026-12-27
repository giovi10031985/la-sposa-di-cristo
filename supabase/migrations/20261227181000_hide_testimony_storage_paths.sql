-- Keep storage object keys (which include the owner's account UUID) out of
-- direct table reads. Owners can retrieve only their own pending attachment paths.
revoke select (media_path) on table public.diario_spirituale
from public, anon, authenticated;

create or replace function public.list_my_pending_testimony_media()
returns table (id uuid, media_path text)
language sql
stable
security definer
set search_path = ''
as $function$
  select d.id, d.media_path
  from public.diario_spirituale d
  where (select auth.uid()) is not null
    and d.user_id = (select auth.uid())
    and d.tipo = 'testimonianza'
    and d.approvata = false
    and d.media_path is not null;
$function$;

revoke all on function public.list_my_pending_testimony_media() from public, anon;
grant execute on function public.list_my_pending_testimony_media() to authenticated;
