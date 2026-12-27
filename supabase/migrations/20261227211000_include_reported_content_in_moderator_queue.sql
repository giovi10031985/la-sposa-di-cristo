drop function if exists public.list_pending_community_reports();
create function public.list_pending_community_reports()
returns table(id uuid,target_type text,target_id uuid,reason text,details text,target_content text,created_at timestamptz)
language plpgsql security definer set search_path = '' as $$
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
  end,
  r.created_at
 from public.community_reports r where r.status='pending' order by r.created_at asc limit 200;
end; $$;
revoke all on function public.list_pending_community_reports() from public,anon;
grant execute on function public.list_pending_community_reports() to authenticated;