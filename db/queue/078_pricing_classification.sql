-- 078_pricing_classification.sql
-- قرار محمد: تصنيف التسعير لكل خدمة في الكتالوج (160 قسم / 363 خدمة) بقاعدة واضحة،
-- وسعر ثابت بس لما يكون عندنا سعر حقيقي (svc_services.base_price) — ممنوع اختراع أرقام.
--
-- اللي بيعمله الملف:
--   1) جدول قواعد svc_pricing_rules + دالة تطبيع عربي + دالة تصنيف خدمة واحدة.
--   2) عمود svc_services.pricing_mode_source ('default' | 'rule' | 'manual') عشان تعديل محمد اليدوي ميتدهسش.
--   3) جدول svc_pricing_review (الخدمات اللي القاعدة مش حاسمة فيها).
--   4) دالة تطبيق (dry-run افتراضي = true).
--   5) دوال تقرير: svc_admin_pricing_report / svc_admin_pricing_review / svc_pricing_validate.
--   6) دالة تعديل يدوي من اللوحة: svc_admin_service_set_pricing.
--
-- مفيش أي دالة موجودة اتغيّر توقيعها أو شكل ردّها. كل اللي هنا إضافات.
-- كل التحديثات على svc_services بتحصل من خلال دالة SECURITY DEFINER بصلاحية catalog.write.

begin;

-- ---------------------------------------------------------------------------
-- 1) تطبيع النص العربي (عشان المطابقة متبقاش حساسة لهمزات/تاء مربوطة/تشكيل)
-- ---------------------------------------------------------------------------
create or replace function public.svc_pricing_norm(p text)
returns text
language sql
immutable
as $function$
  select btrim(regexp_replace(
           translate(coalesce(p, ''),
                     'أإآٱىةًٌٍَُِّْـ',
                     'اااايه'),
           '\s+', ' ', 'g'));
$function$;

comment on function public.svc_pricing_norm(text) is
  'تطبيع عربي للمطابقة: همزات→ا، ى→ي، ة→ه، حذف التشكيل والتطويل، ضغط المسافات.';

