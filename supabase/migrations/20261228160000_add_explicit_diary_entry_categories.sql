-- Give every private diary entry an explicit, searchable spiritual category.
ALTER TABLE public.diario_spirituale
  ADD COLUMN categoria text NOT NULL DEFAULT 'meditazione';

UPDATE public.diario_spirituale
SET categoria = CASE
  WHEN tipo = 'riflessione' AND COALESCE(preghiera, '') <> '' AND COALESCE(meditazione, '') = '' AND COALESCE(versetto, '') = '' THEN 'preghiera'
  WHEN tipo = 'riflessione' AND COALESCE(titolo, '') <> '' AND COALESCE(preghiera, '') = '' AND COALESCE(meditazione, '') = '' AND COALESCE(versetto, '') = '' THEN 'pensiero'
  ELSE 'meditazione'
END
WHERE tipo = 'riflessione';

ALTER TABLE public.diario_spirituale
  ADD CONSTRAINT diario_spirituale_categoria_check
  CHECK (categoria = ANY (ARRAY['pensiero'::text, 'meditazione'::text, 'preghiera'::text]));

DROP FUNCTION public.list_my_reflections();

CREATE FUNCTION public.list_my_reflections()
RETURNS TABLE(
  id uuid,
  tipo text,
  categoria text,
  titolo text,
  versetto text,
  riferimento_biblico text,
  meditazione text,
  preghiera text,
  created_at timestamptz,
  pubblicato boolean
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT d.id,d.tipo,d.categoria,d.titolo,d.versetto,d.riferimento_biblico,d.meditazione,d.preghiera,d.created_at,d.pubblicato
  FROM public.diario_spirituale d
  WHERE d.user_id=(SELECT auth.uid())
    AND (SELECT auth.uid()) IS NOT NULL
    AND d.tipo='riflessione'
  ORDER BY d.created_at DESC;
$function$;

REVOKE ALL ON FUNCTION public.list_my_reflections() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.list_my_reflections() TO authenticated;
