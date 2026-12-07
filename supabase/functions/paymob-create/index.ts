// paymob-create — ينشئ عملية دفع Paymob لطلب ويحدّث جدول svc_payments.
// كل المفاتيح من أسرار Supabase (مفيش أي مفتاح في الكود):
//   PAYMOB_API_KEY · PAYMOB_INTEGRATION_ID · PAYMOB_IFRAME_ID · PAYMOB_HMAC_SECRET
//   SUPABASE_URL · SUPABASE_SERVICE_ROLE_KEY
// لو أي مفتاح ناقص: بيرجّع 503 { enabled:false } والتطبيق بيعرض «الدفع غير مفعّل».
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const PAYMOB = "https://accept.paymob.com/api";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);

  const apiKey = Deno.env.get("PAYMOB_API_KEY") ?? "";
  const integrationId = Deno.env.get("PAYMOB_INTEGRATION_ID") ?? "";
  const iframeId = Deno.env.get("PAYMOB_IFRAME_ID") ?? "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

  // مفيش مفاتيح = الميزة مقفولة بهدوء (مش خطأ في التطبيق).
  if (!apiKey || !integrationId || !iframeId || !supabaseUrl || !serviceKey) {
    return json({ enabled: false, reason: "PAYMOB_KEYS_MISSING" }, 503);
  }

  let orderId = "";
  try {
    const body = await req.json();
    orderId = String(body.order_id ?? "");
  } catch {
    return json({ error: "bad json" }, 400);
  }
  if (!orderId) return json({ error: "order_id مطلوب" }, 400);

  const admin = createClient(supabaseUrl, serviceKey, { auth: { persistSession: false } });

  const { data: order, error: orderErr } = await admin
    .from("svc_orders")
    .select("id, code, resident_id, provider_id, estimate_max, status")
    .eq("id", orderId)
    .single();
  if (orderErr || !order) return json({ error: "الطلب مش موجود" }, 404);
  if (["cancelled", "completed"].includes(order.status)) {
    return json({ error: "الطلب ده مقفول ومينفعش يدفع عليه" }, 409);
  }

  const amount = Number(order.estimate_max ?? 0);
  if (!(amount > 0)) return json({ error: "الطلب مش محدد له مبلغ" }, 400);
  const amountCents = Math.round(amount * 100);

  const { data: pay, error: payErr } = await admin
    .from("svc_payments")
    .insert({
      order_id: order.id,
      provider: "paymob",
      amount,
      currency: "EGP",
      status: "created",
    })
    .select("id")
    .single();
  if (payErr || !pay) return json({ error: "مش قادرين نسجّل عملية الدفع" }, 500);

  const merchantOrderId = `pay_${pay.id}`;

  try {
    const auth = await fetch(`${PAYMOB}/auth/tokens`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ api_key: apiKey }),
    }).then((r) => r.json());
    if (!auth?.token) throw new Error("PAYMOB_AUTH_FAILED");

    const orderRes = await fetch(`${PAYMOB}/ecommerce/orders`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        auth_token: auth.token,
        delivery_needed: false,
        amount_cents: amountCents,
        currency: "EGP",
        merchant_order_id: merchantOrderId,
        items: [{ name: order.code ?? "طلب", amount_cents: amountCents, quantity: 1 }],
      }),
    }).then((r) => r.json());
    if (!orderRes?.id) throw new Error("PAYMOB_ORDER_FAILED");

    const keyRes = await fetch(`${PAYMOB}/acceptance/payment_keys`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({
        auth_token: auth.token,
        amount_cents: amountCents,
        expiration: 3600,
        order_id: orderRes.id,
        billing_data: {
          first_name: "عميل", last_name: "شغل البلد",
          phone_number: "+201000000000", email: "client@shoghlelbalad.app",
          street: "-", building: "-", floor: "-", apartment: "-",
          city: "-", state: "-", country: "EG", postal_code: "-",
        },
        currency: "EGP",
        integration_id: Number(integrationId),
      }),
    }).then((r) => r.json());
    if (!keyRes?.token) throw new Error("PAYMOB_KEY_FAILED");

    await admin
      .from("svc_payments")
      .update({ provider_ref: String(orderRes.id), merchant_order_id: merchantOrderId })
      .eq("id", pay.id);

    return json({
      enabled: true,
      payment_id: pay.id,
      iframe_url: `${PAYMOB}/acceptance/iframes/${iframeId}?payment_token=${keyRes.token}`,
    });
  } catch (e) {
    await admin.from("svc_payments").update({ status: "failed" }).eq("id", pay.id);
    return json({ enabled: true, error: String(e) }, 502);
  }
});
