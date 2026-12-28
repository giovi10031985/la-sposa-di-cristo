"use strict";

const CACHE_VERSION = "la-sposa-shell-v22";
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
            && !/\\b(no-store|private)\\b/i.test(cacheControl)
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
