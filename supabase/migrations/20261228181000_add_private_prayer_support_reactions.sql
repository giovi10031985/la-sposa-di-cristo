-- Sostegno spirituale alle richieste condivise: si conserva solo l'identità privata
-- dell'account, mentre alla bacheca viene restituito esclusivamente il totale.
create table if not exists public.community_prayer_supports (
  request_id uuid not null references public.community_prayer_requests(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (request_id,user_id)
);
create index if not exists community_prayer_supports_user_idx
  on public.community_prayer_supports(user_id,created_at desc);
alter table public.community_prayer_supports enable row level security;
revoke all on table public.community_prayer_supports from public,anon,authenticated;

drop function if exists public.list_approved_prayer_requests();

create function public.list_approved_prayer_requests()
returns table(id uuid,content text,created_at timestamptz,prayer_count bigint,i_am_praying boolean)
language sql stable security definer set search_path = '' as $function$
  select r.id,r.content,r.created_at,
    (select count(*) from public.community_prayer_supports s where s.request_id=r.id),
    exists(select 1 from public.community_prayer_supports mine where mine.request_id=r.id and mine.user_id=(select auth.uid()))
  from public.community_prayer_requests r
  where r.approved=true
  order by r.created_at desc;
$function$;

create or replace function public.set_prayer_support(p_request_id uuid,p_support boolean)
returns bigint
language plpgsql security definer set search_path = '' as $function$
declare v_uid uuid:=(select auth.uid()); v_count bigint;
begin
  if v_uid is null or not coalesce(public.is_current_session_active(),false) then
    raise exception 'Accedi con una sessione valida per sostenere questa richiesta';
  end if;
  if not exists(select 1 from public.community_prayer_requests r where r.id=p_request_id and r.approved=true) then
    raise exception 'Richiesta non disponibile';
  end if;
  if p_support then
    insert into public.community_prayer_supports(request_id,user_id)
    values(p_request_id,v_uid)
    on conflict(request_id,user_id) do nothing;
  else
    delete from public.community_prayer_supports
    where request_id=p_request_id and user_id=v_uid;
  end if;
  select count(*) into v_count from public.community_prayer_supports where request_id=p_request_id;
  return v_count;
end;
$function$;

revoke all on function public.list_approved_prayer_requests() from public,anon,authenticated;
grant execute on function public.list_approved_prayer_requests() to anon,authenticated;
revoke all on function public.set_prayer_support(uuid,boolean) from public,anon;
grant execute on function public.set_prayer_support(uuid,boolean) to authenticated;