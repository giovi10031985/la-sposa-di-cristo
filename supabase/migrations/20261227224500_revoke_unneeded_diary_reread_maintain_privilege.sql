-- The browser only needs SELECT, INSERT and DELETE on private rereads.
-- MAINTAIN is a database maintenance privilege and is not required by the app.
revoke maintain on table public.diario_riletture from authenticated;
