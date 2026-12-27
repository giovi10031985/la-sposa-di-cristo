-- Add optional leader-provided study notes and their cited sources.
-- The room's existing host-only UPDATE policy protects changes to these fields.
alter table public.studio_biblico_rooms
  add column if not exists study_notes text not null default ''
    check (char_length(study_notes) <= 3000),
  add column if not exists study_sources text not null default ''
    check (char_length(study_sources) <= 2000);