-- ---------------------------------------------------------------------------
-- 2) قواعد التصنيف
--    scope: service = على اسم الخدمة، category = على اسم القسم
--    mode:  fixed | negotiable | review  (review = القاعدة مش حاسمة → مراجعة بشرية)
--    priority: الأعلى بيكسب. عند التعادل، قاعدة الخدمة بتغلب قاعدة القسم.
-- ---------------------------------------------------------------------------
create table if not exists public.svc_pricing_rules (
  id uuid primary key default gen_random_uuid(),
  scope text not null,
  pattern text not null,          -- مخزّن مُطبَّع بـ svc_pricing_norm
  mode text not null,
  priority integer not null default 50,
  note text,
  is_active boolean not null default true,
  created_at timestamp with time zone not null default now()
);

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'svc_pricing_rules_scope_chk') then
    alter table public.svc_pricing_rules add constraint svc_pricing_rules_scope_chk check (scope in ('service','category'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'svc_pricing_rules_mode_chk') then
    alter table public.svc_pricing_rules add constraint svc_pricing_rules_mode_chk check (mode in ('fixed','negotiable','review'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'svc_pricing_rules_uk') then
    alter table public.svc_pricing_rules add constraint svc_pricing_rules_uk unique (scope, pattern);
  end if;
end $$;

alter table public.svc_pricing_rules enable row level security;

-- القواعد ثابتة في الكود؛ محمد بيقراها من اللوحة، والتعديل منها بيمرّ من دالة.
grant select on public.svc_pricing_rules to authenticated;

-- بذور القواعد: الأرقام والأولويات مقصودة — الأعلى بيكسب.
insert into public.svc_pricing_rules (scope, pattern, mode, priority, note) values
  -- ===== سعرها ثابت بطبيعتها =====
  ('service','توصيل','fixed',90,'توصيل/دليفري بسعر معلوم'),
  ('service','دليفري','fixed',90,'دليفري بسعر معلوم'),
  ('service','شحن','fixed',80,'شحن بسعر معلوم'),
  ('service','غسيل','fixed',90,'غسيل بالقطعة/الوزن'),
  ('service','مغسله','fixed',85,'مغسلة'),
  ('service','دراي كلين','fixed',90,'تنظيف جاف'),
  ('service','تنظيف جاف','fixed',90,'تنظيف جاف'),
  ('service','مكوى','fixed',80,'كي ملابس'),
  ('service','تذاكر','fixed',90,'تذاكر بسعر معلوم'),
  ('service','مشوار','fixed',85,'مشوار بسعر معلوم'),
  ('service','مشاوير','fixed',85,'مشاوير بسعر معلوم'),
  ('service','ليموزين','fixed',85,'ليموزين'),
  ('service','غيار زيت','fixed',85,'سعر الزيت معلوم'),
  ('service','تغيير زيت','fixed',85,'سعر الزيت معلوم'),
  ('service','بطاريه','fixed',70,'بطارية بسعر معلوم'),
  ('service','فورمات','fixed',80,'فورمات/سوفت وير'),
  ('service','صيانه موبايل','fixed',70,'إصلاح محدد'),
  ('service','اصلاح','fixed',60,'إصلاح محدد'),
  ('service','شاشه','fixed',55,'إصلاح شاشة (سعر القطعة معلوم)'),
  ('service','كوافير','fixed',70,'خدمة تجميل بسعر معلوم'),
  ('service','حلاقه','fixed',70,'حلاقة بسعر معلوم'),
  ('service','مكياج','fixed',70,'مكياج بسعر معلوم'),
  -- ===== بتتفاوت حسب الحالة =====
  ('service','سباكه','negotiable',90,'حسب الحالة وحجم الشغل'),
  ('service','سباك','negotiable',90,'حسب الحالة'),
  ('service','كهربا','negotiable',90,'حسب الحالة'),
  ('service','نجاره','negotiable',90,'حسب الحالة'),
  ('service','نجار','negotiable',90,'حسب الحالة'),
  ('service','حداده','negotiable',90,'حسب الحالة'),
  ('service','حداد','negotiable',90,'حسب الحالة'),
  ('service','محاره','negotiable',90,'حسب المساحة'),
  ('service','مباني','negotiable',90,'حسب المساحة'),
  ('service','بناء','negotiable',90,'حسب المساحة'),
  ('service','مقاولات','negotiable',90,'حسب المشروع'),
  ('service','مقاول','negotiable',90,'حسب المشروع'),
  ('service','دهانات','negotiable',90,'حسب المساحة'),
  ('service','دهان','negotiable',85,'حسب المساحة'),
  ('service','بلاط','negotiable',90,'حسب المساحة'),
  ('service','سيراميك','negotiable',85,'حسب المساحة'),
  ('service','رخام','negotiable',85,'حسب المساحة'),
  ('service','جبس','negotiable',85,'حسب المساحة'),
  ('service','اسقف','negotiable',80,'حسب المساحة'),
  ('service','عزل','negotiable',90,'حسب المساحة ونوع العزل'),
  ('service','ترميم','negotiable',90,'حسب الحالة'),
  ('service','تشطيب','negotiable',90,'حسب المشروع'),
  ('service','نقل عفش','negotiable',95,'حسب الحجم والمسافة'),
  ('service','فك وتركيب','negotiable',90,'حسب القطع'),
  ('service','ونش','negotiable',85,'حسب المسافة والحمل'),
  ('service','رفع اثاث','negotiable',85,'حسب الطابق والحجم'),
  ('service','الوميتال','negotiable',85,'حسب المقاس'),
  ('service','الومنيوم','negotiable',85,'حسب المقاس'),
  ('service','تصميم','negotiable',80,'حسب المشروع'),
  ('service','تطوير','negotiable',80,'حسب المشروع'),
  ('service','برمجه','negotiable',80,'حسب المشروع'),
  ('service','تسويق','negotiable',80,'حسب المشروع'),
  ('service','محتوى','negotiable',75,'حسب المشروع'),
  ('service','سوشيال','negotiable',75,'حسب المشروع'),
  -- ===== مش حاسمة → مراجعة بشرية =====
  ('service','تكييف','review',60,'تركيب/صيانة/شحن فريون — كل واحدة سعرها مختلف'),
  ('service','تكييفات','review',60,'تركيب/صيانة/شحن فريون'),
  ('service','صيانه','review',50,'صيانة إيه بالتحديد؟'),
  ('service','تركيب','review',45,'تركيب إيه؟'),
  ('service','تنظيف','review',50,'تنظيف بالمساحة ولا بالقطعة؟'),
  ('service','تصوير','review',50,'بالساعة ولا بالمناسبة؟'),
  ('service','فوتوغرافيا','review',50,'بالساعة ولا بالمناسبة؟'),
  ('service','دروس','review',50,'بالحصة ولا بالشهر؟'),
  ('service','كورس','review',50,'بالحصة ولا بالكورس كامل؟'),
  ('service','تسليك','review',55,'حسب الحالة'),
  ('service','نقل','review',50,'نقل عفش ولا نقل بضائع؟'),
  ('service','كاوتش','review',50,'إصلاح ولا استبدال؟'),
  ('service','غاز','review',50,'تعبئة أنبوبة ولا توصيل؟'),
  -- ===== قواعد على مستوى القسم (أضعف من قواعد الخدمة، بتمسك الخدمات اللي اسمها محايد) =====
  ('category','توصيل','fixed',40,'قسم توصيل'),
  ('category','دليفري','fixed',40,'قسم دليفري'),
  ('category','مغسله','fixed',40,'قسم مغسلة'),
  ('category','غسيل','fixed',40,'قسم غسيل'),
  ('category','تذاكر','fixed',40,'قسم تذاكر'),
  ('category','مشاوير','fixed',40,'قسم مشاوير'),
  ('category','سباكه','negotiable',40,'قسم سباكة'),
  ('category','كهربا','negotiable',40,'قسم كهرباء'),
  ('category','نجاره','negotiable',40,'قسم نجارة'),
  ('category','حداده','negotiable',40,'قسم حدادة'),
  ('category','مقاولات','negotiable',40,'قسم مقاولات'),
  ('category','بناء','negotiable',40,'قسم بناء'),
  ('category','تشطيبات','negotiable',40,'قسم تشطيبات'),
  ('category','دهانات','negotiable',40,'قسم دهانات'),
  ('category','نقل','negotiable',35,'قسم نقل'),
  ('category','صيانه','review',30,'قسم صيانة عام'),
  ('category','تصميم','negotiable',35,'قسم تصميم'),
  ('category','برمجه','negotiable',35,'قسم برمجة'),
  ('category','تسويق','negotiable',35,'قسم تسويق'),
  ('category','تعليم','review',30,'قسم تعليم'),
  ('category','صحه','review',30,'قسم صحة')
on conflict (scope, pattern) do nothing;

-- ---------------------------------------------------------------------------
-- 3) مصدر التصنيف على الخدمة (عشان تعديل محمد اليدوي يفضل)
-- ---------------------------------------------------------------------------
alter table public.svc_services add column if not exists pricing_mode_source text not null default 'default';

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'svc_services_pricing_mode_source_chk') then
    alter table public.svc_services add constraint svc_services_pricing_mode_source_chk
      check (pricing_mode_source in ('default','rule','manual'));
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- 4) جدول المراجعة البشرية
-- ---------------------------------------------------------------------------
create table if not exists public.svc_pricing_review (
  service_id uuid primary key,
  suggested_mode text,
  reason text,
  pattern text,
  resolved_at timestamp with time zone,
  resolved_by uuid,
  resolved_mode text,
  note text,
  created_at timestamp with time zone not null default now()
);

