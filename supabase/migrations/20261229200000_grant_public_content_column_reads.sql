-- Allow the public UI to read only the fields needed for approved public reflections and testimonies.
-- RLS continues to decide which rows are visible; private diary rows remain owner-only.
grant select (id, titolo, versetto, riferimento_biblico, meditazione, preghiera, created_at, tipo, contenuto, approvata, media_type, pubblicato)
on public.diario_spirituale to anon, authenticated;

-- Public community comments expose only their public content fields.
grant select (id, parent_reflection_id, content, created_at, approved)
on public.community_comments to anon, authenticated;

-- Authenticated public comment reads must also come from the current active session.
drop policy if exists "Leggi commenti pubblici approvati o propri" on public.community_comments;
create policy "Leggi commenti pubblici approvati o propri"
on public.community_comments
for select
to authenticated
using (
  coalesce(public.is_current_session_active(), false)
  and (
    user_id = (select auth.uid())
    or (
      approved = true
      and exists (
        select 1
        from public.diario_spirituale d
        where d.id = community_comments.parent_reflection_id
          and d.tipo = 'riflessione'
          and d.pubblicato = true
      )
    )
  )
);
