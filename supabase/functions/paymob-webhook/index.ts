// paymob-webhook — يستقبل نداء Paymob، يتحقق من التوقيع (HMAC SHA-512)،
// ويحدّث svc_payments والطلب. أي طلب توقيعه غلط بيترفض 401 ومش بيلمس أي داتا.
// المفتاح من الأسرار: PAYMOB_HMAC_SECRET (ومعاه SUPABASE_URL + SERVICE_ROLE_KEY).
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

// ترتيب الحقول ده هو اللي Paymob بيوقّع عليه — ممنوع يتغيّر.
const SIGNED_FIELDS = [
  "amount_cents", "created_at", "currency", "error_occured", "has_parent_transaction",
  "id", "integration_id", "is_3d_secure", "is_auth", "is_capture", "is_refunded",
  "is_standalone_payment", "is_voided", "order", "owner", "pending",
  "source_data_pan", "source_data_sub_type", "source_data_type", "success",
];

async function hmacHex(secret: string, message: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw", new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-512" }, false, ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(message));
  return [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function pick(obj: Record<string, unknown>, path: string): unknown {
  return path.split(".").reduce<unknown>((acc, part) => {
    if (acc && typeof acc === "object") return (acc as Record<string, unknown>)[part];
    return undefined;
  }, obj);
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);

  const secret = Deno.env.get("PAYMOB_HMAC_SECRET") ?? "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (!secret || !supabaseUrl || !serviceKey) return json({ enabled: false }, 503);

  const url = new URL(req.url);
  const hmacFromQuery = url.searchParams.get("hmac") ?? "";
  let payload: Record<string, unknown>;
  try {
    payload = await req.json();
  } catch {
    return json({ error: "bad json" }, 400);
  }

  const obj = (payload.obj ?? payload) as Record<string, unknown>;
  const message = SIGNED_FIELDS.map((f) => {
    const v = pick(obj, f);
    return v === null || v === undefined ? "" : String(v);
  }).join("");
  const expected = await hmacHex(secret, message);
  const provided = (hmacFromQuery || String(payload.hmac ?? "")).toLowerCase();
  if (!provided || provided !== expected) return json({ error: "bad signature" }, 401);

  const merchantOrderId = String(pick(obj, "order.merchant_order_id") ?? "");
  const paymentId = merchantOrderId.startsWith("pay_") ? merchantOrderId.slice(4) : "";
  if (!paymentId) return json({ error: "merchant_order_id مش معروف" }, 400);

  const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false } });
  const success = obj.success === true || obj.success === "true";
  const txnId = String(obj.id ?? "");

  const { data: row } = await admin
    .from("svc_payments")
    .select("id, order_id, amount, status")
    .eq("id", paymentId)
    .single();
  if (!row) return json({ error: "عملية الدفع مش موجودة" }, 404);

  // idempotent: نفس العملية مرتين مش بتغيّر حاجة.
  if (row.status === "paid") return json({ ok: true, already: true });

  await admin
    .from("svc_payments")
    .update({
      status: success ? "paid" : "failed",
      provider_txn: txnId,
      paid_at: success ? new Date().toISOString() : null,
      raw: payload,
    })
    .eq("id", row.id);

  if (success) {
    // المبلغ اللي اتدفع بيتسجل على الطلب. العمولة بتتحسب في دالة السيرفر
    // المعتمدة (svc_commission_*) مش هنا — عشان مصدر واحد للحساب.
    await admin.rpc("svc_payment_paid", { p_payment: row.id }).then(() => null, () => null);
  }

  return json({ ok: true, status: success ? "paid" : "failed" });
});
