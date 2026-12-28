-- Richiede una sessione ancora attiva per le operazioni private e di moderazione.
create or replace function public.delete_my_prayer_request(p_request_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not coalesce(public.is_current_session_active(), false) then
    return false;
  end if;
  delete from public.community_prayer_requests r
  where r.id = p_request_id and r.user_id = (select auth.uid());
  return found;
end;
$function$;

create or replace function public.list_my_prayer_requests()
returns table(id uuid, content text, created_at timestamptz, approved boolean)
language sql
stable
security definer
set search_path = ''
as $function$
  select r.id, r.content, r.created_at, r.approved
  from public.community_prayer_requests r
  where r.user_id = (select auth.uid())
    and coalesce(public.is_current_session_active(), false)
  order by r.created_at desc;
$function$;

create or replace function public.approve_prayer_request(p_request_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare affected integer;
begin
  if not coalesce(public.is_current_session_active(), false)
    or not exists(select 1 from private.testimony_moderators m where m.user_id = (select auth.uid())) then
    raise exception 'Accesso riservato ai moderatori';
  end if;
  update public.community_prayer_requests
  set approved = true
  where id = p_request_id and approved = false;
  get diagnostics affected = row_count;
  return affected = 1;
end;
$function$;

create or replace function public.list_pending_prayer_requests()
returns table(id uuid, content text, created_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not coalesce(public.is_current_session_active(), false)
    or not exists(select 1 from private.testimony_moderators m where m.user_id = (select auth.uid())) then
    raise exception 'Accesso riservato ai moderatori';
  end if;
  return query
  select p.id, p.content, p.created_at
  from public.community_prayer_requests p
  where p.approved = false
  order by p.created_at asc;
end;
$function$;

create or replace function public.list_pending_ti_ascolto_posts()
returns table(id uuid, content text, display_name text, is_anonymous boolean, created_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not coalesce(public.is_current_session_active(), false)
    or not exists(select 1 from private.testimony_moderators m where m.user_id = (select auth.uid())) then
    raise exception 'Accesso riservato ai moderatori';
  end if;
  return query
  select p.id, p.content, p.display_name, p.is_anonymous, p.created_at
  from public.ti_ascolto_posts p
  where p.status = 'pending'
  order by p.created_at asc;
end;
$function$;

create or replace function public.list_pending_ti_ascolto_replies()
returns table(id uuid, post_id uuid, content text, display_name text, is_anonymous boolean, created_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not coalesce(public.is_current_session_active(), false)
    or not exists(select 1 from private.testimony_moderators m where m.user_id = (select auth.uid())) then
    raise exception 'Accesso riservato ai moderatori';
  end if;
  return query
  select r.id, r.post_id, r.content, r.display_name, r.is_anonymous, r.created_at
  from public.ti_ascolto_replies r
  where r.status = 'pending'
  order by r.created_at asc;
end;
$function$;

create or replace function public.moderate_ti_ascolto_item(p_kind text, p_item_id uuid, p_approve boolean)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare affected integer;
begin
  if not coalesce(public.is_current_session_active(), false)
    or not exists(select 1 from private.testimony_moderators m where m.user_id = (select auth.uid())) then
    raise exception 'Accesso riservato ai moderatori';
  end if;
  if p_kind = 'post' then
    update public.ti_ascolto_posts
      set status = case when p_approve then 'approved' else 'hidden' end,
          reviewed_at = now(), reviewed_by = (select auth.uid())
      where id = p_item_id and status = 'pending';
    get diagnostics affected = row_count;
    if affected = 1 and not p_approve then
      update public.ti_ascolto_replies
        set status = 'hidden', reviewed_at = now(), reviewed_by = (select auth.uid())
        where post_id = p_item_id and status <> 'hidden';
    end if;
  elsif p_kind = 'reply' then
    update public.ti_ascolto_replies r
      set status = case when p_approve then 'approved' else 'hidden' end,
          reviewed_at = now(), reviewed_by = (select auth.uid())
      where r.id = p_item_id and r.status = 'pending'
        and exists(select 1 from public.ti_ascolto_posts p where p.id = r.post_id and p.status = 'approved');
    get diagnostics affected = row_count;
  else
    raise exception 'Tipo di contenuto non valido';
  end if;
  return affected = 1;
end;
$function$;

create or replace function public.list_pending_community_reports()
returns table(id uuid, target_type text, target_id uuid, reason text, details text, target_content text, created_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if not coalesce(public.is_current_session_active(), false)
    or not exists(select 1 from private.testimony_moderators m where m.user_id = (select auth.uid())) then
    raise exception 'Accesso riservato ai moderatori';
  end if;
  return query
  select r.id, r.target_type, r.target_id, r.reason, r.details,
    case
      when r.target_type = 'commento' then (select c.content from public.community_comments c where c.id = r.target_id)
      when r.target_type = 'richiesta_preghiera' then (select p.content from public.community_prayer_requests p where p.id = r.target_id)
      when r.target_type = 'testimonianza' then (select concat_ws(E'\\n\\n', d.titolo, d.contenuto) from public.diario_spirituale d where d.id = r.target_id and d.tipo = 'testimonianza')
      when r.target_type = 'riflessione' then (select concat_ws(E'\\n\\n', d.titolo, d.versetto, d.riferimento_biblico, d.meditazione, d.preghiera) from public.diario_spirituale d where d.id = r.target_id and d.tipo = 'riflessione')
      when r.target_type = 'ti_ascolto_post' then (select p.content from public.ti_ascolto_posts p where p.id = r.target_id)
      when r.target_type = 'ti_ascolto_reply' then (select p.content from public.ti_ascolto_replies p where p.id = r.target_id)
    end,
    r.created_at
  from public.community_reports r
  where r.status = 'pending'
  order by r.created_at asc
  limit 200;
end;
$function$;

create or replace function public.resolve_community_report(p_report_id uuid, p_status text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare affected integer;
begin
  if not coalesce(public.is_current_session_active(), false)
    or not exists(select 1 from private.testimony_moderators m where m.user_id = (select auth.uid())) then
    raise exception 'Accesso riservato ai moderatori';
  end if;
  if p_status not in ('reviewed', 'dismissed') then raise exception 'Esito non valido'; end if;
  update public.community_reports
  set status = p_status, reviewed_at = now(), reviewed_by = (select auth.uid())
  where id = p_report_id and status = 'pending';
  get diagnostics affected = row_count;
  return affected = 1;
end;
$function$;

create or replace function public.submit_community_report(p_target_type text, p_target_id uuid, p_reason text, p_details text default '')
returns boolean
language plpgsql
security definer
set search_path = ''
as $function$
declare v_uid uuid := (select auth.uid()); v_exists boolean := false;
begin
  if v_uid is null or not coalesce(public.is_current_session_active(), false) then
    raise exception 'Sessione non valida';
  end if;
  if p_target_type not in ('riflessione','commento','testimonianza','richiesta_preghiera','ti_ascolto_post','ti_ascolto_reply') then raise exception 'Tipo di contenuto non valido'; end if;
  if p_reason not in ('dati_personali','contenuto_inappropriato','molestie_odio','spam','altro') then raise exception 'Motivo non valido'; end if;
  if char_length(coalesce(p_details,'')) > 1000 then raise exception 'Dettagli troppo lunghi'; end if;
  if p_target_type = 'riflessione' then
    select exists(select 1 from public.diario_spirituale where id = p_target_id and tipo = 'riflessione' and pubblicato = true) into v_exists;
  elsif p_target_type = 'commento' then
    select exists(select 1 from public.community_comments where id = p_target_id and approved = true) into v_exists;
  elsif p_target_type = 'testimonianza' then
    select exists(select 1 from public.diario_spirituale where id = p_target_id and tipo = 'testimonianza' and approvata = true) into v_exists;
  elsif p_target_type = 'richiesta_preghiera' then
    select exists(select 1 from public.community_prayer_requests where id = p_target_id and approved = true) into v_exists;
  elsif p_target_type = 'ti_ascolto_post' then
    select exists(select 1 from public.ti_ascolto_posts where id = p_target_id and status = 'approved') into v_exists;
  elsif p_target_type = 'ti_ascolto_reply' then
    select exists(
      select 1 from public.ti_ascolto_replies r join public.ti_ascolto_posts p on p.id = r.post_id
      where r.id = p_target_id and r.status = 'approved' and p.status = 'approved'
    ) into v_exists;
  end if;
  if not v_exists then raise exception 'Contenuto non disponibile per la segnalazione'; end if;
  insert into public.community_reports(reporter_id, target_type, target_id, reason, details)
  values(v_uid, p_target_type, p_target_id, p_reason, coalesce(trim(p_details), ''));
  return true;
exception when unique_violation then
  raise exception 'Hai già segnalato questo contenuto';
end;
$function$;

revoke all on function public.delete_my_prayer_request(uuid) from public, anon;
grant execute on function public.delete_my_prayer_request(uuid) to authenticated;
revoke all on function public.list_my_prayer_requests() from public, anon;
grant execute on function public.list_my_prayer_requests() to authenticated;
revoke all on function public.approve_prayer_request(uuid) from public, anon;
grant execute on function public.approve_prayer_request(uuid) to authenticated;
revoke all on function public.list_pending_prayer_requests() from public, anon;
grant execute on function public.list_pending_prayer_requests() to authenticated;
revoke all on function public.list_pending_ti_ascolto_posts() from public, anon;
grant execute on function public.list_pending_ti_ascolto_posts() to authenticated;
revoke all on function public.list_pending_ti_ascolto_replies() from public, anon;
grant execute on function public.list_pending_ti_ascolto_replies() to authenticated;
revoke all on function public.moderate_ti_ascolto_item(text, uuid, boolean) from public, anon;
grant execute on function public.moderate_ti_ascolto_item(text, uuid, boolean) to authenticated;
revoke all on function public.list_pending_community_reports() from public, anon;
grant execute on function public.list_pending_community_reports() to authenticated;
revoke all on function public.resolve_community_report(uuid, text) from public, anon;
grant execute on function public.resolve_community_report(uuid, text) to authenticated;
revoke all on function public.submit_community_report(text, uuid, text, text) from public, anon;
grant execute on function public.submit_community_report(text, uuid, text, text) to authenticated;