-- Richiede una sessione ancora attiva anche per gli inserimenti e le cancellazioni dirette di «Ti ascolto».
-- Le policy mantengono i vincoli di proprietà e moderazione e impediscono l'uso di sessioni revocate.

drop policy if exists ti_ascolto_posts_insert_pending_own on public.ti_ascolto_posts;
create policy ti_ascolto_posts_insert_pending_own
on public.ti_ascolto_posts
for insert
to authenticated
with check (
  user_id = (select auth.uid())
  and status = 'pending'
  and reviewed_at is null
  and reviewed_by is null
  and coalesce(public.is_current_session_active(), false)
);

drop policy if exists ti_ascolto_posts_delete_own on public.ti_ascolto_posts;
create policy ti_ascolto_posts_delete_own
on public.ti_ascolto_posts
for delete
to authenticated
using (
  user_id = (select auth.uid())
  and coalesce(public.is_current_session_active(), false)
);

drop policy if exists ti_ascolto_replies_insert_pending_own on public.ti_ascolto_replies;
create policy ti_ascolto_replies_insert_pending_own
on public.ti_ascolto_replies
for insert
to authenticated
with check (
  user_id = (select auth.uid())
  and status = 'pending'
  and reviewed_at is null
  and reviewed_by is null
  and coalesce(public.is_current_session_active(), false)
  and exists (
    select 1
    from public.ti_ascolto_posts p
    where p.id = ti_ascolto_replies.post_id
      and p.status = 'approved'
  )
);

drop policy if exists ti_ascolto_replies_delete_own on public.ti_ascolto_replies;
create policy ti_ascolto_replies_delete_own
on public.ti_ascolto_replies
for delete
to authenticated
using (
  user_id = (select auth.uid())
  and coalesce(public.is_current_session_active(), false)
);
