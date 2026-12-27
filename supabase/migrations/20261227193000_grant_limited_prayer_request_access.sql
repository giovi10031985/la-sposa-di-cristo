-- Permessi a colonne strettamente necessari per i contenuti comunitari.
-- Le policy RLS continuano a filtrare le righe; user_id non è leggibile dal client.

-- Richieste di preghiera: la bacheca vede solo richieste approvate;
-- gli utenti autenticati possono inserire le proprie richieste.
grant select (id, content, created_at, approved)
  on table public.community_prayer_requests
  to anon, authenticated;
grant insert (user_id, content)
  on table public.community_prayer_requests
  to authenticated;

-- Commenti: lettura dei soli campi pubblici e invio con proprietario verificato da RLS.
grant select (id, parent_reflection_id, content, created_at, approved)
  on table public.community_comments
  to anon, authenticated;
grant insert (parent_reflection_id, user_id, content)
  on table public.community_comments
  to authenticated;

-- Diario: lettura limitata ai campi necessari alla Community e alle testimonianze.
-- Non concediamo SELECT su user_id; il recupero dei contenuti personali avviene
-- tramite RPC che filtra internamente per auth.uid().
grant select (
  id, tipo, titolo, versetto, riferimento_biblico, meditazione,
  preghiera, contenuto, created_at, pubblicato, approvata, media_path, media_type
)
  on table public.diario_spirituale
  to anon, authenticated;
grant insert (
  user_id, tipo, titolo, versetto, riferimento_biblico, meditazione,
  preghiera, contenuto, pubblicato, media_path, media_type
)
  on table public.diario_spirituale
  to authenticated;
grant update (pubblicato)
  on table public.diario_spirituale
  to authenticated;
