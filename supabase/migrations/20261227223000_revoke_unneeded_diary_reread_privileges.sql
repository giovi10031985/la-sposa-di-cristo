-- These table-level privileges are not used by the browser client.
-- RLS does not constrain TRUNCATE, so authenticated users must not hold it.
revoke truncate, references, trigger
on table public.diario_riletture
from authenticated;
