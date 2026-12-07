-- =====================================================================
-- 159_commission_void_and_rule_history.sql
--   (أ) قاعدة تاريخية 7% قبل أقدم عمولة  — مش إعفاء من الفحص
--   (ب) توسيع svc_commissions_status_check ليشمل 'void'
--   (ج) svc_admin_commission_void — بنسخة 'void' + تنظيف العمولات التجريبية
--   (د) تصنيف كل دالة/فيو بتجمّع حالات العمولات: whitelist (آمن) / blacklist (محتاج void)
--
-- كل الكتابات هنا مقصودة وثابتة. التنظيف بيلغي عمولات pending على شغلانات is_test بس.
-- التقرير آخر جملة.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

create or replace function pg_temp.hc(p_tbl text, p_col text) returns boolean language sql as $$
  select exists (select 1 from information_schema.columns
                  where table_schema='public' and table_name=p_tbl and column_name=p_col);
$$;

-- =====================================================================
-- (أ) القاعدة التاريخية 7%
--     بتتضاف بس لو أقدم عمولة مش مغطاة بأي قاعدة. وبتاخد نفس باقي إعدادات
--     أحدث قاعدة (ضرائب/مواد/انتقال/رسوم/خصومات) — التاريخ بيختلف في النسبة بس.
--     إضافة صف في جدول القواعد مش بتلمس أي عمولة موجودة: القواعد بتُقرأ
--     وقت الإنشاء، ومفيش أي trigger/دالة بتعيد الحساب. وده مُثبَت تحت بالمجموع.
-- =====================================================================
do $$
declare
  v_oldest  timestamptz;
  v_cover   int;
  v_from    timestamptz;
  v_to      timestamptz;
  v_cols    text := '';
  v_vals    text := '';
  v_typ     text;
  v_rate    text;
  v_sum1    numeric;
  v_sum2    numeric;
  rec       record;
begin
  if to_regclass('public.svc_commission_rules') is null or to_regclass('public.svc_commissions') is null then
    insert into _r values (10,'(أ) قاعدة 7%','تخطي','جدول القواعد أو العمولات مش موجود');
    return;
  end if;

  select min(c.created_at) into v_oldest from public.svc_commissions;
  if v_oldest is null then
    insert into _r values (10,'(أ) قاعدة 7%','تخطي','مفيش عمولات على الحي');
    return;
  end if;

  select count(*) into v_cover
    from public.svc_commission_rules r
   where r.effective_from <= v_oldest
     and (r.effective_to is null or r.effective_to > v_oldest);

  if v_cover > 0 then
    insert into _r values (10,'(أ) قاعدة 7%','موجودة',
      format('أقدم عمولة (%s) مغطاة بقاعدة بالفعل — مفيش إضافة', to_char(v_oldest,'YYYY-MM-DD HH24:MI')));
    return;
  end if;

  -- الفترة: من يوم قبل أقدم عمولة، لحد بداية أول قاعدة حالية
  v_from := date_trunc('day', v_oldest) - interval '1 day';
  select min(r.effective_from) into v_to from public.svc_commission_rules r where r.effective_from > v_from;
  if v_to is not null and v_to <= v_from then v_to := null; end if;

  select data_type into v_typ from information_schema.columns
   where table_schema='public' and table_name='svc_commission_rules' and column_name='rate';
  v_rate := case when v_typ in ('integer','bigint','smallint','numeric(2,0)') then '7' else '0.07' end;

  select coalesce(sum(c.amount),0) into v_sum1 from public.svc_commissions c;

  for rec in
    select column_name from information_schema.columns
     where table_schema='public' and table_name='svc_commission_rules'
       and column_name not in ('id','created_at','updated_at')
     order by ordinal_position
  loop
    if rec.column_name = 'rate' then
      v_cols := v_cols || ', rate';            v_vals := v_vals || ', ' || v_rate;
    elsif rec.column_name = 'is_active' then
      v_cols := v_cols || ', is_active';       v_vals := v_vals || ', true';
    elsif rec.column_name = 'effective_from' then
      v_cols := v_cols || ', effective_from';  v_vals := v_vals || ', ' || quote_literal(v_from::text);
    elsif rec.column_name = 'effective_to' then
      v_cols := v_cols || ', effective_to';
      v_vals := v_vals || ', ' || coalesce(quote_literal(v_to::text), 'null');
    else
      v_cols := v_cols || format(', %I', rec.column_name);
      v_vals := v_vals || format(', (select %I from public.svc_commission_rules order by effective_from desc nulls last limit 1)', rec.column_name);
    end if;
  end loop;

  execute format('insert into public.svc_commission_rules (%s) values (%s)',
                 ltrim(v_cols, ', '), ltrim(v_vals, ', '));

  select coalesce(sum(c.amount),0) into v_sum2 from public.svc_commissions c;

  insert into _r values (10,'(أ) قاعدة 7%','اتضافت',
    format('rate=%s · من %s · لـ %s · نوع العمود=%s', v_rate, v_from, coalesce(v_to::text,'مفتوح'), v_typ));
  insert into _r values (11,'(أ) قاعدة 7%','إثبات عدم إعادة الحساب',
    format('مجموع العمولات قبل=%s · بعد=%s · %s',
           v_sum1, v_sum2,
           case when v_sum1 = v_sum2 then 'متطابقين — القاعدة الجديدة ما غيّرتش أي صف موجود'
                else '⚠ اختلف! محتاج وقفة' end));
