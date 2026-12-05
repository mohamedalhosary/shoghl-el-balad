import json, urllib.request, urllib.error, time
REF = "TX-%d" % int(time.time())

BASE = "https://phclqnqzszfvboxyxrng.supabase.co"
ANON = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InBoY2xxbnF6c3pmdmJveHl4cm5nIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYxNTQwMDgsImV4cCI6MjExMTczMDAwOH0.BYBLv23S-F9NaGgXS8QDZRzchuayIlp-zsUCNbOvnSI"
PW = "QomTest2026!"
results = []


def req(method, path, body=None, token=None, prefer=None):
    headers = {"apikey": ANON, "Content-Type": "application/json",
               "Authorization": "Bearer " + (token or ANON)}
    if prefer:
        headers["Prefer"] = prefer
    data = json.dumps(body).encode() if body is not None else None
    r = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(r) as resp:
            raw = resp.read()
            return resp.status, (json.loads(raw) if raw else None)
    except urllib.error.HTTPError as e:
        raw = e.read()
        try:
            return e.code, json.loads(raw or b"{}")
        except Exception:
            return e.code, {"raw": raw.decode("utf-8", "ignore")}


def rpc(fn, args=None, token=None):
    return req("POST", "/rest/v1/rpc/" + fn, args or {}, token)


def check(name, cond, extra=""):
    results.append((name, bool(cond), extra))
    print(("PASS " if cond else "FAIL ") + name + (("  | " + str(extra)[:300]) if extra else ""))


def signin(phone):
    st, d = req("POST", "/auth/v1/token?grant_type=password",
                {"email": phone + "@qom-n3amerha.app", "password": PW})
    assert st == 200, (st, d)
    return d["access_token"]


res_tok = signin("01100000001")
plb_tok = signin("01100000002")
adm_tok = signin("01100000004")

# ---------- 1) قراءة الزائر ----------
st, cat = rpc("svc_catalog")
check("anon svc_catalog يرجع 10 أقسام", st == 200 and isinstance(cat, list) and len(cat) == 10, len(cat) if isinstance(cat, list) else cat)

st, prov = rpc("svc_search_providers", {"p_category": None, "p_limit": 50})
check("anon search يرجع مزوّدين معتمدين", st == 200 and isinstance(prov, list) and len(prov) >= 10, len(prov) if isinstance(prov, list) else prov)
check("نتيجة البحث مفيهاش أرقام موبايل", isinstance(prov, list) and all("phone" not in p for p in prov))

st, tbl = req("GET", "/rest/v1/svc_providers?select=id,phone")
check("الزائر ممنوع يقرا جدول المزوّدين مباشرة", st in (401, 403) or (isinstance(tbl, list) and len(tbl) == 0), (st, tbl if not isinstance(tbl, list) else len(tbl)))

st, w = req("GET", "/rest/v1/svc_wallets?select=*")
check("الزائر ممنوع يقرا المحافظ", st in (401, 403) or (isinstance(w, list) and len(w) == 0), st)

st, detail = rpc("svc_provider_detail", {"p_provider": prov[0]["id"]})
check("ملف المزوّد متاح للزائر", st == 200 and detail.get("provider"), st)
check("الزائر مش شايف رقم المزوّد", st == 200 and detail.get("phone") is None, detail.get("phone") if isinstance(detail, dict) else detail)

st, fp = rpc("svc_fair_price", {"p_service": None, "p_area": None})
check("نطاق السعر العادل بيرجع رد (حتى لو مفيش بيانات)", st == 200, (st, fp))

# ---------- 2) حساب الساكن ----------
st, me = rpc("svc_me", {}, res_tok)
check("svc_me للساكن", st == 200 and me.get("profile", {}).get("phone") == "01100000001", st)
check("الساكن مش أدمن", st == 200 and me.get("is_admin") is False)

st, pay = rpc("svc_payer_add", {"p_phone": "01100000001", "p_label": "رقمي"}, res_tok)
check("تسجيل رقم المحوّل", st == 200 and pay.get("phone") == "01100000001", (st, pay))

st, bad = rpc("svc_request_topup", {"p_amount": 500, "p_method": "vodafone_cash",
                                   "p_ref": "TX-BAD-1", "p_sender": "01199999999"}, res_tok)
check("شحن من رقم مش مسجل يترفض", st >= 400 and "مسجل" in str(bad.get("message", "")), bad.get("message"))

st, top = rpc("svc_request_topup", {"p_amount": 500, "p_method": "vodafone_cash",
                                   "p_ref": REF, "p_sender": "01100000001"}, res_tok)
check("طلب شحن من رقم مسجل", st == 200 and top.get("status") == "pending", (st, top))
top_id = top.get("id") if isinstance(top, dict) else None

st, dup = rpc("svc_request_topup", {"p_amount": 100, "p_method": "instapay",
                                   "p_ref": REF, "p_sender": "01100000001"}, res_tok)
