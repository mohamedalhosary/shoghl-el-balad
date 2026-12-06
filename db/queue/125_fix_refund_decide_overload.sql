-- 125_fix_refund_decide_overload.sql — إزالة overload غامض لـsvc_admin_refund_decide
--
-- المشكلة: على الحي فيه نسختين:
--   svc_admin_refund_decide(uuid, boolean, text)          ← نسخة 118 (بها default للـnote)
--   svc_admin_refund_decide(uuid, boolean, text, text)    ← نسخة زيادة من مسار تاني
-- أي نداء بـ٣ وسائط (أو بنص/ null) بيرمي:
--   function svc_admin_refund_decide(uuid,boolean,unknown) is not unique
-- الحل: نسخة واحدة بس، وهي اللي فيها الباراميتر الافتراضي. النسخة الزيادة بتتمسح.
--
-- ⚠️ لو التطبيق بينادي بـ٤ وسائط، لازم يتحوّل لـ٣ (الوسيط الرابع كان زيادة؛ الدالة بتسجّل
--    كل حاجة في svc_audit). ولو الوسيط الرابع كان بيحمل معنى مهم، بلّغني وأنا أعمله نسخة
--    ٤ وسائط **من غير** default، وده كمان بيرفع الغموض.
--
-- الملف آمن: لو النسخة الأساسية مش موجودة، أو حصل خطأ في أي حذف، الترانزاكشن بيتراجع كله.

begin;

do $$
declare
  keep_sig text := 'svc_admin_refund_decide(uuid,boolean,text)';
  r record; n int := 0;
begin
  if to_regprocedure('public.' || keep_sig) is null then
    raise exception '125: النسخة الأساسية % مش موجودة — التنفيذ متوقف', keep_sig;
  end if;
  for r in
    select p.oid::regprocedure::text as sig
      from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
     where ns.nspname = 'public' and p.proname = 'svc_admin_refund_decide'
  loop
    if r.sig <> keep_sig then
      raise notice '125: بيتمسح overload زيادة: %', r.sig;
      execute 'drop function public.' || r.sig;
      n := n + 1;
    end if;
  end loop;
  raise notice '125: اتمسح % نسخة زيادة. النسخة الباقية: %', n, keep_sig;
end $$;

-- ═══ مراجعة كل دوال svc_%: تجمّعات فيها أكتر من نسخة + default = غموض محتمل ═══
-- (الاستعلام كامل تحت، وده بلوك بيسجّل اللي لسه موجود في اللوج وقت التنفيذ)
do $$
declare r record; n int := 0;
begin
  for r in
    select p.proname, count(*) as c, string_agg(p.oid::regprocedure::text, ' | ' order by p.pronargs) as sigs
      from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
     where ns.nspname = 'public' and p.proname like 'svc\_%'
     group by p.proname
    having count(*) > 1 and bool_or(p.proargdefaults is not null)
  loop
    n := n + 1;
    raise notice '125: غموض محتمل — % (%): %', r.proname, r.c, r.sigs;
  end loop;
  raise notice '125: عدد الدوال اللي فيها غموض محتمل بعد التنفيذ: %', n;
end $$;

-- ═══ بلوك تحقق ═══
do $$
declare adm uuid; r jsonb; err text; cnt int;
begin
  begin
    select count(*) into cnt from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
     where ns.nspname = 'public' and p.proname = 'svc_admin_refund_decide';
    if cnt <> 1 then raise exception 'التحقق فشل: لسه فيه % نسخة', cnt; end if;

    select a.user_id into adm from public.svc_admins a where a.level = 'super' limit 1;
    if adm is null then
      raise notice '125: التحقق من النداء متخطّى — مفيش أدمن عام';
    else
      perform set_config('request.jwt.claims', json_build_object('sub', adm::text, 'role','authenticated')::text, true);
      begin
        r := public.svc_admin_refund_decide('00000000-0000-0000-0000-0000000000ff'::uuid, true, 'اختبار');
        err := 'NO_ERROR';
      exception when others then err := sqlerrm; end;
      if err like '%is not unique%' then raise exception 'التحقق فشل: لسه غامض (%)', err; end if;
      if err not like '%الاسترداد مش موجود%' then
        raise exception 'التحقق فشل: الرد مش متوقع (%)', err; end if;
      -- نداء بوسيطين برضه لازم يتحل (الباراميتر الافتراضي)
      begin
        r := public.svc_admin_refund_decide('00000000-0000-0000-0000-0000000000ff'::uuid, false);
        err := 'NO_ERROR';
      exception when others then err := sqlerrm; end;
      if err like '%is not unique%' or err like '%does not exist%' then
        raise exception 'التحقق فشل: نداء بوسيطين (%)', err; end if;
    end if;
    raise notice '125: التحقق نجح — نسخة واحدة والنداء بيتحل من غير غموض.';
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm = '__OK__' then raise notice '125: خلص التحقق.';
    else raise exception '125: التحقق فشل — %', sqlerrm; end if;
  end;
end $$;

commit;

-- ═══ استعلام المراجعة (شغّله لوحده لو عايز القايمة كاملة) ═══
-- select p.proname, count(*) as overloads,
--        string_agg(p.oid::regprocedure::text, E'\n' order by p.pronargs) as signatures,
--        bool_or(p.proargdefaults is not null) as has_defaults
--   from pg_proc p join pg_namespace ns on ns.oid = p.pronamespace
--  where ns.nspname = 'public' and p.proname like 'svc\_%'
--  group by p.proname having count(*) > 1
--  order by 4 desc, 2 desc, 1;
