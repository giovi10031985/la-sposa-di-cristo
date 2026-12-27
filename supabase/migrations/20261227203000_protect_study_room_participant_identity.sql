-- Keep the stable host account UUID out of direct client reads.
-- The SECURITY DEFINER RPC returns only the fields needed by the community UI,
-- and always scopes rows to open rooms (or the authenticated user's own room).
create or replace function public.list_open_study_rooms(p_room_id uuid default null)
returns table (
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
    and (
      (p_room_id is null and (r.status = 'open' or r.host_id = (select auth.uid())))
      or
      (p_room_id is not null and r.id = p_room_id
        and (r.status = 'open' or r.host_id = (select auth.uid())))
    )
  order by r.created_at desc
  limit case when p_room_id is null then 30 else 1 end;
$function$;

revoke all on function public.list_open_study_rooms(uuid) from public, anon;
grant execute on function public.list_open_study_rooms(uuid) to authenticated;

-- The browser only needs the room ID for owner-scoped updates/deletes and
-- insert-returning. All descriptive data and the host flag come from the RPC.
revoke select on table public.studio_biblico_rooms from public, anon, authenticated;
grant select (id) on table public.studio_biblico_rooms to authenticated;

-- Participants can inspect only their own membership row, never the list
-- of other members' stable account UUIDs, including when they host a room.
drop policy if exists "members see their own study memberships" on public.studio_biblico_members;
create policy "members see only their own study membership"
on public.studio_biblico_members
for select
to authenticated
using (user_id = (select auth.uid()));
