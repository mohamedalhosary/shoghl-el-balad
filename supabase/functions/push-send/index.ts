// push-send — Supabase Edge Function (Deno)
// بيقرا صفوف صندوق الصادر المستحقة ويبعتها FCM HTTP v1، وبيسجل النتيجة.
//
// Secrets المطلوبة (Supabase → Project Settings → Edge Functions → Secrets، ولا واحد منها في الكود):
//   SUPABASE_URL               (بيتحط تلقائي)
//   SUPABASE_SERVICE_ROLE_KEY  (بيتحط تلقائي)
//   FCM_PROJECT_ID             من Firebase Console
//   FCM_CLIENT_EMAIL           من service account JSON
//   FCM_PRIVATE_KEY            من service account JSON (بـ \n زي ما هي)
//   PUSH_WEBHOOK_SECRET        انت اللي بتعمله (32 حرف عشوائي) وبيتحط في الـDatabase Webhook header
//
// بينادي على ٣ دوال في القاعدة: svc_push_due · svc_push_result (service_role بس)
// + بيمسح التوكنز الميتة من svc_device_tokens.

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SB_SECRET_KEY") ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const PROJECT_ID = Deno.env.get("FCM_PROJECT_ID") ?? "";
const CLIENT_EMAIL = Deno.env.get("FCM_CLIENT_EMAIL") ?? "";
const PRIVATE_KEY = (Deno.env.get("FCM_PRIVATE_KEY") ?? "").replace(/\\n/g, "\n");
// بنقارن هاش، مش قيمة: السر الخام مابيعديش على أي env بيقراه الكود.
// الهاش مش سر — من غيره محدش يزوّر هيدر.
const SECRET_SHA = (Deno.env.get("PUSH_WEBHOOK_SECRET_SHA256") ?? "").trim().toLowerCase();
const SECRET_NEXT_SHA = (Deno.env.get("PUSH_WEBHOOK_SECRET_NEXT_SHA256") ?? "").trim().toLowerCase();

async function sha256hex(s: string): Promise<string> {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

type OutboxRow = {
  id: string;
  user_id: string;
  title: string;
  body: string | null;
  data: Record<string, unknown>;
  kind: string;
  is_test: boolean;
  attempts: number;
  tokens: string[];
};

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

async function rpc<T>(fn: string, args: Record<string, unknown>): Promise<T> {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: {
      apikey: SERVICE_KEY,
      authorization: `Bearer ${SERVICE_KEY}`,
      "content-type": "application/json",
    },
    body: JSON.stringify(args),
  });
  if (!res.ok) throw new Error(`${fn} ${res.status}: ${await res.text()}`);
  return await res.json() as T;
}

// ── OAuth2: JWT من حساب الخدمة ← access token (الكاش ساعة) ──
let cachedToken: { value: string; exp: number } | null = null;

function b64url(bytes: Uint8Array): string {
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

const enc = new TextEncoder();

async function accessToken(): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.exp - 60 > now) return cachedToken.value;
  if (!PROJECT_ID || !CLIENT_EMAIL || !PRIVATE_KEY) throw new Error("إعدادات FCM ناقصة");

  const header = b64url(enc.encode(JSON.stringify({ alg: "RS256", typ: "JWT" })));
  const claims = b64url(enc.encode(JSON.stringify({
    iss: CLIENT_EMAIL,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  })));
  const signingInput = `${header}.${claims}`;

  const pem = PRIVATE_KEY.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, enc.encode(signingInput)),
  );
  const assertion = `${signingInput}.${b64url(sig)}`;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!res.ok) throw new Error(`oauth ${res.status}: ${await res.text()}`);
  const tok = await res.json() as { access_token: string; expires_in: number };
  cachedToken = { value: tok.access_token, exp: now + (tok.expires_in ?? 3600) };
  return cachedToken.value;
}

// كل قيم data لازم تكون strings في FCM
const stringData = (d: Record<string, unknown>) => {
  const out: Record<string, string> = {};
  for (const [k, v] of Object.entries(d ?? {})) out[k] = typeof v === "string" ? v : JSON.stringify(v);
  return out;
};

