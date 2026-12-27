create table if not exists public.studio_biblico_rooms (
  id uuid primary key default gen_random_uuid(),
  host_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 4 and 100),
  bible_reference text not null check (char_length(btrim(bible_reference)) between 2 and 120),
  description text not null default '' check (char_length(description) <= 1000),
  status text not null default 'open' check (status in ('open','closed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists studio_biblico_rooms_open_created_idx
  on public.studio_biblico_rooms (created_at desc) where status = 'open';
create index if not exists studio_biblico_rooms_host_idx
  on public.studio_biblico_rooms (host_id, created_at desc);

create table if not exists public.studio_biblico_members (
  room_id uuid not null references public.studio_biblico_rooms(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (room_id, user_id)
);
create index if not exists studio_biblico_members_user_idx
  on public.studio_biblico_members (user_id, joined_at desc);

alter table public.studio_biblico_rooms enable row level security;
alter table public.studio_biblico_members enable row level security;
revoke all on public.studio_biblico_rooms from anon, authenticated;
revoke all on public.studio_biblico_members from anon, authenticated;
grant select, insert, update, delete on public.studio_biblico_rooms to authenticated;
grant select, insert, delete on public.studio_biblico_members to authenticated;

create policy "studio rooms visible to signed-in community"
on public.studio_biblico_rooms for select to authenticated
using (status = 'open' or host_id = (select auth.uid()));
create policy "members create their own study rooms"
on public.studio_biblico_rooms for insert to authenticated
with check (host_id = (select auth.uid()));
create policy "hosts update their own study rooms"
on public.studio_biblico_rooms for update to authenticated
using (host_id = (select auth.uid()))
with check (host_id = (select auth.uid()));
create policy "hosts delete their own study rooms"
on public.studio_biblico_rooms for delete to authenticated
using (host_id = (select auth.uid()));

create policy "members see their own study memberships"
on public.studio_biblico_members for select to authenticated
using (user_id = (select auth.uid()) or exists (
  select 1 from public.studio_biblico_rooms r
  where r.id = room_id and r.host_id = (select auth.uid())
));
create policy "signed-in members join open study rooms"
on public.studio_biblico_members for insert to authenticated
with check (
  user_id = (select auth.uid()) and exists (
    select 1 from public.studio_biblico_rooms r
    where r.id = room_id and r.status = 'open'
  )
);
create policy "members or hosts leave study rooms"
on public.studio_biblico_members for delete to authenticated
using (
  user_id = (select auth.uid()) or exists (
    select 1 from public.studio_biblico_rooms r
    where r.id = room_id and r.host_id = (select auth.uid())
  )
);
