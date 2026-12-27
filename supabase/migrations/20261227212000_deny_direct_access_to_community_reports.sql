create policy "No direct access to community reports"
on public.community_reports
for all
to anon, authenticated
using (false)
with check (false);