exception when others then
  insert into _r values (12,'(أ) قاعدة 7%','فشل','خطأ: ' || sqlerrm);
end $$;

-- =====================================================================
-- (ب) توسيع قيد الحالة ليشمل 'void'
--     بناستخرج قيم القيد الحالية ونضيف 'void' — مش بنغيّر معنى أي قيمة موجودة.
-- =====================================================================
do $$
declare
  v_con  text;
  v_def  text;
  v_lits text[];
  v_new  text;
begin
  select con.conname, pg_get_constraintdef(con.oid) into v_con, v_def
    from pg_constraint con
    join pg_class rel on rel.oid = con.conrelid
    join pg_namespace n on n.oid = rel.relnamespace
   where n.nspname='public' and rel.relname='svc_commissions' and con.contype='c'
     and pg_get_constraintdef(con.oid) ilike '%status%'
   order by (con.conname = 'svc_commissions_status_check') desc
   limit 1;

  if v_con is null then
    insert into _r values (20,'(ب) قيد الحالة','مفيش قيد','مفيش check على status — ملمستوش');
    return;
  end if;

  select array_agg(distinct m[1]) into v_lits from regexp_matches(v_def, '''([^'']+)''', 'g') m;
  if v_lits is null or array_length(v_lits,1) = 0 then
    insert into _r values (20,'(ب) قيد الحالة','مش قائمة قيم','القيد: ' || v_def);
    return;
  end if;

  if 'void' = any(v_lits) then
    insert into _r values (20,'(ب) قيد الحالة','موجود', 'void موجود بالفعل · ' || v_def);
    return;
  end if;

  v_new := 'CHECK (status = ANY (ARRAY[' ||
           array_to_string(array(select quote_literal(x) || '::text' from unnest(v_lits) x), ', ') ||
           ']))';

  execute format('alter table public.svc_commissions drop constraint %I', v_con);
  execute format('alter table public.svc_commissions add constraint %I %s', v_con, v_new);

  insert into _r values (20,'(ب) قيد الحالة','اتوسّع', format('كان: %s', v_def));
  insert into _r values (21,'(ب) قيد الحالة','بقى', v_new);
exception when others then
  insert into _r values (22,'(ب) قيد الحالة','فشل','خطأ: ' || sqlerrm);
end $$;

