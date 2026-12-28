-- Require a valid, non-revoked auth session for all study-room access.
-- Applied directly to the hosted database and verified against pg_policies.

alter policy "members or hosts leave study rooms"
on public.studio_biblico_members
using (
  coalesce(public.is_current_session_active(), false)
  and (
    user_id = (select auth.uid())
    or exists (
      select 1 from public.studio_biblico_rooms r
      where r.id = studio_biblico_members.room_id
        and r.host_id = (select auth.uid())
    )
  )
);

alter policy "members see only their own study membership"
on public.studio_biblico_members
using (
  coalesce(public.is_current_session_active(), false)
  and user_id = (select auth.uid())
);

alter policy "signed-in members join open study rooms"
on public.studio_biblico_members
with check (
  coalesce(public.is_current_session_active(), false)
  and user_id = (select auth.uid())
  and exists (
    select 1 from public.studio_biblico_rooms r
    where r.id = studio_biblico_members.room_id
      and r.status = 'open'
  )
);

alter policy "hosts delete their own study rooms"
on public.studio_biblico_rooms
using (
  coalesce(public.is_current_session_active(), false)
  and host_id = (select auth.uid())
);

alter policy "hosts update their own study rooms"
on public.studio_biblico_rooms
using (
  coalesce(public.is_current_session_active(), false)
  and host_id = (select auth.uid())
)
with check (
  coalesce(public.is_current_session_active(), false)
  and host_id = (select auth.uid())
);

alter policy "members create their own study rooms"
on public.studio_biblico_rooms
with check (
  coalesce(public.is_current_session_active(), false)
  and host_id = (select auth.uid())
);

alter policy "studio rooms visible to signed-in community"
on public.studio_biblico_rooms
using (
  coalesce(public.is_current_session_active(), false)
  and (status = 'open' or host_id = (select auth.uid()))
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
    and coalesce(public.is_current_session_active(), false)
    and (
      (p_room_id is null and (r.status = 'open' or r.host_id = (select auth.uid())))
      or
      (p_room_id is not null and r.id = p_room_id
        and (r.status = 'open' or r.host_id = (select auth.uid())))
    )
  order by r.created_at desc
  limit case when p_room_id is null then 30 else 1 end;
$function$;
