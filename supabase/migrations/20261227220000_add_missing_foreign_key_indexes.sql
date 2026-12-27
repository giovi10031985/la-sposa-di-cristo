-- Add covering indexes for foreign keys flagged by Supabase's performance advisor.
-- These indexes do not change row visibility or authorization rules.
create index if not exists community_reports_reviewed_by_idx
  on public.community_reports (reviewed_by);

create index if not exists diario_riletture_riflessione_id_idx
  on public.diario_riletture (riflessione_id);

create index if not exists diario_riletture_user_id_idx
  on public.diario_riletture (user_id);
