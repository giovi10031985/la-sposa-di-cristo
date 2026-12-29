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
as $function$
declare
  v_uid uuid := (select auth.uid());
  v_exists boolean := false;
begin
  if v_uid is null or not coalesce(public.is_current_session_active(), false) then
    raise exception 'Sessione non valida';
  end if;
  if p_target_type not in ('riflessione','commento','testimonianza','richiesta_preghiera','ti_ascolto_post','ti_ascolto_reply') then
    raise exception 'Tipo di contenuto non valido';
  end if;
  if p_reason not in ('dati_personali','contenuto_inappropriato','molestie_odio','spam','altro') then
    raise exception 'Motivo non valido';
  end if;
  if char_length(coalesce(p_details,'')) > 1000 then
    raise exception 'Dettagli troppo lunghi';
  end if;

  if p_target_type = 'riflessione' then
    select exists(select 1 from public.diario_spirituale
      where id=p_target_id and tipo='riflessione' and pubblicato=true) into v_exists;
  elsif p_target_type = 'commento' then
    select exists(select 1 from public.community_comments
      where id=p_target_id and approved=true) into v_exists;
  elsif p_target_type = 'testimonianza' then
    select exists(select 1 from public.diario_spirituale
      where id=p_target_id and tipo='testimonianza' and approvata=true and pubblicato=true) into v_exists;
  elsif p_target_type = 'richiesta_preghiera' then
    select exists(select 1 from public.community_prayer_requests
      where id=p_target_id and approved=true) into v_exists;
  elsif p_target_type = 'ti_ascolto_post' then
    select exists(select 1 from public.ti_ascolto_posts
      where id=p_target_id and status='approved') into v_exists;
  elsif p_target_type = 'ti_ascolto_reply' then
    select exists(select 1 from public.ti_ascolto_replies r
      join public.ti_ascolto_posts p on p.id=r.post_id
      where r.id=p_target_id and r.status='approved' and p.status='approved') into v_exists;
  end if;

  if not v_exists then
    raise exception 'Contenuto non disponibile per la segnalazione';
  end if;

  insert into public.community_reports(reporter_id,target_type,target_id,reason,details)
  values(v_uid,p_target_type,p_target_id,p_reason,coalesce(trim(p_details),''));
  return true;
exception when unique_violation then
  raise exception 'Hai già segnalato questo contenuto';
end;
$function$;