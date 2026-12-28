-- Require a valid, non-revoked session for testimony/community moderation
-- and for users retrieving their own pending testimony/comment records.

create or replace function public.is_testimony_moderator()
returns boolean language sql stable security definer set search_path to ''
as $$
  select coalesce(public.is_current_session_active(),false)
    and exists(select 1 from private.testimony_moderators m where m.user_id=(select auth.uid()));
$$;

create or replace function public.approve_community_comment(p_comment_id uuid)
returns boolean language plpgsql security definer set search_path to ''
as $$
declare affected integer;
begin
  if not coalesce(public.is_current_session_active(),false)
    or not exists(select 1 from private.testimony_moderators m where m.user_id=(select auth.uid())) then
    raise exception 'Accesso riservato ai moderatori';
  end if;
  update public.community_comments set approved=true
  where id=p_comment_id and approved=false
    and exists(select 1 from public.diario_spirituale d
      where d.id=public.community_comments.parent_reflection_id
        and d.tipo='riflessione' and d.pubblicato=true);
  get diagnostics affected=row_count;
  return affected=1;
end;
$$;

create or replace function public.approve_testimony(p_testimony_id uuid)
returns boolean language plpgsql security definer set search_path to ''
as $$
declare affected integer;
begin
  if not coalesce(public.is_current_session_active(),false)
    or not exists(select 1 from private.testimony_moderators m where m.user_id=(select auth.uid())) then
    raise exception 'Accesso non autorizzato';
  end if;
  update public.diario_spirituale
  set approvata=true,updated_at=now()
  where id=p_testimony_id and tipo='testimonianza' and approvata=false and pubblicato=false;
  get diagnostics affected=row_count;
  return affected=1;
end;
$$;

create or replace function public.list_pending_community_comments()
returns table(id uuid,parent_reflection_id uuid,content text,created_at timestamptz)
language plpgsql security definer set search_path to ''
as $$
begin
  if not coalesce(public.is_current_session_active(),false)
    or not exists(select 1 from private.testimony_moderators m where m.user_id=(select auth.uid())) then
    raise exception 'Accesso riservato ai moderatori';
  end if;
  return query select c.id,c.parent_reflection_id,c.content,c.created_at
    from public.community_comments c where c.approved=false order by c.created_at asc;
end;
$$;

create or replace function public.list_pending_testimonies()
returns table(id uuid,titolo text,contenuto text,created_at timestamptz,media_path text,media_type text)
language plpgsql security definer set search_path to ''
as $$
begin
  if not coalesce(public.is_current_session_active(),false)
    or not exists(select 1 from private.testimony_moderators m where m.user_id=(select auth.uid())) then
    raise exception 'Accesso non autorizzato';
  end if;
  return query select d.id,d.titolo,d.contenuto,d.created_at,d.media_path,d.media_type
    from public.diario_spirituale d
    where d.tipo='testimonianza' and d.approvata=false order by d.created_at asc;
end;
$$;

create or replace function public.reject_pending_community_item(p_kind text,p_item_id uuid)
returns boolean language plpgsql security definer set search_path to ''
as $$
declare affected integer;
begin
  if not coalesce(public.is_current_session_active(),false)
    or not exists(select 1 from private.testimony_moderators m where m.user_id=(select auth.uid())) then
    raise exception 'Accesso riservato ai moderatori';
  end if;
  if p_kind='commento' then
    delete from public.community_comments where id=p_item_id and approved=false;
  elsif p_kind='richiesta_preghiera' then
    delete from public.community_prayer_requests where id=p_item_id and approved=false;
  elsif p_kind='testimonianza' then
    delete from public.diario_spirituale
      where id=p_item_id and tipo='testimonianza' and approvata=false and pubblicato=false;
  else
    raise exception 'Tipo di contenuto non valido';
  end if;
  get diagnostics affected=row_count;
  return affected=1;
end;
$$;

create or replace function public.list_my_pending_testimony_ids()
returns table(id uuid) language sql stable security definer set search_path to ''
as $$
  select d.id from public.diario_spirituale d
  where coalesce(public.is_current_session_active(),false)
    and d.user_id=(select auth.uid()) and d.tipo='testimonianza' and d.approvata=false;
$$;

create or replace function public.list_my_pending_testimony_media()
returns table(id uuid,media_path text) language sql stable security definer set search_path to ''
as $$
  select d.id,d.media_path from public.diario_spirituale d
  where coalesce(public.is_current_session_active(),false)
    and d.user_id=(select auth.uid()) and d.tipo='testimonianza'
    and d.approvata=false and d.media_path is not null;
$$;

create or replace function public.list_my_community_comments()
returns table(id uuid,parent_reflection_id uuid,content text,created_at timestamptz,approved boolean)
language sql stable security definer set search_path to ''
as $$
  select c.id,c.parent_reflection_id,c.content,c.created_at,c.approved
  from public.community_comments c
  where c.user_id=(select auth.uid()) and (select auth.uid()) is not null
    and coalesce(public.is_current_session_active(),false)
  order by c.created_at desc;
$$;
