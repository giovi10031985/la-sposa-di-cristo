-- Restore the minimal SELECT privileges needed by the room UI.
-- RLS still restricts room rows to open rooms or rooms hosted by the current user.
grant select (id) on public.studio_biblico_rooms to authenticated;

-- Membership lookup exposes only the room identifier; the existing RLS policy
-- limits visible rows to the current user's own active-session memberships.
grant select (room_id) on public.studio_biblico_members to authenticated;
