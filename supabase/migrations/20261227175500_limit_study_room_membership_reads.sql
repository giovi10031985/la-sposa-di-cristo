-- Replace table-wide membership reads with the two non-identifying
-- fields used by the interface. RLS still limits rows to the current user.
revoke select on table public.studio_biblico_members
from public, anon, authenticated;
grant select (room_id, joined_at) on table public.studio_biblico_members
to authenticated;
