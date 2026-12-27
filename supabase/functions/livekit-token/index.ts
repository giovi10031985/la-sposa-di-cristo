import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import { AccessToken } from "npm:livekit-server-sdk@2.21.0";

const allowedOrigins = new Set([
  "https://giovi10031985.github.io",
]);

function corsHeaders(origin: string | null) {
  const headers: Record<string, string> = {
    "Vary": "Origin",
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Content-Type": "application/json",
  };
  if (origin && allowedOrigins.has(origin)) {
    headers["Access-Control-Allow-Origin"] = origin;
  }
  return headers;
}

function json(status: number, body: Record<string, unknown>, headers: Record<string, string>) {
  return new Response(JSON.stringify(body), { status, headers });
}

Deno.serve(async (req: Request) => {
  const origin = req.headers.get("origin");
  const headers = corsHeaders(origin);

  if (req.method === "OPTIONS") {
    if (origin && !allowedOrigins.has(origin)) {
      return json(403, { error: "Origine non autorizzata." }, headers);
    }
    return new Response("ok", { headers });
  }

  if (req.method !== "POST") {
    return json(405, { error: "Metodo non consentito." }, headers);
  }

  if (origin && !allowedOrigins.has(origin)) {
    return json(403, { error: "Origine non autorizzata." }, headers);
  }

  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) {
    return json(401, { error: "Accesso richiesto." }, headers);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!supabaseUrl || !supabaseAnonKey) {
    return json(503, { error: "Servizio temporaneamente non configurato." }, headers);
  }

  const supabase = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  let authResult;
  try {
    authResult = await supabase.auth.getUser();
  } catch {
    return json(503, { error: "Non è stato possibile verificare la sessione. Riprova." }, headers);
  }
  const user = authResult.data?.user;
  if (authResult.error || !user) {
    return json(401, { error: "Sessione non valida. Accedi di nuovo." }, headers);
  }

  const { data: sessionActive, error: sessionError } = await supabase.rpc("is_current_session_active");
  if (sessionError || sessionActive !== true) {
    return json(401, { error: "Sessione terminata. Accedi nuovamente per entrare nella stanza." }, headers);
  }

  let body: { room?: unknown; studyRoomId?: unknown } | null;
  try {
    body = await req.json();
  } catch {
    return json(400, { error: "Richiesta non valida." }, headers);
  }

  if (!body || typeof body !== "object" || Array.isArray(body) ||
      body.room !== "studio_personale" ||
      typeof body.studyRoomId !== "string" ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(body.studyRoomId)) {
    return json(400, { error: "Stanza non riconosciuta." }, headers);
  }

  let roomName = "";
  let isStudyHost = false;
  if (body.room === "studio_personale") {
    const { data: studyRooms, error: roomError } = await supabase
      .rpc("list_open_study_rooms", { p_room_id: body.studyRoomId as string });
    const studyRoom = studyRooms?.[0] ?? null;
    if (roomError || !studyRoom || studyRoom.status !== "open") {
      return json(403, { error: "Questa stanza di studio non è disponibile." }, headers);
    }
    isStudyHost = studyRoom.is_host === true;
    if (!isStudyHost) {
      const { data: membership, error: membershipError } = await supabase
        .from("studio_biblico_members")
        .select("room_id")
        // RLS limita già la lettura alla membership dell'utente autenticato.
        .eq("room_id", studyRoom.id)
        .maybeSingle();
      if (membershipError || !membership) {
        return json(403, { error: "Prima devi unirti a questa stanza di studio." }, headers);
      }
    }
    roomName = "stanza-comunita-" + studyRoom.id;
  }

  const livekitUrl = Deno.env.get("LIVEKIT_URL");
  const apiKey = Deno.env.get("LIVEKIT_API_KEY");
  const apiSecret = Deno.env.get("LIVEKIT_API_SECRET");

  if (!livekitUrl || !apiKey || !apiSecret ||
      !livekitUrl.startsWith("wss://") ||
      livekitUrl.length > 255) {
    return json(503, { error: "Le stanze audio non sono ancora configurate." }, headers);
  }

  let moderatorCheck;
  try {
    moderatorCheck = await supabase.rpc("is_adoration_moderator");
  } catch {
    return json(503, { error: "Non è stato possibile verificare i permessi di accesso." }, headers);
  }
  const isModerator = moderatorCheck.data;
  if (moderatorCheck.error) {
    return json(503, { error: "Non è stato possibile verificare i permessi di accesso." }, headers);
  }

  try {
    const token = new AccessToken(apiKey, apiSecret, {
      identity: crypto.randomUUID(),
      name: "Partecipante",
      ttl: 600,
    });

    token.addGrant({
      roomJoin: true,
      room: roomName,
      roomAdmin: isModerator === true || isStudyHost,
      canPublish: true,
      canPublishSources: ["microphone"],
      canSubscribe: true,
      canPublishData: false,
      canUpdateOwnMetadata: false,
    });

    const jwt = await token.toJwt();
    return json(200, {
      token: jwt,
      serverUrl: livekitUrl,
      room: roomName,
      expiresIn: 600,
      moderator: isModerator === true || isStudyHost,
    }, headers);
  } catch {
    return json(500, { error: "Non è stato possibile preparare l'accesso alla stanza." }, headers);
  }
});
