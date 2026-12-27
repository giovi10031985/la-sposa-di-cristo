-- Mantiene gli allegati delle testimonianze in un bucket privato.
-- Le policy RLS su storage.objects regolano upload, lettura e cancellazione.
-- La dimensione massima server-side è 25 MB; il client applica inoltre
-- il limite più restrittivo di 8 MB alle immagini.
do $$
begin
  if not exists (
    select 1 from storage.buckets where id = 'testimonianze-media'
  ) then
    raise exception 'Il bucket testimonianze-media deve essere creato prima di applicare questa configurazione';
  end if;
end $$;

update storage.buckets
set public = false,
    file_size_limit = 26214400,
    allowed_mime_types = array[
      'image/jpeg',
      'image/png',
      'image/webp',
      'video/mp4',
      'video/webm'
    ]
where id = 'testimonianze-media';
