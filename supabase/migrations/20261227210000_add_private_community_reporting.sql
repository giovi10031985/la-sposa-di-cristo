create table if not exists public.community_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references auth.users(id) on delete cascade,
  target_type text not null check (target_type in ('riflessione','commento','testimonianza','richiesta_preghiera')),
  target_id uuid not null,
  reason text not null check (reason in ('dati_personali','contenuto_inappropriato','molestie_odio','spam','altro')),
  details text not null default '' check (char_length(details) <= 1000),
  status text not null default 'pending' check (status in ('pending','reviewed','dismissed')),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id) on delete set null
);
create index if not exists community_reports_pending_idx on public.community_reports(status, created_at desc);
create unique index if not exists community_reports_one_per_user_target on public.community_reports(reporter_id, target_type, target_id);
alter table public.community_reports enable row level security;
revoke all on table public.community_reports from anon, authenticated;
grant usage on schema public to authenticated;

create or replace function public.submit_community_report(p_target_type text,p_target_id uuid,p_reason text,p_details text default '')
returns boolean language plpgsql security definer set search_path = '' as $$
declare v_uid uuid := (select auth.uid()); v_exists boolean := false;
begin
 if v_uid is null then raise exception 'Accesso richiesto'; end if;
 if p_target_type not in ('riflessione','commento','testimonianza','richiesta_preghiera') then raise exception 'Tipo di contenuto non valido'; end if;
 if p_reason not in ('dati_personali','contenuto_inappropriato','molestie_odio','spam','altro') then raise exception 'Motivo non valido'; end if;
 if char_length(coalesce(p_details,'')) > 1000 then raise exception 'Dettagli troppo lunghi'; end if;
 if p_target_type='riflessione' then
  select exists(select 1 from public.diario_spirituale where id=p_target_id and tipo='riflessione' and pubblicato=true) into v_exists;
 elsif p_target_type='commento' then
  select exists(select 1 from public.community_comments where id=p_target_id and approved=true) into v_exists;
 elsif p_target_type='testimonianza' then
  select exists(select 1 from public.diario_spirituale where id=p_target_id and tipo='testimonianza' and approvata=true) into v_exists;
 elsif p_target_type='richiesta_preghiera' then
  select exists(select 1 from public.community_prayer_requests where id=p_target_id and approved=true) into v_exists;
 end if;
 if not v_exists then raise exception 'Contenuto non disponibile per la segnalazione'; end if;
 insert into public.community_reports(reporter_id,target_type,target_id,reason,details) values(v_uid,p_target_type,p_target_id,p_reason,coalesce(trim(p_details),''));
 return true;
exception when unique_violation then raise exception 'Hai già segnalato questo contenuto';
end; $$;

create or replace function public.list_pending_community_reports()
returns table(id uuid,target_type text,target_id uuid,reason text,details text,created_at timestamptz)
language plpgsql security definer set search_path = '' as $$
begin
 if (select auth.uid()) is null or not exists(select 1 from private.testimony_moderators m where m.user_id=(select auth.uid())) then raise exception 'Accesso riservato ai moderatori'; end if;
 return query select r.id,r.target_type,r.target_id,r.reason,r.details,r.created_at from public.community_reports r where r.status='pending' order by r.created_at asc limit 200;
end; $$;

create or replace function public.resolve_community_report(p_report_id uuid,p_status text)
returns boolean language plpgsql security definer set search_path = '' as $$
declare affected integer;
begin
 if (select auth.uid()) is null or not exists(select 1 from private.testimony_moderators m where m.user_id=(select auth.uid())) then raise exception 'Accesso riservato ai moderatori'; end if;
 if p_status not in ('reviewed','dismissed') then raise exception 'Esito non valido'; end if;
 update public.community_reports set status=p_status,reviewed_at=now(),reviewed_by=(select auth.uid()) where id=p_report_id and status='pending';
 get diagnostics affected=row_count; return affected=1;
end; $$;

revoke all on function public.submit_community_report(text,uuid,text,text) from public,anon;
revoke all on function public.list_pending_community_reports() from public,anon;
revoke all on function public.resolve_community_report(uuid,text) from public,anon;
grant execute on function public.submit_community_report(text,uuid,text,text) to authenticated;
grant execute on function public.list_pending_community_reports() to authenticated;
grant execute on function public.resolve_community_report(uuid,text) to authenticated;