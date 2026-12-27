-- Public media is delivered through testimony-media, which checks approval
-- status and never returns the storage object key. Do not expose Storage object
-- names through the anonymous listing/download API.
drop policy if exists "testimonianze_media_read_approved_public" on storage.objects;

-- Authenticated users can read their own files or moderators can read files
-- for review. Approved public attachments are served by the protected Edge Function.
drop policy if exists "testimonianze_media_read_owner_or_moderator" on storage.objects;
create policy "testimonianze_media_read_owner_or_moderator"
on storage.objects
for select
to authenticated
using (
  bucket_id = 'testimonianze-media'
  and (
    owner_id = (select auth.uid())::text
    or public.is_testimony_moderator()
  )
);
