import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });

  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const url = Deno.env.get("SUPABASE_URL");
  if (!service || !url) return Response.json({ error: "Push service unavailable" }, { status: 503 });

  const admin = createClient(url, service, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: config, error: configError } = await admin.rpc("get_room_push_vapid_config");
  if (configError || !config?.private_key || !config?.public_key || !config?.subject || !config?.cron_token) {
    return Response.json({ error: "Push configuration incomplete" }, { status: 503 });
  }
  if (req.headers.get("Authorization") !== "Bearer " + config.cron_token) {
    return Response.json({ error: "Unauthorized" }, { status: 401 });
  }

  webpush.setVapidDetails(config.subject, config.public_key, config.private_key);
  const now = Date.now();
  const until = new Date(now + 15 * 60 * 1000).toISOString();
  const { data: rooms, error: roomsError } = await admin
    .from("studio_biblico_rooms")
    .select("id,title,scheduled_at,status,host_id")
    .in("status", ["scheduled", "open"])
    .not("scheduled_at", "is", null)
    .lte("scheduled_at", until)
    .order("scheduled_at", { ascending: true })
    .limit(100);

  if (roomsError) {
    console.error("room push query failed", roomsError.message, roomsError.code);
    return Response.json({ error: "Unable to load scheduled rooms" }, { status: 500 });
  }

  let sent = 0;
  let removed = 0;
  for (const room of rooms || []) {
    const start = new Date(room.scheduled_at).getTime();
    const kind = room.status === "open" ? "live_started" : start <= now ? "scheduled_now" : "reminder_15m";
    if (kind === "reminder_15m" && start - now > 15 * 60 * 1000) continue;

    const recipients = new Set<string>([room.host_id]);
    const { data: reservations, error: reservationsError } = await admin
      .from("studio_biblico_reservations")
      .select("user_id")
      .eq("room_id", room.id);
    if (reservationsError) {
      console.error("room reservation lookup failed", reservationsError.message, reservationsError.code);
      continue;
    }
    for (const reservation of reservations || []) recipients.add(reservation.user_id);

    for (const userId of recipients) {
      const { data: subscriptions, error: subscriptionsError } = await admin
        .from("room_push_subscriptions")
        .select("id,endpoint,p256dh,auth")
        .eq("user_id", userId);
      if (subscriptionsError) {
        console.error("room push subscription lookup failed", subscriptionsError.message);
        continue;
      }

      for (const subscription of subscriptions || []) {
        const { data: delivery, error: deliveryError } = await admin
          .from("room_push_deliveries")
          .upsert(
            { room_id: room.id, user_id: userId, subscription_id: subscription.id, notification_kind: kind },
            { onConflict: "room_id,subscription_id,notification_kind", ignoreDuplicates: true }
          )
          .select("id")
          .maybeSingle();

        if (deliveryError || !delivery) continue;

        const payload = JSON.stringify({
          title: kind === "live_started"
            ? "La diretta è iniziata"
            : kind === "reminder_15m"
              ? "Tra 15 minuti: " + room.title
              : "È arrivato l'orario: " + room.title,
          body: kind === "live_started"
            ? "La stanza è aperta. Entra per partecipare."
            : kind === "reminder_15m"
              ? "L'incontro programmato sta per iniziare."
              : "Apri La Sposa di Cristo e verifica l'incontro.",
          url: "/la-sposa-di-cristo/#studio-biblico",
          tag: "stanza-" + room.id + "-" + kind
        });

        try {
          await webpush.sendNotification(
            { endpoint: subscription.endpoint, keys: { p256dh: subscription.p256dh, auth: subscription.auth } },
            payload
          );
          sent++;
        } catch (error) {
          const status = (error as { statusCode?: number })?.statusCode;
          await admin.from("room_push_deliveries").delete().eq("id", delivery.id);
          if (status === 404 || status === 410) {
            await admin.from("room_push_subscriptions").delete().eq("id", subscription.id);
            removed++;
          } else {
            console.error("room push delivery failed", status || "network");
          }
        }
      }
    }
  }

  return Response.json({ ok: true, sent, removed });
});