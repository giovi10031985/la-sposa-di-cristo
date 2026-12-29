import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";
Deno.serve(async(req:Request)=>{
 if(req.method!=="POST")return new Response("Method not allowed",{status:405});
 const service=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY"),url=Deno.env.get("SUPABASE_URL");
 if(!service||!url)return Response.json({error:"Push service unavailable"},{status:503});
 const admin=createClient(url,service,{auth:{persistSession:false,autoRefreshToken:false}});
 const {data:pushConfig,error:configError}=await admin.rpc("get_room_push_vapid_config");
 if(configError||!pushConfig?.private_key||!pushConfig?.public_key||!pushConfig?.subject||!pushConfig?.cron_token)return Response.json({error:"Push configuration incomplete"},{status:503});
 if(req.headers.get("Authorization")!=="Bearer "+pushConfig.cron_token)return Response.json({error:"Unauthorized"},{status:401});
 webpush.setVapidDetails(pushConfig.subject,pushConfig.public_key,pushConfig.private_key);
 const now=Date.now(),until=new Date(now+15*60*1000).toISOString();
 const {data:rooms,error:roomsError}=await admin.from("studio_biblico_rooms").select("id,title,scheduled_at,status,host_id").in("status",["scheduled","open"]).not("scheduled_at","is",null).lte("scheduled_at",until).order("scheduled_at",{ascending:true}).limit(100);
 if(roomsError){console.error("room push query failed",roomsError.message,roomsError.code);return Response.json({error:"Unable to load scheduled rooms"},{status:500});}
 let sent=0,removed=0;
 for(const room of rooms||[]){
  const start=new Date(room.scheduled_at).getTime(),kind=room.status==="open"?"live_started":start<=now?"scheduled_now":"reminder_15m";
  if(kind==="reminder_15m"&&start-now>15*60*1000)continue;
  const recipients=new Set<string>([room.host_id]),{data:reservations}=await admin.from("studio_biblico_reservations").select("user_id").eq("room_id",room.id);
  for(const reservation of reservations||[])recipients.add(reservation.user_id);
  for(const userId of recipients){
   const {data:delivery,error:deliveryError}=await admin.from("room_push_deliveries").insert({room_id:room.id,user_id:userId,notification_kind:kind}).select("id").maybeSingle();if(deliveryError||!delivery)continue;
   const {data:subs}=await admin.from("room_push_subscriptions").select("id,endpoint,p256dh,auth").eq("user_id",userId);
   for(const sub of subs||[]){
    const payload=JSON.stringify({title:kind==="live_started"?"La diretta è iniziata":kind==="reminder_15m"?"Tra 15 minuti: "+room.title:"È arrivato l'orario: "+room.title,body:kind==="live_started"?"La stanza è aperta. Entra per partecipare.":kind==="reminder_15m"?"L'incontro programmato sta per iniziare.":"Apri La Sposa di Cristo e verifica l'incontro.",url:"/la-sposa-di-cristo/#studio-biblico",tag:"stanza-"+room.id+"-"+kind});
    try{await webpush.sendNotification({endpoint:sub.endpoint,keys:{p256dh:sub.p256dh,auth:sub.auth}},payload);sent++;}catch(error){const status=(error as {statusCode?:number})?.statusCode;if(status===404||status===410){await admin.from("room_push_subscriptions").delete().eq("id",sub.id);removed++;}}
   }
  }
 }
 return Response.json({ok:true,sent,removed});
});