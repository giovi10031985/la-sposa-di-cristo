import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { RoomServiceClient } from "npm:livekit-server-sdk@2.21.0";

const allowedOrigins = new Set(["https://giovi10031985.github.io"]);

function headersFor(origin: string | null) {
  const headers: Record<string, string> = {
    "Vary": "Origin",
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Content-Type": "application/json",
    "Cache-Control": "no-store",
  };
  if (origin && allowedOrigins.has(origin)) headers["Access-Control-Allow-Origin"] = origin;
  return headers;
}

function reply(status: number, body: Record<string, unknown>, headers: Record<string, string>) {
  return new Response(JSON.stringify(body), { status, headers });
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  const headers = headersFor(origin);

  if (req.method === "OPTIONS") {
    if (origin && !allowedOrigins.has(origin)) return reply(403, { error: "Origine non autorizzata." }, headers);
    return new Response("ok", { headers });
  }
  if (req.method !== "POST") return reply(405, { error: "Metodo non consentito." }, headers);
  if (origin && !allowedOrigins.has(origin)) return reply(403, { error: "Origine non autorizzata." }, headers);

  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) return reply(401, { error: "Accesso richiesto." }, headers);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!supabaseUrl || !anonKey) return reply(503, { error: "Servizio temporaneamente non configurato." }, headers);

  const supabase = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: { user }, error: userError } = await supabase.auth.getUser();
  if (userError || !user) return reply(401, { error: "Sessione non valida. Accedi di nuovo." }, headers);

  const { data: active, error: sessionError } = await supabase.rpc("is_current_session_active");
  if (sessionError || active !== true) return reply(401, { error: "Sessione terminata. Accedi nuovamente." }, headers);

  let body: { studyRoomId?: unknown };
  try { body = await req.json(); } catch { return reply(400, { error: "Richiesta non valida." }, headers); }
  if (!body || typeof body !== "object" || Array.isArray(body) ||
      typeof body.studyRoomId !== "string" ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(body.studyRoomId)) {
    return reply(400, { error: "Stanza non riconosciuta." }, headers);
  }

  const { data: rooms, error: roomError } = await supabase.rpc("list_open_study_rooms", { p_room_id: body.studyRoomId });
  const room = rooms?.[0] ?? null;
  if (roomError || !room || room.is_host !== true) {
    return reply(403, { error: "Solo chi ha creato questa stanza può chiuderla." }, headers);
  }

  const livekitUrl = Deno.env.get("LIVEKIT_URL");
  const apiKey = Deno.env.get("LIVEKIT_API_KEY");
  const apiSecret = Deno.env.get("LIVEKIT_API_SECRET");
  if (!livekitUrl || !apiKey || !apiSecret || !livekitUrl.startsWith("wss://") || livekitUrl.length > 255) {
    return reply(503, { error: "Il servizio audio non è configurato: non posso scollegare i partecipanti." }, headers);
  }

  if (room.status !== "closed") {
    const { data: updated, error: updateError } = await supabase
      .from("studio_biblico_rooms")
      .update({ status: "closed" })
      .eq("id", body.studyRoomId)
      .eq("status", "open")
      .select("id")
      .maybeSingle();
    if (updateError || !updated) {
      return reply(409, { error: "Non è stato possibile chiudere la stanza nel registro. Ricarica e riprova." }, headers);
    }
  }

  try {
    const service = new RoomServiceClient(livekitUrl.replace(/^wss:/, "https:"), apiKey, apiSecret);
    await service.deleteRoom("stanza-comunita-" + body.studyRoomId);
  } catch {
    return reply(502, {
      error: "La stanza è stata segnata come chiusa, ma non è stato possibile scollegare tutti i partecipanti. Riprova a chiuderla.",
    }, headers);
  }

  return reply(200, { closed: true, disconnected: true }, headers);
});
