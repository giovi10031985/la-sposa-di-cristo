-- Impedisce di leggere le riflessioni personali tramite una sessione revocata.
create or replace function public.list_my_reflections()
returns table(
  id uuid,
  tipo text,
  categoria text,
  titolo text,
  versetto text,
  riferimento_biblico text,
  meditazione text,
  preghiera text,
  created_at timestamp with time zone,
  pubblicato boolean
)
language sql
stable
security definer
set search_path to ''
as $function$
  select
    d.id,
    d.tipo,
    d.categoria,
    d.titolo,
    d.versetto,
    d.riferimento_biblico,
    d.meditazione,
    d.preghiera,
    d.created_at,
    d.pubblicato
  from public.diario_spirituale d
  where d.user_id = (select auth.uid())
    and (select auth.uid()) is not null
    and d.tipo = 'riflessione'
    and coalesce(public.is_current_session_active(), false)
  order by d.created_at desc;
$function$;
