drop policy if exists "studio rooms visible to signed-in community" on public.studio_biblico_rooms;
create policy "studio rooms visible to signed-in community"
on public.studio_biblico_rooms for select to authenticated
using (status = 'open' or host_id = (select auth.uid()));
