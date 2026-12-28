create table if not exists public.community_help_messages (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.community_help_requests(id) on delete cascade,
  sender_user_id uuid not null references auth.users(id) on delete cascade,
  sender_kind text not null check (sender_kind in ('richiedente','moderatore')),
  content text not null check (char_length(btrim(content)) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index if not exists community_help_messages_request_created_idx on public.community_help_messages(request_id, created_at asc);
alter table public.community_help_messages enable row level security;
revoke all on table public.community_help_messages from public, anon, authenticated;

create or replace function public.list_community_help_messages(p_request_id uuid)
returns table(id uuid, sender_kind text, content text, created_at timestamptz)
language plpgsql security definer set search_path = ''
as $$
declare v_user_id uuid := auth.uid();
begin
  if v_user_id is null or not public.is_current_session_active() then
    raise exception 'Sessione non valida' using errcode = '28000';
  end if;
  if not exists (
    select 1 from public.community_help_requests r
    where r.id = p_request_id and (r.user_id = v_user_id or exists (
      select 1 from private.testimony_moderators m where m.user_id = v_user_id
    ))
  ) then raise exception 'Richiesta non accessibile' using errcode = '42501'; end if;
  return query select m.id, m.sender_kind, m.content, m.created_at
    from public.community_help_messages m where m.request_id = p_request_id
    order by m.created_at asc, m.id asc;
end;
$$;

create or replace function public.send_community_help_message(p_request_id uuid, p_content text)
returns boolean language plpgsql security definer set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_is_moderator boolean;
  v_owner_id uuid;
  v_status text;
  v_content text := btrim(coalesce(p_content, ''));
begin
  if v_user_id is null or not public.is_current_session_active() then
    raise exception 'Sessione non valida' using errcode = '28000';
  end if;
  if char_length(v_content) not between 1 and 2000 then
    raise exception 'Il messaggio deve contenere da 1 a 2000 caratteri' using errcode = '22023';
  end if;
  select r.user_id, r.status into v_owner_id, v_status
    from public.community_help_requests r where r.id = p_request_id for update;
  if not found then raise exception 'Richiesta non trovata' using errcode = 'P0002'; end if;
  select exists (select 1 from private.testimony_moderators m where m.user_id = v_user_id) into v_is_moderator;
  if v_owner_id <> v_user_id and not v_is_moderator then
    raise exception 'Richiesta non accessibile' using errcode = '42501';
  end if;
  if v_status = 'chiusa' then raise exception 'La conversazione è chiusa' using errcode = '55000'; end if;
  insert into public.community_help_messages(request_id, sender_user_id, sender_kind, content)
    values (p_request_id, v_user_id, case when v_is_moderator and v_owner_id <> v_user_id then 'moderatore' else 'richiedente' end, v_content);
  if v_is_moderator then
    update public.community_help_requests set status = 'in_carico', reviewed_by = v_user_id, updated_at = now()
      where id = p_request_id and status = 'pending';
  end if;
  return true;
end;
$$;
revoke all on function public.list_community_help_messages(uuid) from public, anon;
revoke all on function public.send_community_help_message(uuid, text) from public, anon;
grant execute on function public.list_community_help_messages(uuid) to authenticated;
grant execute on function public.send_community_help_message(uuid, text) to authenticated;
