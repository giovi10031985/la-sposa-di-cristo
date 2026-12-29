import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const allowedOrigins = new Set(["https://giovi10031985.github.io"]);
const bucketName = "testimonianze-media";
const allowedMediaTypes = new Set(["image/jpeg", "image/png", "image/webp", "video/mp4", "video/webm"]);

function headers(origin: string | null, contentType = "application/json") {
  const result: Record<string, string> = {
    "Vary": "Origin",
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Content-Type": contentType,
    "Cache-Control": "private, no-store, max-age=0",
    "X-Content-Type-Options": "nosniff",
  };
  if (origin && allowedOrigins.has(origin)) result["Access-Control-Allow-Origin"] = origin;
  return result;
}

function json(status: number, body: Record<string, unknown>, responseHeaders: Record<string, string>) {
  return new Response(JSON.stringify(body), { status, headers: responseHeaders });
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  const responseHeaders = headers(origin);

  if (req.method === "OPTIONS") {
    if (origin && !allowedOrigins.has(origin)) return json(403, { error: "Origine non autorizzata." }, responseHeaders);
    return new Response("ok", { headers: responseHeaders });
  }
  if (req.method !== "POST") return json(405, { error: "Metodo non consentito." }, responseHeaders);
  if (origin && !allowedOrigins.has(origin)) return json(403, { error: "Origine non autorizzata." }, responseHeaders);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const publishableKeysRaw = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
  const secretKeysRaw = Deno.env.get("SUPABASE_SECRET_KEYS");
  let anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  let serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  try {
    if (!anonKey && publishableKeysRaw) anonKey = JSON.parse(publishableKeysRaw).default;
    if (!serviceRoleKey && secretKeysRaw) serviceRoleKey = JSON.parse(secretKeysRaw).default;
  } catch {
    return json(503, { error: "Configurazione server non valida." }, responseHeaders);
  }
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return json(503, { error: "Servizio media temporaneamente non configurato." }, responseHeaders);
  }

  let body: unknown;
  try { body = await req.json(); } catch { return json(400, { error: "Richiesta non valida." }, responseHeaders); }
  if (!body || typeof body !== "object" || Array.isArray(body)) return json(400, { error: "Richiesta non valida." }, responseHeaders);
  const testimonyId = (body as { testimonyId?: unknown }).testimonyId;
  if (typeof testimonyId !== "string" ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(testimonyId)) {
    return json(400, { error: "Testimonianza non riconosciuta." }, responseHeaders);
  }

  let userId: string | null = null;
  let isModerator = false;
  let userClient: ReturnType<typeof createClient> | null = null;
  const authorization = req.headers.get("Authorization");
  if (authorization?.startsWith("Bearer ")) {
    userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const { data, error } = await userClient.auth.getUser();
    if (!error && data.user) userId = data.user.id;
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: testimony, error: testimonyError } = await admin
    .from("diario_spirituale")
    .select("user_id, media_path, media_type, approvata, pubblicato")
    .eq("id", testimonyId)
    .eq("tipo", "testimonianza")
    .maybeSingle();

  if (testimonyError || !testimony || !testimony.media_path || !testimony.media_type ||
      !allowedMediaTypes.has(testimony.media_type)) {
    return json(404, { error: "Allegato non disponibile." }, responseHeaders);
  }

  if (testimony.approvata !== true || testimony.pubblicato !== true) {
    if (!userId) return json(401, { error: "Accedi per visualizzare questo allegato." }, responseHeaders);
    const { data: sessionActive, error: sessionError } = await userClient.rpc("is_current_session_active");
    if (sessionError || sessionActive !== true) {
      return json(401, { error: "Sessione terminata. Accedi nuovamente per visualizzare questo allegato." }, responseHeaders);
    }
    let authorized = testimony.user_id === userId;
    if (!authorized && userClient) {
      const { data: moderator, error: moderatorError } = await userClient.rpc("is_testimony_moderator");
      authorized = !moderatorError && moderator === true;
    }
    if (!authorized) return json(403, { error: "Non hai accesso a questo allegato." }, responseHeaders);
  }

  const { data: file, error: fileError } = await admin.storage.from(bucketName).download(testimony.media_path);
  if (fileError || !file) return json(404, { error: "Allegato non disponibile." }, responseHeaders);

  // application/octet-stream makes supabase-js return a Blob consistently;
  // the UI restores the validated MIME type from the database row.
  const binaryHeaders = headers(origin, "application/octet-stream");
  binaryHeaders["X-Media-Content-Type"] = testimony.media_type;
  binaryHeaders["Content-Disposition"] = "inline; filename=\"testimonianza-media\"";
  return new Response(file, { status: 200, headers: binaryHeaders });
});
