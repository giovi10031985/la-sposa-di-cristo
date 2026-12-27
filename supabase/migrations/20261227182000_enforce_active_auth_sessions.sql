-- Verifica che il JWT appartenga ancora a una sessione presente in auth.sessions.
-- Supabase mantiene valido un access token revocato fino alla sua scadenza:
-- questa funzione aggiunge un controllo immediato per le operazioni più sensibili.
create or replace function public.is_current_session_active()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select
    (select auth.uid()) is not null
    and nullif((select auth.jwt() ->> 'session_id'), '') is not null
    and exists (
      select 1
      from auth.sessions s
      where s.id::text = (select auth.jwt() ->> 'session_id')
        and s.user_id = (select auth.uid())
    );
$function$;

revoke all on function public.is_current_session_active() from public, anon, authenticated;
grant execute on function public.is_current_session_active() to authenticated;