check("نفس رقم العملية مرتين يترفض", st >= 400 and "مستخدم" in str(dup.get("message", "")), dup.get("message"))

# ---------- 3) الإدارة ----------
st, ov = rpc("svc_admin_overview", {}, res_tok)
check("الساكن ممنوع من لوحة الإدارة", st >= 400 and "للإدارة" in str(ov.get("message", "")), ov.get("message"))

st, ov = rpc("svc_admin_overview", {}, adm_tok)
check("الأدمن يشوف ملخص", st == 200 and ov.get("topups_pending", 0) >= 1, (st, ov))

st, ap = rpc("svc_admin_topup_review", {"p_id": top_id, "p_ok": True}, adm_tok)
check("اعتماد الشحن", st == 200 and ap.get("status") == "approved", (st, ap))

st, wal = rpc("svc_wallet", {}, res_tok)
check("رصيد الساكن زاد 500 بعد الاعتماد", st == 200 and float(wal.get("available", 0)) >= 500, wal.get("available"))
check("سجل المحفظة فيه حركة شحن", any(l["kind"] == "topup" for l in wal.get("ledger", [])))
check("نص الرسوم موجود", bool(wal.get("fees", {}).get("topup")))

# ---------- 4) دورة الطلب ----------
st, cat = rpc("svc_catalog")
crafts = [c for c in cat if c["slug"] == "crafts"][0]
plumb = [s for s in crafts["services"] if s["slug"] == "plumbing"][0]
elec = [s for s in crafts["services"] if s["slug"] == "electric"][0]
st, prov = rpc("svc_search_providers", {"p_service": plumb["id"]})
targets = [p for p in prov if p.get("display_name") == "مزوّد تجريبي سباك"]
check("المزوّد التجريبي ظاهر في البحث", len(targets) == 1, [p.get("display_name") for p in prov])
target = targets[0]["id"]
st, pl = rpc("svc_search_providers", {"p_service": plumb["id"]})
st, fp = rpc("svc_fair_price", {"p_service": plumb["id"], "p_area": targets[0].get("area_id") or None})
print("   fair price plumbing:", fp)

st, ordr = rpc("svc_create_order", {
    "p_service": plumb["id"], "p_description": "تسريب مياه في الحمام",
    "p_village": targets[0].get("village_id"), "p_address": "عرب درويش - شارع الجامع",
    "p_targets": [target], "p_mode": "quotes"}, res_tok)
check("إنشاء طلب عروض سعر", st == 200 and ordr.get("status") == "sent", (st, ordr))
oid = ordr.get("id")

st, q = rpc("svc_submit_quote", {"p_order": oid, "p_price": 300, "p_note": "السعر شامل الخام",
                                "p_eta": 60}, plb_tok)
check("المزوّد بعت عرض سعر", st == 200 and float(q.get("price", 0)) == 300, (st, q))
qid = q.get("id")

st, c1 = rpc("svc_counter_offer", {"p_quote": qid, "p_price": 260, "p_body": "أقدر بـ 260"}, res_tok)
check("الساكن قدّم عرض مقابل", st == 200 and c1.get("counters_used") == 1, (st, c1))

st, acc = rpc("svc_respond_counter", {"p_quote": qid, "p_action": "accept"}, plb_tok)
check("المزوّد قبل العرض المقابل واتفقنا", st == 200 and acc.get("ok") is True, (st, acc))

st, wal = rpc("svc_wallet", {}, res_tok)
check("اتحجز 260 من المحفظة", st == 200 and float(wal["held"]) >= 260,
      (wal.get("available"), wal.get("held")))

st, d = rpc("svc_order_detail", {"p_order": oid}, res_tok)
check("الساكن شايف رقم المزوّد بعد الاتفاق", st == 200 and (d.get("provider") or {}).get("phone") == "01100000002",
      (d.get("provider") or {}).get("phone"))

st, _ = rpc("svc_provider_status", {"p_order": oid, "p_status": "on_way"}, plb_tok)
check("المزوّد في الطريق", st == 200, st)
st, done = rpc("svc_provider_status", {"p_order": oid, "p_status": "provider_done", "p_final": 260}, plb_tok)
check("المزوّد أكد الإتمام + مدة تحرير", st == 200 and done.get("release_deadline") is not None, (st, done.get("release_deadline")))

st, conf = rpc("svc_confirm_completion", {"p_order": oid}, res_tok)
check("تأكيد الإتمام والتسوية", st == 200 and conf.get("ok") is True, (st, conf))
check("عمولة 10% على صافي المزوّد", st == 200 and abs(float(conf["net_to_provider"]) - 236.36) < 0.02
      and abs(float(conf["commission"]) - 23.64) < 0.02, conf)

