-- Tutte le operazioni sulle richieste di sostegno richiedono una sessione ancora attiva.
create or replace function public.submit_community_help_request(p_category text,p_content text)
returns uuid language plpgsql security definer set search_path = '' as $function$
declare v_uid uuid := (select auth.uid()); v_id uuid;
begin
 if v_uid is null or not coalesce(public.is_current_session_active(),false) then raise exception 'Sessione non valida'; end if;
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
 where h.user_id=(select auth.uid())
   and (select auth.uid()) is not null
   and coalesce(public.is_current_session_active(),false)
 order by h.created_at desc limit 100;
$function$;

create or replace function public.delete_my_community_help_request(p_request_id uuid)
returns boolean language plpgsql security definer set search_path = '' as $function$
declare affected integer;
begin
 if (select auth.uid()) is null or not coalesce(public.is_current_session_active(),false) then return false; end if;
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
 if (select auth.uid()) is null or not coalesce(public.is_current_session_active(),false)
   or not exists(select 1 from private.testimony_moderators m where m.user_id=(select auth.uid())) then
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
 if (select auth.uid()) is null or not coalesce(public.is_current_session_active(),false)
   or not exists(select 1 from private.testimony_moderators m where m.user_id=(select auth.uid())) then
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
