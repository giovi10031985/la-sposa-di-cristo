alter table public.studio_biblico_rooms
  add column room_mode text not null default 'instant',
  add column scheduled_at timestamptz;

alter table public.studio_biblico_rooms
  add constraint studio_biblico_rooms_mode_check
    check (room_mode in ('instant','scheduled')),
  add constraint studio_biblico_rooms_schedule_check
    check (
      (room_mode = 'instant' and scheduled_at is null and status in ('open','closed'))
      or
      (room_mode = 'scheduled' and scheduled_at is not null and status in ('scheduled','open','closed'))
    );

create index studio_biblico_rooms_schedule_idx
  on public.studio_biblico_rooms (scheduled_at asc)
  where room_mode = 'scheduled' and status in ('scheduled','open');

create table public.studio_biblico_reservations (
  room_id uuid not null references public.studio_biblico_rooms(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  reserved_at timestamptz not null default now(),
  primary key (room_id,user_id)
);

create index studio_biblico_reservations_user_idx
  on public.studio_biblico_reservations (user_id,reserved_at desc);

alter table public.studio_biblico_reservations enable row level security;
revoke all on public.studio_biblico_reservations from public, anon, authenticated;

drop policy if exists "members create their own study rooms" on public.studio_biblico_rooms;
create policy "members create their own study rooms"
  on public.studio_biblico_rooms
  for insert to authenticated
  with check (
    coalesce(public.is_current_session_active(),false)
    and host_id = (select auth.uid())
    and (
      (room_mode = 'instant' and status = 'open' and scheduled_at is null)
      or
      (room_mode = 'scheduled' and status = 'scheduled' and scheduled_at > now())
    )
  );

create or replace function public.list_open_study_rooms(p_room_id uuid default null)
returns table(
  id uuid,
  is_host boolean,
  title text,
  bible_reference text,
  description text,
  study_notes text,
  study_sources text,
  room_type text,
  status text,
  created_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $function$
  select
    r.id,
    r.host_id = (select auth.uid()) as is_host,
    r.title,
    r.bible_reference,
    r.description,
    r.study_notes,
    r.study_sources,
    r.room_type,
    r.status,
    r.created_at
  from public.studio_biblico_rooms r
  where (select auth.uid()) is not null
    and coalesce(public.is_current_session_active(),false)
    and r.status = 'open'
    and (p_room_id is null or r.id = p_room_id)
  order by r.created_at desc
  limit case when p_room_id is null then 30 else 1 end;
$function$;

create or replace function public.list_scheduled_study_rooms()
returns table(
  id uuid,
  is_host boolean,
  is_reserved boolean,
  reservation_count bigint,
  title text,
  bible_reference text,
  description text,
  study_notes text,
  study_sources text,
  room_type text,
  status text,
  scheduled_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $function$
  select
    r.id,
    r.host_id = (select auth.uid()) as is_host,
    exists (
      select 1 from public.studio_biblico_reservations mine
      where mine.room_id = r.id and mine.user_id = (select auth.uid())
    ) as is_reserved,
    (select count(*) from public.studio_biblico_reservations total where total.room_id = r.id) as reservation_count,
    r.title,
    r.bible_reference,
    r.description,
    r.study_notes,
    r.study_sources,
    r.room_type,
    r.status,
    r.scheduled_at
  from public.studio_biblico_rooms r
  where (select auth.uid()) is not null
    and coalesce(public.is_current_session_active(),false)
    and r.room_mode = 'scheduled'
    and (
      (r.status = 'scheduled' and (r.scheduled_at > now() or r.host_id = (select auth.uid())))
      or r.status = 'open'
    )
  order by r.scheduled_at asc
  limit 50;
$function$;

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
    and r.scheduled_at > now();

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

create or replace function public.cancel_study_room_reservation(p_room_id uuid)
returns table(cancelled boolean, reservation_count bigint)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_deleted integer := 0;
begin
  if v_user_id is null or not coalesce(public.is_current_session_active(),false) then
    raise exception 'Sessione non valida o scaduta.';
  end if;

  delete from public.studio_biblico_reservations
  where room_id = p_room_id and user_id = v_user_id;

  get diagnostics v_deleted = row_count;

  return query
    select
      v_deleted > 0,
      (select count(*) from public.studio_biblico_reservations total where total.room_id = p_room_id);
end;
$function$;

create or replace function public.start_scheduled_study_room(p_room_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_room public.studio_biblico_rooms%rowtype;
begin
  if v_user_id is null or not coalesce(public.is_current_session_active(),false) then
    raise exception 'Sessione non valida o scaduta.';
  end if;

  select * into v_room
  from public.studio_biblico_rooms r
  where r.id = p_room_id
  for update;

  if not found or v_room.host_id <> v_user_id then
    raise exception 'Solo chi ha creato l’incontro può avviare la diretta.';
  end if;

  if v_room.room_mode <> 'scheduled' or v_room.status <> 'scheduled' then
    raise exception 'Questo incontro non è in programma o è già stato avviato.';
  end if;

  if v_room.scheduled_at > now() then
    raise exception 'La diretta potrà essere avviata all’orario programmato.';
  end if;

  update public.studio_biblico_rooms
  set status = 'open', updated_at = now()
  where id = p_room_id;

  insert into public.studio_biblico_members(room_id,user_id)
  values (p_room_id,v_user_id)
  on conflict (room_id,user_id) do nothing;

  return true;
end;
$function$;

revoke all on function public.list_scheduled_study_rooms() from public, anon;
revoke all on function public.reserve_study_room(uuid) from public, anon;
revoke all on function public.cancel_study_room_reservation(uuid) from public, anon;
revoke all on function public.start_scheduled_study_room(uuid) from public, anon;
grant execute on function public.list_scheduled_study_rooms() to authenticated;
grant execute on function public.reserve_study_room(uuid) to authenticated;
grant execute on function public.cancel_study_room_reservation(uuid) to authenticated;
grant execute on function public.start_scheduled_study_room(uuid) to authenticated;
