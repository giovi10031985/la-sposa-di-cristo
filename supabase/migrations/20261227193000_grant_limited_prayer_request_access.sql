-- Consente alla bacheca pubblica di leggere solo i campi necessari
-- e agli utenti autenticati di inviare una richiesta senza esporre user_id.
-- Le policy RLS esistenti continuano a limitare le righe visibili:
-- anon: solo richieste approvate; authenticated: richieste approvate o proprie.
grant select (id, content, created_at)
  on table public.community_prayer_requests
  to anon, authenticated;

grant insert (user_id, content)
  on table public.community_prayer_requests
  to authenticated;