-- =====================================================================
-- (ج) svc_admin_commission_void — بنسخة 'void'
-- =====================================================================
create or replace function public.svc_admin_commission_void(
  p_commission uuid,
  p_reason     text
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_perm   text;
  v_before jsonb;
  v_after  jsonb;
  v_sets   text;
  v_status text;
  v_audit  boolean := false;
  rec      record;
begin
  -- الصلاحية بتتقرا من دالة الإعفاء نفسها (مصدر واحد للحقيقة)
  begin
    select substring(p.prosrc from 'svc_require_permission\(\s*''([^'']+)''') into v_perm
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname='public' and p.proname='svc_admin_commission_waive'
     limit 1;
  exception when others then v_perm := null;
  end;
  perform public.svc_require_permission(coalesce(v_perm, 'settings.write'));

  if p_reason is null or btrim(p_reason) = '' then
    return jsonb_build_object('ok', false, 'error', 'reason_required',
                              'message', 'لازم سبب مكتوب للإلغاء');
  end if;

  select to_jsonb(c), c.status into v_before, v_status
    from public.svc_commissions c where c.id = p_commission for update;

  if v_before is null then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;
  if v_status = 'void' then
    return jsonb_build_object('ok', false, 'error', 'already_void');
  end if;
  if v_status = 'collected' then
    return jsonb_build_object('ok', false, 'error', 'use_collection_reversal',
      'message', 'العمولة اتحصّلت — مسارها عكس التحصيل مش الإلغاء');
  end if;
  if v_status = 'settled' then
    return jsonb_build_object('ok', false, 'error', 'use_settlement_reversal',
      'message', 'العمولة اتسوّت — مسارها عكس التسوية مش الإلغاء');
  end if;
  if v_status <> 'pending' then
    return jsonb_build_object('ok', false, 'error', 'bad_status', 'status', v_status);
  end if;

  v_sets := 'status = ''void''';
  for rec in
    select column_name from information_schema.columns
     where table_schema='public' and table_name='svc_commissions'
       and column_name in ('void_reason','cancel_reason','reason','note')
     order by array_position(array['void_reason','cancel_reason','reason','note'], column_name)
     limit 1
  loop
    v_sets := v_sets || format(', %I = %L', rec.column_name, p_reason);
  end loop;

  execute format('update public.svc_commissions set %s where id = $1', v_sets) using p_commission;

  select to_jsonb(c) into v_after from public.svc_commissions c where c.id = p_commission;

  begin
    execute format('select public.svc_audit_write(%L, %L, %L, %L::jsonb)',
                   'commission_void','svc_commissions', p_commission,
                   jsonb_build_object('reason', p_reason, 'before', v_before, 'after', v_after)::text);
    v_audit := true;
  exception when others then
    begin
      execute format('select public.svc_audit_write(%L, %L, %L)',
                     'commission_void','svc_commissions', p_commission);
      v_audit := true;
    exception when others then
      v_audit := false;
    end;
  end;

  return jsonb_build_object('ok', true, 'commission_id', p_commission,
                            'status', 'void', 'audited', v_audit, 'reason', p_reason);
end $$;

insert into _r values (30,'(ج) الدالة','svc_admin_commission_void',
  'جاهزة: void-only للـpending · ترفض collected/settled وتقول المسار الصح');

-- =====================================================================
-- (د) تنظيف عمولات الاختبار: pending + شغلانة is_test فقط
-- =====================================================================
do $$
declare
  v_admin uuid;
  v_res   jsonb;
  v_n     int := 0;
  rec     record;
begin
  if to_regclass('public.svc_admins') is null then
    insert into _r values (40,'(د) التنظيف','تخطي','جدول الأدمن مش موجود');
    return;
  end if;

  select a.user_id into v_admin from public.svc_admins a order by a.created_at limit 1;
  if v_admin is null then
    insert into _r values (40,'(د) التنظيف','تخطي','مفيش أدمن في svc_admins');
    return;
  end if;
  perform set_config('request.jwt.claims', json_build_object('sub', v_admin)::text, true);

  for rec in
    select c.id, c.amount
      from public.svc_commissions c
      join public.svc_jobs j on j.id = c.job_id
     where c.status = 'pending' and j.is_test = true
     order by c.id
  loop
    v_res := public.svc_admin_commission_void(rec.id, 'تنظيف: عمولة على شغلانة تجريبية');
    if coalesce((v_res->>'ok')::boolean, false) then
      v_n := v_n + 1;
      insert into _r values (41,'(د) التنظيف','اتلغت',
        format('عمولة %s · مبلغ %s · %s', rec.id, rec.amount, v_res->>'status'));
    else
      insert into _r values (42,'(د) التنظيف','مترفضة',
        format('عمولة %s · %s', rec.id, v_res::text));
    end if;
  end loop;

  if v_n = 0 then
    insert into _r values (43,'(د) التنظيف','مفيش حاجة','مفيش عمولات pending على شغلانات تجريبية');
  end if;
exception when others then
  insert into _r values (44,'(د) التنظيف','فشل','خطأ: ' || sqlerrm);
end $$;

-- =====================================================================
-- (هـ) توزيع الحالات بعد التنظيف
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 50, '(هـ) الحالات', coalesce(c.status,'(null)'), format('عدد=%s · مجموع=%s', count(*), coalesce(sum(c.amount),0))
  from public.svc_commissions c
 group by c.status;

-- =====================================================================
-- (و) تصنيف الدوال/الفيوهات اللي بتجمّع حالات العمولات
--     whitelist  = بتعدّد الحالات المسموحة  → void مستثنى تلقائيًا (آمن)
--     blacklist  = بتستثني حالة أو أكتر (<> / NOT IN) → لازم تعرف void
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 60, '(و) دوال بتلمس العمولات', p.proname,
       case when p.prosrc ~* 'status\s*(<>|!=|not\s+in)' then 'BLACKLIST — محتاج يتشيّك'
            else 'whitelist/آمن' end ||
       ' · فيه ''void''؟ ' || case when p.prosrc ilike '%''void''%' then 'أيوه' else 'لأ' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prosrc ilike '%svc_commissions%'
 order by 1, 3;

insert into _r (ord, sec, item, detail)
select 61, '(و) فيوهات بتلمس العمولات', v.viewname,
       case when v.definition ~* 'status\s*(<>|!=|not\s+in)' then 'BLACKLIST — محتاج يتشيّك'
            else 'whitelist/آمن' end
  from pg_views v where v.schemaname='public' and v.definition ilike '%svc_commissions%';

-- =====================================================================
-- (ز) توقيع دالة التدقيق الحقيقي
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 70, '(ز) التدقيق', p.proname, format('(%s) → %s',
       pg_get_function_identity_arguments(p.oid), pg_get_function_result(p.oid))
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname ilike '%audit%';

-- =====================================================================
-- التقرير
-- =====================================================================
select sec, item, detail from _r order by ord, item;
