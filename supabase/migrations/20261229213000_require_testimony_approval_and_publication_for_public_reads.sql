drop policy if exists "Leggi contenuti pubblici" on public.diario_spirituale;
create policy "Leggi contenuti pubblici"
on public.diario_spirituale
for select
to anon
using (
  (tipo = 'riflessione' and pubblicato = true)
  or (tipo = 'testimonianza' and approvata = true and pubblicato = true)
);

drop policy if exists "Leggi diario personale e contenuti pubblici" on public.diario_spirituale;
create policy "Leggi diario personale e contenuti pubblici"
on public.diario_spirituale
for select
to authenticated
using (
  (
    user_id = (select auth.uid())
    and coalesce(public.is_current_session_active(), false)
  )
  or (tipo = 'riflessione' and pubblicato = true)
  or (tipo = 'testimonianza' and approvata = true and pubblicato = true)
);
