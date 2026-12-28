-- Allow signed-in users to submit prayer requests through the Data API,
-- while enforcing ownership and a currently valid session at the database layer.
grant insert on table public.community_prayer_requests to authenticated;

drop policy if exists "Invia richieste di preghiera personali" on public.community_prayer_requests;
create policy "Invia richieste di preghiera personali"
on public.community_prayer_requests
for insert to authenticated
with check (
  user_id = (select auth.uid())
  and coalesce(public.is_current_session_active(), false)
);

drop policy if exists "Cancella le proprie richieste di preghiera" on public.community_prayer_requests;
create policy "Cancella le proprie richieste di preghiera"
on public.community_prayer_requests
for delete to authenticated
using (
  (select auth.uid()) = user_id
  and coalesce(public.is_current_session_active(), false)
);
