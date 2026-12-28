-- Le richieste di sostegno sono private: non entrano nella bacheca pubblica.
create table if not exists public.community_help_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  category text not null check (category in ('ascolto','supporto_pratico','orientamento_servizi','altro')),
  content text not null check (char_length(content) between 20 and 2000),
  status text not null default 'pending' check (status in ('pending','in_carico','chiusa')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  reviewed_by uuid references auth.users(id) on delete set null
);
create index if not exists community_help_requests_user_idx on public.community_help_requests(user_id, created_at desc);
create index if not exists community_help_requests_pending_idx on public.community_help_requests(status, created_at asc);
alter table public.community_help_requests enable row level security;
revoke all on table public.community_help_requests from anon, authenticated;

create or replace function public.submit_community_help_request(p_category text,p_content text)
returns uuid language plpgsql security definer set search_path = '' as $function$
declare v_uid uuid := (select auth.uid()); v_id uuid;
begin
 if v_uid is null then raise exception 'Accesso richiesto'; end if;
 if p_category not in ('ascolto','supporto_pratico','orientamento_servizi','altro') then raise exception 'Categoria non valida'; end if;
 if char_length(trim(coalesce(p_content,''))) < 20 or char_length(trim(coalesce(p_content,''))) > 2000 then raise exception 'La richiesta deve contenere da 20 a 2000 caratteri'; end if;
 insert into public.community_help_requests(user_id,category,content)
 values(v_uid,p_category,trim(p_content)) returning id into v_id;
 return v_id;
end;
$function$;

create or replace function public.list_my_community_help_requests()
returns table(id uuid,category text,content text,status text,created_at timestamptz)
language sql stable security definer set search_path = '' as $function$
 select h.id,h.category,h.content,h.status,h.created_at
 from public.community_help_requests h
 where h.user_id=(select auth.uid()) and (select auth.uid()) is not null
 order by h.created_at desc limit 100;
$function$;

create or replace function public.delete_my_community_help_request(p_request_id uuid)
returns boolean language plpgsql security definer set search_path = '' as $function$
declare affected integer;
begin
 if (select auth.uid()) is null then return false; end if;
 delete from public.community_help_requests h
 where h.id=p_request_id and h.user_id=(select auth.uid());
 get diagnostics affected=row_count;
 return affected=1;
end;
$function$;

create or replace function public.list_pending_community_help_requests()
returns table(id uuid,category text,content text,status text,created_at timestamptz)
language plpgsql security definer set search_path = '' as $function$
begin
 if (select auth.uid()) is null or not exists(select 1 from private.testimony_moderators m where m.user_id=(select auth.uid())) then
  raise exception 'Accesso riservato ai moderatori';
 end if;
 return query
 select h.id,h.category,h.content,h.status,h.created_at
 from public.community_help_requests h
 where h.status in ('pending','in_carico')
 order by h.created_at asc limit 200;
end;
$function$;

create or replace function public.update_community_help_request_status(p_request_id uuid,p_status text)
returns boolean language plpgsql security definer set search_path = '' as $function$
declare affected integer;
begin
 if (select auth.uid()) is null or not exists(select 1 from private.testimony_moderators m where m.user_id=(select auth.uid())) then
  raise exception 'Accesso riservato ai moderatori';
 end if;
 if p_status not in ('in_carico','chiusa') then raise exception 'Stato non valido'; end if;
 update public.community_help_requests
 set status=p_status,updated_at=now(),reviewed_by=(select auth.uid())
 where id=p_request_id and status in ('pending','in_carico');
 get diagnostics affected=row_count;
 return affected=1;
end;
$function$;

revoke all on function public.submit_community_help_request(text,text) from public,anon;
revoke all on function public.list_my_community_help_requests() from public,anon;
revoke all on function public.delete_my_community_help_request(uuid) from public,anon;
revoke all on function public.list_pending_community_help_requests() from public,anon;
revoke all on function public.update_community_help_request_status(uuid,text) from public,anon;
grant execute on function public.submit_community_help_request(text,text) to authenticated;
grant execute on function public.list_my_community_help_requests() to authenticated;
grant execute on function public.delete_my_community_help_request(uuid) to authenticated;
grant execute on function public.list_pending_community_help_requests() to authenticated;
grant execute on function public.update_community_help_request_status(uuid,text) to authenticated;
