-- Impedisce di leggere le intenzioni private tramite una sessione revocata.
create or replace function public.list_my_intentions()
returns table(
  id uuid,
  contenuto text,
  created_at timestamp with time zone
)
language sql
stable
security definer
set search_path to ''
as $function$
  select d.id, d.contenuto, d.created_at
  from public.diario_spirituale d
  where d.user_id = (select auth.uid())
    and (select auth.uid()) is not null
    and d.tipo = 'intenzione'
    and coalesce(public.is_current_session_active(), false)
  order by d.created_at desc;
$function$;
