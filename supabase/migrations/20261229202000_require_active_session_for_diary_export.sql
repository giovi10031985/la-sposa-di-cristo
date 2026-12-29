-- Require a live Auth session before exporting private diary content.
create or replace function public.export_my_diary()
returns table(
  tipo text,
  titolo text,
  versetto text,
  riferimento_biblico text,
  meditazione text,
  preghiera text,
  contenuto text,
  created_at timestamptz,
  pubblicato boolean,
  approvata boolean
)
language sql
stable
security definer
set search_path = ''
as $function$
  select
    d.tipo,
    d.titolo,
    d.versetto,
    d.riferimento_biblico,
    d.meditazione,
    d.preghiera,
    d.contenuto,
    d.created_at,
    d.pubblicato,
    d.approvata
  from public.diario_spirituale d
  where d.user_id = (select auth.uid())
    and (select auth.uid()) is not null
    and coalesce(public.is_current_session_active(), false)
  order by d.created_at asc;
$function$;
