create or replace function public.approve_testimony(p_testimony_id uuid)
returns boolean
language plpgsql
security definer
set search_path to ''
as $function$
declare
  affected integer;
begin
  if not coalesce(public.is_current_session_active(), false)
     or not exists (
       select 1
       from private.testimony_moderators m
       where m.user_id = (select auth.uid())
     ) then
    raise exception 'Accesso non autorizzato';
  end if;

  update public.diario_spirituale
  set approvata = true,
      pubblicato = true,
      updated_at = now()
  where id = p_testimony_id
    and tipo = 'testimonianza'
    and approvata = false
    and pubblicato = false;

  get diagnostics affected = row_count;
  return affected = 1;
end;
$function$;