alter table public.svc_pricing_review enable row level security;
grant select on public.svc_pricing_review to authenticated;

-- ---------------------------------------------------------------------------
-- 5) تصنيف خدمة واحدة
--    بيرجّع {mode, confident, pattern, scope}
--    mode هنا دايمًا fixed أو negotiable — 'review' بترجع negotiable و confident=false
-- ---------------------------------------------------------------------------
create or replace function public.svc_classify_pricing(p_name text, p_category text default null)
returns jsonb
language sql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
  with cand as (
    select r.mode, r.pattern, r.priority, 1 as lvl
      from public.svc_pricing_rules r
     where r.is_active and r.scope = 'service'
       and public.svc_pricing_norm(p_name) like '%' || r.pattern || '%'
    union all
    select r.mode, r.pattern, r.priority, 2 as lvl
      from public.svc_pricing_rules r
     where r.is_active and r.scope = 'category' and p_category is not null
       and public.svc_pricing_norm(p_category) like '%' || r.pattern || '%'
  ), best as (
    select * from cand order by priority desc, lvl asc, length(pattern) desc limit 1
  )
  select jsonb_build_object(
    'mode',      case when (select mode from best) = 'fixed' then 'fixed' else 'negotiable' end,
    'confident', coalesce((select mode from best) in ('fixed','negotiable'), false),
    'pattern',   (select pattern from best),
    'rule_mode', (select mode from best)
  );
