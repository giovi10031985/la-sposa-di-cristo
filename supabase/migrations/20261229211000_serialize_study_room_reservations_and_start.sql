create or replace function public.reserve_study_room(p_room_id uuid)
returns table(reserved boolean, reservation_count bigint)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null or not coalesce(public.is_current_session_active(),false) then
    raise exception 'Sessione non valida o scaduta.';
  end if;

  perform 1
  from public.studio_biblico_rooms r
  where r.id = p_room_id
    and r.room_mode = 'scheduled'
    and r.status = 'scheduled'
    and r.scheduled_at > now()
  for update;

  if not found then
    raise exception 'Questo incontro non è più disponibile per la prenotazione.';
  end if;

  insert into public.studio_biblico_reservations(room_id,user_id)
  values (p_room_id,v_user_id)
  on conflict (room_id,user_id) do nothing;

  return query
    select
      exists (
        select 1 from public.studio_biblico_reservations mine
        where mine.room_id = p_room_id and mine.user_id = v_user_id
      ),
      (select count(*) from public.studio_biblico_reservations total where total.room_id = p_room_id);
end;
$function$;

revoke all on function public.reserve_study_room(uuid) from public, anon;
grant execute on function public.reserve_study_room(uuid) to authenticated;
