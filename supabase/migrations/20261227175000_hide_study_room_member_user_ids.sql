-- Keep participant account identifiers out of direct client reads.
-- Membership SELECT remains protected by RLS (user_id = auth.uid()); clients
-- only need the room_id to check their own membership.
revoke select (user_id) on table public.studio_biblico_members
from public, anon, authenticated;