async function sendToToken(token: string, row: OutboxRow, bearer: string) {
  const res = await fetch(`https://fcm.googleapis.com/v1/projects/${PROJECT_ID}/messages:send`, {
    method: "POST",
    headers: { authorization: `Bearer ${bearer}`, "content-type": "application/json" },
    body: JSON.stringify({
      message: {
        token,
        notification: { title: row.title, body: row.body ?? "" },
        data: stringData({ ...row.data, kind: row.kind }),
        android: { priority: "high" },
        apns: { payload: { aps: { sound: "default" } } },
      },
    }),
  });
  if (res.ok) return { ok: true as const, dead: false };
  const text = await res.text();
  const dead = res.status === 404 || /UNREGISTERED|INVALID_ARGUMENT|NOT_FOUND/.test(text);
  return { ok: false as const, dead, error: `${res.status} ${text.slice(0, 300)}` };
}

async function dropToken(token: string) {
  await fetch(`${SUPABASE_URL}/rest/v1/svc_device_tokens?token=eq.${encodeURIComponent(token)}`, {
    method: "DELETE",
    headers: { apikey: SERVICE_KEY, authorization: `Bearer ${SERVICE_KEY}` },
  });
}

async function processRow(row: OutboxRow) {
  // الداتا التجريبية عمرها ما توصل موبايل حقيقي — بتتعلّم skipped وبس
  if (row.is_test) {
    await rpc("svc_push_skip", { p_id: row.id });
    return { id: row.id, skipped: true };
  }
  if (!row.tokens?.length) {
    await rpc("svc_push_result", { p_id: row.id, p_ok: false, p_error: "مفيش توكن للجهاز" });
    return { id: row.id, ok: false, reason: "no_token" };
  }
  const bearer = await accessToken();
  const errors: string[] = [];
  let delivered = 0;
  for (const token of row.tokens) {
    const r = await sendToToken(token, row, bearer);
    if (r.ok) delivered++;
    else {
      errors.push(r.error);
      if (r.dead) await dropToken(token);
    }
  }
  await rpc("svc_push_result", {
    p_id: row.id,
    p_ok: delivered > 0,
    p_error: delivered > 0 ? null : errors.join(" | ").slice(0, 400),
  });
  return { id: row.id, ok: delivered > 0, delivered };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { ok: false, error: "POST بس" });

  const secret = req.headers.get("x-push-secret") ?? "";
  const bearerIsService = (req.headers.get("authorization") ?? "") === `Bearer ${SERVICE_KEY}`;
  // fail-closed: لو الإعداد ناقص، الدالة بترفض — مش بتقبل أي حد.
  if (!SECRET_SHA && !SECRET_NEXT_SHA) {
    return json(500, { ok: false, error: "misconfigured: مفيش أي هاش سر متعرّف" });
  }
  const got = secret ? await sha256hex(secret) : "";
  const secretOk = (SECRET_SHA !== "" && got === SECRET_SHA)
    || (SECRET_NEXT_SHA !== "" && got === SECRET_NEXT_SHA);
  if (!secretOk && !bearerIsService) {
    return json(401, { ok: false, error: "التوقيع غلط" });
  }

  let body: Record<string, unknown> = {};
  try { body = await req.json(); } catch { /* فاضي */ }

  // تقدر تناديها بأيدك (drain) أو تيجي من Database Webhook على svc_push_outbox
  const single = (body.record as { id?: string } | undefined)?.id;
  const limit = typeof body.limit === "number" ? body.limit : 50;

  try {
    const due = await rpc<{ ok: boolean; items: OutboxRow[] }>("svc_push_due", { p_limit: limit });
    const all = due.items ?? [];
    const rows = single ? all.filter((r) => r.id === single) : all;
    const results = [];
    for (const row of rows) results.push(await processRow(row));
    return json(200, { ok: true, processed: results.length, results });
  } catch (e) {
    return json(500, { ok: false, error: String(e) });
  }
});
