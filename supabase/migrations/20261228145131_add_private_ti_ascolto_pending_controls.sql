-- Consente a ogni persona di vedere e ritirare soltanto i propri messaggi ancora in revisione.
create or replace function public.list_my_pending_ti_ascolto_items()
returns table (
  item_kind text,
  id uuid,
  post_id uuid,
  content text,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $function$
  select 'post'::text, p.id, null::uuid, p.content, p.created_at
  from public.ti_ascolto_posts p
  where p.user_id = (select auth.uid())
    and p.status = 'pending'
  union all
  select 'reply'::text, r.id, r.post_id, r.content, r.created_at
  from public.ti_ascolto_replies r
  where r.user_id = (select auth.uid())
    and r.status = 'pending'
  order by 5 desc;
$function$;

create or replace function public.withdraw_my_pending_ti_ascolto_item(
  p_kind text,
  p_item_id uuid
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  affected integer;
begin
  if auth.uid() is null then
    raise exception 'Accesso richiesto';
  end if;

  if p_kind = 'post' then
    delete from public.ti_ascolto_posts
    where id = p_item_id
      and user_id = auth.uid()
      and status = 'pending';
  elsif p_kind = 'reply' then
    delete from public.ti_ascolto_replies
    where id = p_item_id
      and user_id = auth.uid()
      and status = 'pending';
  else
    raise exception 'Tipo di contenuto non valido';
  end if;

  get diagnostics affected = row_count;
  return affected = 1;
end;
$function$;

revoke all on function public.list_my_pending_ti_ascolto_items() from public, anon;
grant execute on function public.list_my_pending_ti_ascolto_items() to authenticated;
revoke all on function public.withdraw_my_pending_ti_ascolto_item(text, uuid) from public, anon;
grant execute on function public.withdraw_my_pending_ti_ascolto_item(text, uuid) to authenticated;
