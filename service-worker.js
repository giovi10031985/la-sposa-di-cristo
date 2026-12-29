"use strict";

const CACHE_VERSION = "la-sposa-shell-v29";
const BASE_PATH = "/la-sposa-di-cristo/";
const APP_SHELL = [
  BASE_PATH,
  BASE_PATH + "manifest.webmanifest",
  BASE_PATH + "icon.svg"
];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(CACHE_VERSION)
      .then((cache) => cache.addAll(APP_SHELL))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(
        keys.filter((key) => key.startsWith("la-sposa-shell-") && key !== CACHE_VERSION)
          .map((key) => caches.delete(key))
      ))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("push", (event) => {
  let payload = {};
  try {
    payload = event.data ? event.data.json() : {};
  } catch (_) {
    payload = { body: event.data ? event.data.text() : "" };
  }
  const title = typeof payload.title === "string" && payload.title.trim()
    ? payload.title.slice(0, 100)
    : "La Sposa di Cristo";
  const body = typeof payload.body === "string"
    ? payload.body.slice(0, 240)
    : "Hai un nuovo promemoria per un incontro.";
  const requestedUrl = typeof payload.url === "string" ? payload.url : BASE_PATH + "#studio-biblico";
  let safeUrl = BASE_PATH + "#studio-biblico";
  try {
    const parsed = new URL(requestedUrl, self.location.origin);
    if (parsed.origin === self.location.origin && parsed.pathname.startsWith(BASE_PATH)) {
      safeUrl = parsed.pathname + parsed.search + parsed.hash;
    }
  } catch (_) {}
  event.waitUntil(self.registration.showNotification(title, {
    body,
    icon: BASE_PATH + "icon.svg",
    badge: BASE_PATH + "icon.svg",
    data: { url: safeUrl },
    tag: typeof payload.tag === "string" ? payload.tag.slice(0, 100) : "la-sposa-notifica"
  }));
});

self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  const requestedUrl = event.notification.data?.url || BASE_PATH + "#studio-biblico";
  let targetUrl = self.location.origin + BASE_PATH + "#studio-biblico";
  try {
    const parsed = new URL(requestedUrl, self.location.origin);
    if (parsed.origin === self.location.origin && parsed.pathname.startsWith(BASE_PATH)) {
      targetUrl = parsed.href;
    }
  } catch (_) {}
  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({ type: "window", includeUncontrolled: true });
    for (const client of windows) {
      if (client.url.startsWith(self.location.origin + BASE_PATH)) {
        if ("navigate" in client) await client.navigate(targetUrl);
        return client.focus();
      }
    }
    if (self.clients.openWindow) return self.clients.openWindow(targetUrl);
  })());
});

self.addEventListener("fetch", (event) => {
  const request = event.request;
  if (request.method !== "GET") return;

  const url = new URL(request.url);
  if (url.origin !== self.location.origin || !url.pathname.startsWith(BASE_PATH)) return;

  // Le pagine dell'app vengono aggiornate dalla rete; offline si mostra
  // soltanto la struttura già memorizzata. I dati personali/API non vengono messi in cache.
  if (request.mode === "navigate") {
    event.respondWith(
      fetch(request)
        .then(async (response) => {
          const contentType = response.headers.get("content-type") || "";
          const cacheControl = response.headers.get("cache-control") || "";
          const isPublicHtml = response.ok
            && response.type === "basic"
            && contentType.toLowerCase().includes("text/html")
            && !/\b(no-store|private)\b/i.test(cacheControl)
            && !response.redirected;
          if (isPublicHtml) {
            const copy = response.clone();
            await caches.open(CACHE_VERSION).then((cache) => cache.put(BASE_PATH, copy));
          }
          return response;
        })
        .catch(async () => (await caches.match(BASE_PATH)) || Response.error())
    );
    return;
  }

  if (url.pathname === BASE_PATH + "manifest.webmanifest" || url.pathname === BASE_PATH + "icon.svg") {
    event.respondWith(
      caches.match(request).then((cached) => cached || fetch(request))
    );
  }
});
