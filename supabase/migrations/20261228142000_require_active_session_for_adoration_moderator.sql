create or replace function public.is_adoration_moderator()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select auth.uid() is not null
    and coalesce(public.is_current_session_active(), false)
    and exists (
      select 1
      from private.adoration_moderators m
      where m.user_id = (select auth.uid())
    );
$function$;
