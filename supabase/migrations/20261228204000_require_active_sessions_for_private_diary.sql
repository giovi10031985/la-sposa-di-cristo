-- Require a valid current session for all private diary access and writes.
-- Public reflections and approved testimonies remain readable as before.
drop policy if exists "Cancella dal proprio diario" on public.diario_spirituale;
create policy "Cancella dal proprio diario" on public.diario_spirituale
for delete to authenticated
using ((select auth.uid()) = user_id and coalesce(public.is_current_session_active(),false));

drop policy if exists "Crea nel proprio diario" on public.diario_spirituale;
create policy "Crea nel proprio diario" on public.diario_spirituale
for insert to authenticated
with check ((select auth.uid()) = user_id and coalesce(public.is_current_session_active(),false));

drop policy if exists "Leggi diario personale e contenuti pubblici" on public.diario_spirituale;
create policy "Leggi diario personale e contenuti pubblici" on public.diario_spirituale
for select to authenticated
using (
  (((select auth.uid()) = user_id) and coalesce(public.is_current_session_active(),false))
  or ((tipo = 'riflessione') and (pubblicato = true))
  or ((tipo = 'testimonianza') and (approvata = true))
);

drop policy if exists "Modifica il proprio diario" on public.diario_spirituale;
create policy "Modifica il proprio diario" on public.diario_spirituale
for update to authenticated
using ((select auth.uid()) = user_id and coalesce(public.is_current_session_active(),false))
with check ((select auth.uid()) = user_id and coalesce(public.is_current_session_active(),false));
