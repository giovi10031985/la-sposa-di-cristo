-- Ripristina l'invio dei commenti e richiede una sessione attiva
-- sia per l'invio sia per la cancellazione dei propri commenti.
grant insert on public.community_comments to authenticated;

drop policy if exists "Gli utenti autenticati inviano commenti alle riflessioni pubbliche"
  on public.community_comments;

create policy "Gli utenti autenticati inviano commenti alle riflessioni pubbliche"
  on public.community_comments
  for insert
  to authenticated
  with check (
    user_id = (select auth.uid())
    and coalesce(public.is_current_session_active(), false)
    and exists (
      select 1
      from public.diario_spirituale d
      where d.id = community_comments.parent_reflection_id
        and d.tipo = 'riflessione'
        and d.pubblicato = true
    )
  );

drop policy if exists "Cancella i propri commenti"
  on public.community_comments;

create policy "Cancella i propri commenti"
  on public.community_comments
  for delete
  to authenticated
  using (
    (select auth.uid()) = user_id
    and coalesce(public.is_current_session_active(), false)
  );
