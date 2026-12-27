create table if not exists public.diario_riletture (
    id uuid primary key default gen_random_uuid(),
    riflessione_id uuid not null references public.diario_spirituale(id) on delete cascade,
    user_id uuid not null references auth.users(id) on delete cascade,
    contenuto text not null check (char_length(btrim(contenuto)) between 1 and 3000),
    created_at timestamptz not null default now()
);

alter table public.diario_riletture enable row level security;

drop policy if exists "Leggi le proprie riletture" on public.diario_riletture;
create policy "Leggi le proprie riletture"
on public.diario_riletture for select
to authenticated
using (
    (select auth.uid()) = user_id
    and exists (
        select 1 from public.diario_spirituale d
        where d.id = riflessione_id
          and d.user_id = (select auth.uid())
          and d.tipo = 'riflessione'
    )
);

drop policy if exists "Aggiungi riletture al proprio diario" on public.diario_riletture;
create policy "Aggiungi riletture al proprio diario"
on public.diario_riletture for insert
to authenticated
with check (
    (select auth.uid()) = user_id
    and exists (
        select 1 from public.diario_spirituale d
        where d.id = riflessione_id
          and d.user_id = (select auth.uid())
          and d.tipo = 'riflessione'
    )
);

drop policy if exists "Elimina le proprie riletture" on public.diario_riletture;
create policy "Elimina le proprie riletture"
on public.diario_riletture for delete
to authenticated
using (
    (select auth.uid()) = user_id
    and exists (
        select 1 from public.diario_spirituale d
        where d.id = riflessione_id
          and d.user_id = (select auth.uid())
          and d.tipo = 'riflessione'
    )
);

revoke all on table public.diario_riletture from anon, public;
grant select, insert, delete on table public.diario_riletture to authenticated;
