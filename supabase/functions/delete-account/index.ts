import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const allowedOrigins = new Set(["https://giovi10031985.github.io"]);
const bucketName = "testimonianze-media";
const confirmationPhrase = "ELIMINA IL MIO ACCOUNT";

function corsHeaders(origin: string | null) {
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

function json(status: number, body: Record<string, unknown>, headers: Record<string, string>) {
  return new Response(JSON.stringify(body), { status, headers });
}

function getAuthTime(authorization: string): number | null {
  try {
    const token = authorization.slice("Bearer ".length);
    const parts = token.split(".");
    if (parts.length !== 3) return null;
    const payload = JSON.parse(atob(parts[1].replace(/-/g, "+").replace(/_/g, "/")));
    return Number.isInteger(payload.auth_time) ? payload.auth_time : null;
  } catch {
    return null;
  }
}

async function collectFiles(
  storage: any,
  folder: string,
  collected: string[],
  visited = new Set<string>(),
): Promise<void> {
  if (visited.has(folder)) throw new Error("Percorso Storage ripetuto");
  visited.add(folder);
  let offset = 0;
  while (true) {
    const { data, error } = await storage.list(folder, {
      limit: 1000,
      offset,
      sortBy: { column: "name", order: "asc" },
    });
    if (error) throw new Error("Impossibile verificare tutti i file dell'account");
    const entries = data ?? [];
    for (const entry of entries) {
      if (!entry.name || entry.name === "." || entry.name === ".." || entry.name.includes("/")) {
        throw new Error("Percorso Storage non valido");
      }
      const path = folder ? folder + "/" + entry.name : entry.name;
      if (entry.id === null && entry.metadata === null) {
        await collectFiles(storage, path, collected, visited);
      } else {
        collected.push(path);
      }
    }
    if (entries.length < 1000) break;
    offset += entries.length;
  }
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
  if (req.method !== "POST") return json(405, { error: "Metodo non consentito." }, headers);
  if (origin && !allowedOrigins.has(origin)) return json(403, { error: "Origine non autorizzata." }, headers);

  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) return json(401, { error: "Accedi di nuovo per continuare." }, headers);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const publishableKeysRaw = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
  const secretKeysRaw = Deno.env.get("SUPABASE_SECRET_KEYS");
  let anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  let serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  try {
    if (!anonKey && publishableKeysRaw) anonKey = JSON.parse(publishableKeysRaw).default;
    if (!serviceRoleKey && secretKeysRaw) serviceRoleKey = JSON.parse(secretKeysRaw).default;
  } catch {
    return json(503, { error: "Chiavi server non configurate correttamente." }, headers);
  }
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return json(503, { error: "Eliminazione account non configurata sul server." }, headers);
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await userClient.auth.getUser();
  const user = authData?.user;
  if (authError || !user) return json(401, { error: "Sessione non valida. Accedi di nuovo." }, headers);

  const { data: sessionActive, error: sessionError } = await userClient.rpc("is_current_session_active");
  if (sessionError || sessionActive !== true) {
    return json(401, { error: "Sessione terminata. Accedi nuovamente prima di eliminare l'account." }, headers);
  }

  const authTime = getAuthTime(authorization);
  const nowSeconds = Math.floor(Date.now() / 1000);
  if (authTime === null || authTime > nowSeconds + 30 || nowSeconds - authTime > 600) {
    return json(401, { error: "Per sicurezza, conferma nuovamente la password e riprova." }, headers);
  }

  let body: unknown;
  try {
    body = await req.json();
  } catch {
    return json(400, { error: "Richiesta non valida." }, headers);
  }
  if (!body || typeof body !== "object" || Array.isArray(body) ||
      (body as { confirmation?: unknown }).confirmation !== confirmationPhrase) {
    return json(400, { error: "Conferma non valida." }, headers);
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const storage = admin.storage.from(bucketName);

  try {
    const files: string[] = [];
    await collectFiles(storage, user.id, files);

    for (let index = 0; index < files.length; index += 1000) {
      const { error } = await storage.remove(files.slice(index, index + 1000));
      if (error) throw new Error("Non è stato possibile rimuovere tutti gli allegati");
    }

    const { error: deleteError } = await admin.auth.admin.deleteUser(user.id, false);
    if (deleteError) {
      return json(500, {
        error: "Gli allegati sono stati rimossi, ma l'account non è stato eliminato. Contatta l'assistenza prima di riprovare.",
      }, headers);
    }

    return json(200, { success: true }, headers);
  } catch {
    return json(500, {
      error: "Non è stato possibile completare l'eliminazione. L'account è rimasto attivo: riprova o contatta l'assistenza.",
    }, headers);
  }
});
