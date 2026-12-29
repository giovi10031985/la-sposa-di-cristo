-- Require a currently active authenticated session for direct reads
-- of approved or own pending "Ti ascolto" posts and replies.
-- Public visitors continue to use the anonymous-safe feed RPCs.

drop policy if exists ti_ascolto_posts_read_approved_or_owner on public.ti_ascolto_posts;
create policy ti_ascolto_posts_read_approved_or_owner
on public.ti_ascolto_posts
for select
to authenticated
using (
  coalesce(public.is_current_session_active(), false)
  and (status = 'approved' or user_id = (select auth.uid()))
);

drop policy if exists ti_ascolto_replies_read_approved_or_owner on public.ti_ascolto_replies;
create policy ti_ascolto_replies_read_approved_or_owner
on public.ti_ascolto_replies
for select
to authenticated
using (
  coalesce(public.is_current_session_active(), false)
  and (status = 'approved' or user_id = (select auth.uid()))
);