$function$;

-- ---------------------------------------------------------------------------
-- 6) تطبيق التصنيف على الكتالوج
--    p_dry_run = true (الافتراضي) → مفيش أي تعديل على svc_services، بس تقرير.
--    الخدمات is_test=true بتتخطى (بيانات تجريبية مش بتاخد إعداد إنتاج).
--    الخدمات pricing_mode_source='manual' مش بتتدهس إلا لو p_overwrite_manual = true.
--    قاعدة الأمان: مفيش خدمة fixed من غير base_price — لو القاعدة قالت fixed والسعر
--    مش موجود، بترجع negotiable وبتتحوّل للمراجعة البشرية.
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_pricing_classify_apply(
  p_dry_run boolean default true,
  p_overwrite_manual boolean default false,
  p_sample integer default 50
)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  r record;
  v jsonb;
  v_mode text;
  v_total int := 0; v_fixed int := 0; v_neg int := 0;
  v_changed int := 0; v_review int := 0; v_skipped_manual int := 0;
  v_fixed_without_price int := 0;
  v_review_items jsonb := '[]'::jsonb;
  v_changes jsonb := '[]'::jsonb;
begin
  perform public.svc_require_permission('catalog.write');

  -- المراجعة بتتبني من الأول كل مرة (بنمسح غير المحلولة بس، عشان اللي محمد حلّه ميتلغي)
  delete from public.svc_pricing_review where resolved_at is null;

  for r in
    select s.id, s.name_ar, s.base_price, s.pricing_mode, s.pricing_mode_source,
           c.name_ar as cat_name
      from public.svc_services s
      left join public.svc_categories c on c.id = s.category_id
     where s.is_active and s.is_test = false
     order by c.name_ar, s.name_ar
  loop
    v_total := v_total + 1;
    v := public.svc_classify_pricing(r.name_ar, r.cat_name);
    v_mode := v->>'mode';

    -- قاعدة الأمان: fixed لازم يكون له سعر حقيقي
    if v_mode = 'fixed' and r.base_price is null then
      v_fixed_without_price := v_fixed_without_price + 1;
      v_review := v_review + 1;
      insert into public.svc_pricing_review(service_id, suggested_mode, reason, pattern)
      values (r.id, 'fixed', 'القاعدة قالت سعر ثابت بس مفيش سعر حقيقي في base_price — محتاج سعر أو تأكيد إنها negotiable', v->>'pattern')
      on conflict (service_id) do update set suggested_mode = excluded.suggested_mode, reason = excluded.reason, pattern = excluded.pattern;
      if jsonb_array_length(v_review_items) < p_sample then
        v_review_items := v_review_items || jsonb_build_object('service_id', r.id, 'name', r.name_ar, 'category', r.cat_name, 'reason', 'fixed بلا سعر');
      end if;
      v_mode := 'negotiable';
    elsif (v->>'confident')::boolean = false then
      v_review := v_review + 1;
      insert into public.svc_pricing_review(service_id, suggested_mode, reason, pattern)
      values (r.id, v_mode, 'القاعدة مش حاسمة في الخدمة دي', v->>'pattern')
      on conflict (service_id) do update set suggested_mode = excluded.suggested_mode, reason = excluded.reason, pattern = excluded.pattern;
      if jsonb_array_length(v_review_items) < p_sample then
        v_review_items := v_review_items || jsonb_build_object('service_id', r.id, 'name', r.name_ar, 'category', r.cat_name, 'reason', 'قاعدة غير حاسمة');
      end if;
    end if;

    if v_mode = 'fixed' then v_fixed := v_fixed + 1; else v_neg := v_neg + 1; end if;

    if r.pricing_mode_source = 'manual' and not p_overwrite_manual then
      v_skipped_manual := v_skipped_manual + 1;
      continue;
    end if;

    if r.pricing_mode is distinct from v_mode then
      v_changed := v_changed + 1;
      if jsonb_array_length(v_changes) < p_sample then
        v_changes := v_changes || jsonb_build_object('service_id', r.id, 'name', r.name_ar, 'category', r.cat_name, 'from', r.pricing_mode, 'to', v_mode);
      end if;
      if not p_dry_run then
        update public.svc_services
           set pricing_mode = v_mode, pricing_mode_source = 'rule'
         where id = r.id;
      end if;
    elsif not p_dry_run and r.pricing_mode_source = 'default' then
      update public.svc_services set pricing_mode_source = 'rule' where id = r.id;
    end if;
  end loop;

  if not p_dry_run then
    perform public.svc_audit_write('pricing_classify', 'svc_services', null, null,
      jsonb_build_object('total', v_total, 'fixed', v_fixed, 'negotiable', v_neg,
                         'changed', v_changed, 'review', v_review,
                         'fixed_without_price', v_fixed_without_price),
      case when p_overwrite_manual then 'overwrite_manual=true' else null end);
  end if;

  return jsonb_build_object(
    'ok', true,
    'dry_run', p_dry_run,
    'total', v_total,
    'fixed', v_fixed,
    'negotiable', v_neg,
    'changed', v_changed,
    'needs_review', v_review,
    'fixed_without_price', v_fixed_without_price,
    'skipped_manual', v_skipped_manual,
    'changes_sample', v_changes,
    'review_sample', v_review_items
  );
