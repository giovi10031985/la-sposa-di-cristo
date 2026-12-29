-- Comments must enter moderation as unapproved; clients cannot set approval metadata.
drop policy if exists "Gli utenti autenticati inviano commenti alle riflessioni pubbli" on public.community_comments;
create policy "Gli utenti autenticati inviano commenti alle riflessioni pubbli"
on public.community_comments for insert to authenticated
with check (
  user_id = (select auth.uid())
  and approved = false
  and coalesce(public.is_current_session_active(), false)
  and exists (
    select 1 from public.diario_spirituale d
    where d.id = community_comments.parent_reflection_id
      and d.tipo = 'riflessione'
      and d.pubblicato = true
  )
);
revoke insert on table public.community_comments from authenticated;
grant insert (parent_reflection_id, user_id, content) on table public.community_comments to authenticated;

-- Ti ascolto: server/database defaults assign pending status and timestamps.
revoke insert on table public.ti_ascolto_posts from authenticated;
grant insert (user_id, content, display_name, is_anonymous) on table public.ti_ascolto_posts to authenticated;
revoke insert on table public.ti_ascolto_replies from authenticated;
grant insert (post_id, user_id, content, display_name, is_anonymous) on table public.ti_ascolto_replies to authenticated;
