-- Keep testimony attachments private and require a live authenticated session
-- for upload, download, and deletion. The bucket remains non-public.
drop policy if exists testimonianze_media_upload_own_folder on storage.objects;
create policy testimonianze_media_upload_own_folder
on storage.objects for insert to authenticated
with check (
  bucket_id = 'testimonianze-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and coalesce(public.is_current_session_active(),false)
);

drop policy if exists testimonianze_media_read_owner_or_moderator on storage.objects;
create policy testimonianze_media_read_owner_or_moderator
on storage.objects for select to authenticated
using (
  bucket_id = 'testimonianze-media'
  and coalesce(public.is_current_session_active(),false)
  and (
    owner_id = (select auth.uid())::text
    or public.is_testimony_moderator()
  )
);

drop policy if exists testimonianze_media_delete_owner_or_moderator on storage.objects;
create policy testimonianze_media_delete_owner_or_moderator
on storage.objects for delete to authenticated
using (
  bucket_id = 'testimonianze-media'
  and coalesce(public.is_current_session_active(),false)
  and (
    owner_id = (select auth.uid())::text
    or public.is_testimony_moderator()
  )
);
