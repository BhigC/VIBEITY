// VIBEITY: sends a push notification to every phone / browser a person has turned notifications on for.
// Already deployed to your project (name: send-push). Called only by the database, which sends the private header x-push-secret.
import { createClient } from "npm:@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";

Deno.serve(async (req: Request) => {
  try {
    if (req.method !== "POST") return new Response("method not allowed", { status: 405 });
    const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    const { data: cfg, error: cfgErr } = await supabase.from("push_config").select("key,value");
    if (cfgErr) return new Response(JSON.stringify({ error: "config: " + cfgErr.message }), { status: 500 });
    const c: Record<string, string> = Object.fromEntries((cfg || []).map((r: any) => [r.key, r.value]));
    if (!c.secret || req.headers.get("x-push-secret") !== c.secret) return new Response("forbidden", { status: 403 });
    const { user_id, title, body, url, tag } = await req.json();
    if (!user_id) return new Response(JSON.stringify({ error: "user_id missing" }), { status: 400 });
    webpush.setVapidDetails(c.subject, c.vapid_public, c.vapid_private);
    const { data: subs } = await supabase.from("push_subscriptions").select("id,endpoint,p256dh,auth").eq("user_id", user_id);
    const payload = JSON.stringify({ title: title || "VIBEITY", body: body || "", url: url || "/", tag: tag || "vibeity" });
    const results: any[] = [];
    for (const s of subs || []) {
      try {
        await webpush.sendNotification({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } }, payload, { TTL: 86400, urgency: "high" });
        results.push({ ok: true });
      } catch (e: any) {
        const code = e?.statusCode;
        results.push({ ok: false, code, msg: String(e?.body || e?.message || e).slice(0, 140) });
        if (code === 404 || code === 410) await supabase.from("push_subscriptions").delete().eq("id", s.id);
      }
    }
    return new Response(JSON.stringify({ devices: results.length, sent: results.filter((r) => r.ok).length, results }), { headers: { "Content-Type": "application/json" } });
  } catch (e: any) {
    return new Response(JSON.stringify({ error: String(e?.message || e) }), { status: 500, headers: { "Content-Type": "application/json" } });
  }
});