end $function$;

-- ---------------------------------------------------------------------------
-- 7) تقرير: جدول الأقسام
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_pricing_report()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  perform public.svc_require_permission('catalog.read');
  return coalesce((select jsonb_agg(t order by t.category nulls last, t.services desc) from (
    select c.id as category_id,
           coalesce(c.name_ar, '(بدون قسم)') as category,
           count(*) as services,
           count(*) filter (where s.pricing_mode = 'fixed') as fixed,
           count(*) filter (where s.pricing_mode = 'negotiable') as negotiable,
           count(*) filter (where s.pricing_mode = 'fixed' and s.base_price is null) as fixed_without_price,
           count(*) filter (where r.service_id is not null) as needs_review,
           count(*) filter (where s.pricing_mode_source = 'manual') as manual
      from public.svc_services s
      left join public.svc_categories c on c.id = s.category_id
      left join public.svc_pricing_review r on r.service_id = s.id and r.resolved_at is null
     where s.is_active and s.is_test = false
     group by c.id, c.name_ar) t), '[]'::jsonb);
end $function$;

-- ---------------------------------------------------------------------------
-- 8) قائمة المراجعة البشرية
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_pricing_review(p_limit integer default 200)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
begin
  perform public.svc_require_permission('catalog.read');
  return coalesce((select jsonb_agg(t order by t.category nulls last, t.name) from (
    select r.service_id, s.name_ar as name, c.name_ar as category,
           s.pricing_mode as current_mode, s.base_price,
           r.suggested_mode, r.reason, r.pattern, r.created_at
      from public.svc_pricing_review r
      join public.svc_services s on s.id = r.service_id
      left join public.svc_categories c on c.id = s.category_id
     where r.resolved_at is null
     order by c.name_ar nulls last, s.name_ar
     limit coalesce(p_limit, 200)) t), '[]'::jsonb);
end $function$;

