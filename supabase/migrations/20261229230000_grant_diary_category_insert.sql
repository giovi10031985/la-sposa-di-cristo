-- Allow authenticated users to set the non-sensitive diary category on their own reflections.
grant insert (categoria) on table public.diario_spirituale to authenticated;
