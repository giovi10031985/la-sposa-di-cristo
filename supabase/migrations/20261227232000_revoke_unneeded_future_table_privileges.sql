-- Prevent future postgres-owned public tables from granting non-DML privileges
-- to browser roles. Keep service_role unchanged for server-side operations.
alter default privileges for role postgres in schema public
revoke truncate, references, trigger, maintain on tables
from anon, authenticated;
