import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
const allowedOrigins = new Set(["https://giovi10031985.github.io"]);
const headers = (origin: string | null) => { const h:Record<string,string>={"Vary":"Origin","Access-Control-Allow-Headers":"authorization, x-client-info, apikey, content-type","Access-Control-Allow-Methods":"POST, OPTIONS","Content-Type":"application/json","Cache-Control":"no-store"}; if(origin&&allowedOrigins.has(origin))h["Access-Control-Allow-Origin"]=origin; return h; };
const json=(status:number,body:Record<string,unknown>,h:Record<string,string>)=>new Response(JSON.stringify(body),{status,headers:h});
Deno.serve(async(req:Request)=>{
 const origin=req.headers.get("origin"),h=headers(origin);
 if(req.method==="OPTIONS")return origin&&!allowedOrigins.has(origin)?json(403,{error:"Origine non autorizzata."},h):new Response("ok",{headers:h});
 if(req.method!=="POST")return json(405,{error:"Metodo non consentito."},h);
 if(origin&&!allowedOrigins.has(origin))return json(403,{error:"Origine non autorizzata."},h);
 const authorization=req.headers.get("Authorization");if(!authorization?.startsWith("Bearer "))return json(401,{error:"Accedi per gestire le notifiche."},h);
 const url=Deno.env.get("SUPABASE_URL"),anon=Deno.env.get("SUPABASE_ANON_KEY"),service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
 if(!url||!anon||!service)return json(503,{error:"Servizio notifiche non configurato."},h);
 const userClient=createClient(url,anon,{global:{headers:{Authorization:authorization}},auth:{persistSession:false,autoRefreshToken:false}});
 const {data:{user},error:authError}=await userClient.auth.getUser();if(authError||!user)return json(401,{error:"Sessione non valida."},h);
 const {data:active,error:activeError}=await userClient.rpc("is_current_session_active");if(activeError||active!==true)return json(401,{error:"Sessione terminata. Accedi nuovamente."},h);
 let body:Record<string,unknown>;try{const parsed=await req.json();if(!parsed||typeof parsed!=="object"||Array.isArray(parsed))throw new Error();body=parsed;}catch{return json(400,{error:"Richiesta non valida."},h);}
 const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
 const {data:pushConfig,error:pushConfigError}=await admin.rpc("get_room_push_vapid_config");
 const publicKey=pushConfig?.public_key||"";
 if(body.action==="config"){if(pushConfigError||!publicKey)return json(503,{error:"Notifiche push non ancora configurate."},h);return json(200,{publicKey},h);}
 if(body.action==="unsubscribe"){const endpoint=body.endpoint;if(typeof endpoint!=="string"||endpoint.length>2048)return json(400,{error:"Dispositivo non riconosciuto."},h);const {error}=await admin.from("room_push_subscriptions").delete().eq("user_id",user.id).eq("endpoint",endpoint);return error?json(500,{error:"Non è stato possibile disattivare le notifiche."},h):json(200,{ok:true},h);}
 if(body.action==="subscribe"){if(!publicKey)return json(503,{error:"Notifiche push non ancora configurate."},h);const sub=body.subscription as {endpoint?:unknown;keys?:{p256dh?:unknown;auth?:unknown}}|undefined;const endpoint=sub?.endpoint,p256dh=sub?.keys?.p256dh,auth=sub?.keys?.auth;
 if(typeof endpoint!=="string"||endpoint.length>2048||!endpoint.startsWith("https://")||typeof p256dh!=="string"||p256dh.length>256||typeof auth!=="string"||auth.length>256)return json(400,{error:"Dati del dispositivo non validi."},h);
 const {data:existing,error:lookupError}=await admin.from("room_push_subscriptions").select("id,user_id").eq("endpoint",endpoint).maybeSingle();if(lookupError)return json(500,{error:"Non è stato possibile verificare il dispositivo."},h);
 // La registrazione è un'azione esplicita dell'utente: se il dispositivo era associato
 // a un altro account, trasferiamo l'associazione al conto attualmente autenticato.
 const {error}=existing?await admin.from("room_push_subscriptions").update({user_id:user.id,p256dh,auth,updated_at:new Date().toISOString()}).eq("id",existing.id):await admin.from("room_push_subscriptions").insert({user_id:user.id,endpoint,p256dh,auth});
 return error?json(500,{error:"Non è stato possibile salvare questo dispositivo."},h):json(200,{ok:true},h);}
 return json(400,{error:"Azione non riconosciuta."},h);
});