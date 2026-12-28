-- Supporta le verifiche sulle chiavi esterne della revisione delle richieste di sostegno.
create index if not exists community_help_requests_reviewed_by_idx
on public.community_help_requests(reviewed_by);
