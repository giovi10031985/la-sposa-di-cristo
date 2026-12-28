-- Estende le segnalazioni riservate ai contenuti di «Ti ascolto».
alter table public.community_reports
  drop constraint if exists community_reports_target_type_check;
alter table public.community_reports
  add constraint community_reports_target_type_check
  check (target_type in (
    'riflessione','commento','testimonianza','richiesta_preghiera',
    'ti_ascolto_post','ti_ascolto_reply'
  ));

create or replace function public.submit_community_report(
  p_target_type text,
  p_target_id uuid,
  p_reason text,
  p_details text default ''
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_exists boolean := false;
begin
  if v_uid is null then raise exception 'Accesso richiesto'; end if;
  if p_target_type not in (
    'riflessione','commento','testimonianza','richiesta_preghiera',
    'ti_ascolto_post','ti_ascolto_reply'
  ) then raise exception 'Tipo di contenuto non valido'; end if;
  if p_reason not in ('dati_personali','contenuto_inappropriato','molestie_odio','spam','altro') then
    raise exception 'Motivo non valido';
  end if;
  if char_length(coalesce(p_details,'')) > 1000 then raise exception 'Dettagli troppo lunghi'; end if;

  if p_target_type='riflessione' then
    select exists(select 1 from public.diario_spirituale where id=p_target_id and tipo='riflessione' and pubblicato=true) into v_exists;
  elsif p_target_type='commento' then
    select exists(select 1 from public.community_comments where id=p_target_id and approved=true) into v_exists;
  elsif p_target_type='testimonianza' then
    select exists(select 1 from public.diario_spirituale where id=p_target_id and tipo='testimonianza' and approvata=true) into v_exists;
  elsif p_target_type='richiesta_preghiera' then
    select exists(select 1 from public.community_prayer_requests where id=p_target_id and approved=true) into v_exists;
  elsif p_target_type='ti_ascolto_post' then
    select exists(select 1 from public.ti_ascolto_posts where id=p_target_id and status='approved') into v_exists;
  elsif p_target_type='ti_ascolto_reply' then
    select exists(
      select 1 from public.ti_ascolto_replies r
      join public.ti_ascolto_posts p on p.id=r.post_id
      where r.id=p_target_id and r.status='approved' and p.status='approved'
    ) into v_exists;
  end if;

  if not v_exists then raise exception 'Contenuto non disponibile per la segnalazione'; end if;
  insert into public.community_reports(reporter_id,target_type,target_id,reason,details)
  values(v_uid,p_target_type,p_target_id,p_reason,coalesce(trim(p_details),''));
  return true;
exception when unique_violation then
  raise exception 'Hai già segnalato questo contenuto';
end;
$$;

create or replace function public.list_pending_community_reports()
returns table(
  id uuid,target_type text,target_id uuid,reason text,details text,target_content text,created_at timestamptz
)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null or not exists (
    select 1 from private.testimony_moderators m where m.user_id=(select auth.uid())
  ) then raise exception 'Accesso riservato ai moderatori'; end if;

  return query
  select r.id,r.target_type,r.target_id,r.reason,r.details,
    case
      when r.target_type='commento' then (select c.content from public.community_comments c where c.id=r.target_id)
      when r.target_type='richiesta_preghiera' then (select p.content from public.community_prayer_requests p where p.id=r.target_id)
      when r.target_type='testimonianza' then (select concat_ws(E'\n\n',d.titolo,d.contenuto) from public.diario_spirituale d where d.id=r.target_id and d.tipo='testimonianza')
      when r.target_type='riflessione' then (select concat_ws(E'\n\n',d.titolo,d.versetto,d.riferimento_biblico,d.meditazione,d.preghiera) from public.diario_spirituale d where d.id=r.target_id and d.tipo='riflessione')
      when r.target_type='ti_ascolto_post' then (select p.content from public.ti_ascolto_posts p where p.id=r.target_id)
      when r.target_type='ti_ascolto_reply' then (select p.content from public.ti_ascolto_replies p where p.id=r.target_id)
    end,
    r.created_at
  from public.community_reports r
  where r.status='pending'
  order by r.created_at asc
  limit 200;
end;
$$;

revoke all on function public.submit_community_report(text,uuid,text,text) from public,anon;
revoke all on function public.list_pending_community_reports() from public,anon;
grant execute on function public.submit_community_report(text,uuid,text,text) to authenticated;
grant execute on function public.list_pending_community_reports() to authenticated;