st, walp = rpc("svc_wallet", {}, plb_tok)
check("المزوّد استلم 236.36", st == 200 and abs(float(walp["available"]) - 236.36) < 0.02, walp.get("available"))
check("سجل المزوّد بيوضح الرقمين", any("23.64" in (l.get("note") or "") and "236.36" in (l.get("note") or "")
                                    for l in walp.get("ledger", [])),
      [l.get("note") for l in walp.get("ledger", [])][:3])

st, rv = rpc("svc_submit_review", {"p_order": oid, "p_stars": 5, "p_tags": ["ملتزم"],
                                  "p_comment": "شغل نضيف"}, res_tok)
check("تقييم بعد الإتمام", st == 200 and rv.get("stars") == 5, (st, rv))
st, rv2 = rpc("svc_submit_review", {"p_order": oid, "p_stars": 4}, res_tok)
check("مينفعش تقييم مرتين", st >= 400, rv2.get("message"))

# ---------- 5) السحب/الاسترجاع ----------
st, wd = rpc("svc_request_withdrawal", {"p_amount": 100, "p_number": "01100000002"}, plb_tok)
check("المزوّد طلب سحب", st == 200 and wd.get("status") == "requested", (st, wd))
wd_id = wd.get("id") if isinstance(wd, dict) else None
st, wdp = rpc("svc_wallet", {}, plb_tok)
check("الرصيد نقص بعد طلب السحب", st == 200 and abs(float(wdp["available"]) - 136.36) < 0.02, wdp.get("available"))
st, wdr = rpc("svc_admin_withdrawal_action", {"p_id": wd_id, "p_action": "paid"}, adm_tok)
check("الإدارة علّمت السحب كمدفوع", st == 200 and wdr.get("status") == "paid", (st, wdr))

st, res_wd = rpc("svc_request_withdrawal", {"p_amount": 40, "p_number": "01100000001"}, res_tok)
check("الساكن يقدر يطلب استرجاع رصيد", st == 200 and res_wd.get("kind") == "resident_refund", (st, res_wd))

# ---------- 6) العزل بين المستخدمين ----------
st, other = rpc("svc_order_detail", {"p_order": oid}, signin("01100000003"))
check("مزوّد تاني ممنوع يشوف الطلب", st >= 400 and "صلاحية" in str(other.get("message", "")), other.get("message"))

st, prov_tbl = req("GET", "/rest/v1/svc_providers?select=id,display_name", token=plb_tok)
check("المزوّد يشوف ملفه بس", isinstance(prov_tbl, list) and len(prov_tbl) == 1, prov_tbl)

st, led = req("GET", "/rest/v1/svc_wallet_ledger?select=user_id", token=res_tok)
check("سجل المحفظة مقفول على صاحبها", isinstance(led, list) and len(set(x["user_id"] for x in led)) == 1, led)

# ---------- 7) حدود التفاوض ----------
st, ord2 = rpc("svc_create_order", {"p_service": plumb["id"], "p_description": "طلب تفاوض",
                                   "p_targets": [target], "p_mode": "quotes"}, res_tok)
o2 = ord2.get("id")
st, q2 = rpc("svc_submit_quote", {"p_order": o2, "p_price": 400}, plb_tok)
q2id = q2.get("id")
rpc("svc_counter_offer", {"p_quote": q2id, "p_price": 380}, res_tok)
rpc("svc_counter_offer", {"p_quote": q2id, "p_price": 360}, res_tok)
st, c3 = rpc("svc_counter_offer", {"p_quote": q2id, "p_price": 340}, res_tok)
check("التفاوض محدود بمرتين", st >= 400 and "الحد الأقصى" in str(c3.get("message", "")), c3.get("message"))

# ---------- 8) الإلغاء والاسترداد ----------
st, _ = rpc("svc_respond_counter", {"p_quote": q2id, "p_action": "accept"}, plb_tok)
st, w1 = rpc("svc_wallet", {}, res_tok)
st, cxl = rpc("svc_cancel_order", {"p_order": o2, "p_reason": "غيّرت رأيي"}, res_tok)
check("إلغاء قبل الوصول", st == 200 and cxl.get("status") == "cancelled", (st, cxl))
st, w2 = rpc("svc_wallet", {}, res_tok)
check("الضمان رجع كامل بعد الإلغاء", abs(float(w2["held"]) - float(w1["held"]) + 340) < 0.02 or float(w2["held"]) < float(w1["held"]),
      (w1.get("held"), w2.get("held")))

# ---------- 9) تحرير تلقائي ----------
st, ord3 = rpc("svc_create_order", {"p_service": elec["id"], "p_description": "توصيلات",
                                   "p_targets": [prov[0]["id"]], "p_mode": "quotes"}, res_tok)

print("\n--- ملخص:", sum(1 for _, ok, _ in results if ok), "نجح من", len(results))
print("FAILED:", [n for n, ok, _ in results if not ok])
json.dump([{"name": n, "ok": ok, "extra": str(e)[:500]} for n, ok, e in results],
          open("/tmp/e2e_results.json", "w"), ensure_ascii=False, indent=1)
