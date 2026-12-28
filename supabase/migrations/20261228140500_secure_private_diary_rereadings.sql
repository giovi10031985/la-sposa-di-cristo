-- Richiede una sessione attiva per aggiungere, leggere o eliminare
-- le riletture personali collegate alle proprie riflessioni.
drop policy if exists "Aggiungi riletture al proprio diario"
  on public.diario_riletture;
create policy "Aggiungi riletture al proprio diario"
  on public.diario_riletture
  for insert to authenticated
  with check (
    (select auth.uid()) = user_id
    and coalesce(public.is_current_session_active(), false)
    and exists (
      select 1 from public.diario_spirituale d
      where d.id = diario_riletture.riflessione_id
        and d.user_id = (select auth.uid())
        and d.tipo = 'riflessione'
    )
  );

drop policy if exists "Elimina le proprie riletture"
  on public.diario_riletture;
create policy "Elimina le proprie riletture"
  on public.diario_riletture
  for delete to authenticated
  using (
    (select auth.uid()) = user_id
    and coalesce(public.is_current_session_active(), false)
    and exists (
      select 1 from public.diario_spirituale d
      where d.id = diario_riletture.riflessione_id
        and d.user_id = (select auth.uid())
        and d.tipo = 'riflessione'
    )
  );

drop policy if exists "Leggi le proprie riletture"
  on public.diario_riletture;
create policy "Leggi le proprie riletture"
  on public.diario_riletture
  for select to authenticated
  using (
    (select auth.uid()) = user_id
    and coalesce(public.is_current_session_active(), false)
    and exists (
      select 1 from public.diario_spirituale d
      where d.id = diario_riletture.riflessione_id
        and d.user_id = (select auth.uid())
        and d.tipo = 'riflessione'
    )
  );