-- ---------------------------------------------------------------------------
-- 9) التحقق: مفيش fixed من غير سعر، ومفيش سعر على negotiable
--    ملاحظة مهمة: قاعدة «مفيش سعر على negotiable» مش بنمسح بيها بيانات حقيقية —
--    base_price بيفضل في الجدول، وبيتخفي من الردود لأن 070 بيرجّع pricing_mode
--    والعميل بيقرأ السعر من pricing_mode فقط. التقرير بيعدّها كتحذير.
-- ---------------------------------------------------------------------------
create or replace function public.svc_pricing_validate()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_fixed_no_price int;
  v_neg_with_price int;
  v_total int;
begin
  perform public.svc_require_permission('catalog.read');
  select count(*) into v_total from public.svc_services where is_active and is_test = false;
  select count(*) into v_fixed_no_price from public.svc_services where is_active and is_test = false and pricing_mode = 'fixed' and base_price is null;
  select count(*) into v_neg_with_price from public.svc_services where is_active and is_test = false and pricing_mode = 'negotiable' and base_price is not null;
  return jsonb_build_object(
    'ok', v_fixed_no_price = 0,
    'total', v_total,
    'fixed_without_price', v_fixed_no_price,
    'negotiable_with_price_hidden', v_neg_with_price,
    'note', 'negotiable_with_price_hidden مش خطأ: السعر الحقيقي محفوظ ومش بيتعرض في الردود.'
  );
end $function$;

-- ---------------------------------------------------------------------------
-- 10) تعديل يدوي من اللوحة (بيحفظ المصدر manual فميتدهسش في التصنيف الجاي)
-- ---------------------------------------------------------------------------
create or replace function public.svc_admin_service_set_pricing(
  p_service uuid,
  p_mode text,
  p_base_price numeric default null,
  p_clear_price boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_before jsonb;
  v_name text;
  v_price numeric;
begin
  perform public.svc_require_permission('catalog.write');
  if p_mode not in ('fixed','negotiable') then
    raise exception 'وضع التسعير لازم يكون fixed أو negotiable';
  end if;
  if p_mode = 'fixed' and p_clear_price then
    raise exception 'مينفعش تمسح السعر وتخلي الخدمة fixed';
  end if;

  select jsonb_build_object('pricing_mode', s.pricing_mode, 'base_price', s.base_price), s.name_ar
    into v_before, v_name
    from public.svc_services s where s.id = p_service;
  if v_before is null then
    return jsonb_build_object('ok', false, 'error', 'service_not_found');
  end if;

  -- بنحسب السعر النهائي قبل أي تعديل عشان الرفض يحصل قبل الكتابة
  select case when p_clear_price then null
              when p_base_price is not null then p_base_price
              else s.base_price end
    into v_price
    from public.svc_services s where s.id = p_service;

  if p_mode = 'fixed' and v_price is null then
    raise exception 'الخدمة % مش هتتحول fixed من غير سعر — حدّد السعر الأول', coalesce(v_name, p_service::text);
  end if;

  update public.svc_services
     set pricing_mode = p_mode,
         pricing_mode_source = 'manual',
         base_price = v_price
   where id = p_service;

  update public.svc_pricing_review
     set resolved_at = now(), resolved_by = auth.uid(), resolved_mode = p_mode
   where service_id = p_service and resolved_at is null;

  perform public.svc_audit_write('pricing_set', 'svc_services', p_service::text, v_before,
    (select jsonb_build_object('pricing_mode', s.pricing_mode, 'base_price', s.base_price) from public.svc_services s where s.id = p_service),
    null);

  return (select jsonb_build_object('ok', true, 'service_id', s.id, 'name', s.name_ar,
                                    'pricing_mode', s.pricing_mode, 'base_price', s.base_price)
            from public.svc_services s where s.id = p_service);
end $function$;

grant execute on function public.svc_classify_pricing(text, text) to authenticated;
grant execute on function public.svc_admin_pricing_classify_apply(boolean, boolean, integer) to authenticated;
grant execute on function public.svc_admin_pricing_report() to authenticated;
grant execute on function public.svc_admin_pricing_review(integer) to authenticated;
grant execute on function public.svc_pricing_validate() to authenticated;
grant execute on function public.svc_admin_service_set_pricing(uuid, text, numeric, boolean) to authenticated;

commit;
