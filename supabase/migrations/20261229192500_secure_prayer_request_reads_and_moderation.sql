drop policy if exists "Leggi richieste approvate o proprie" on public.community_prayer_requests;

create policy "Leggi richieste approvate o proprie"
on public.community_prayer_requests
for select
to authenticated
using (
  coalesce(public.is_current_session_active(), false)
  and ((select auth.uid()) = user_id or approved = true)
);

-- Prevent users from approving their own submissions.
revoke insert on table public.community_prayer_requests from authenticated;
grant insert (user_id, content) on table public.community_prayer_requests to authenticated;
