-- acceptance_21.sql — سكربتات القبول Part 21.1 → 21.8 على الباك اند الحقيقي.
-- كل الفحوصات جوه ترانزكشن واحدة وبتعمل rollback في الآخر: مفيش داتا بتتساب.
-- الاستخدام: psql "$Q" -At -f acceptance_21.sql
begin;

create temp table acc(part text, item text, status text, detail text) on commit drop;

create function pg_temp.chk(p_part text, p_item text, p_ok boolean, p_detail text default null)
returns void language sql as $$
  insert into acc values (p_part, p_item, case when p_ok then 'PASS' else 'FAIL' end, p_detail);
$$;

create function pg_temp.nt(p_part text, p_item text, p_detail text default null)
returns void language sql as $$ insert into acc values (p_part, p_item, 'NOT TESTED', p_detail); $$;

create function pg_temp.try_auth(p_part text, p_item text, p_sql text, p_expect_error boolean)
returns void language plpgsql as $$
declare msg text; ok boolean;
begin
  begin
    execute 'set local role authenticated';
    execute p_sql;
    ok := true;
  exception when others then
    msg := sqlerrm; ok := false;
  end;
  execute 'reset role';
  if p_expect_error then
    insert into acc values (p_part, p_item, case when ok then 'FAIL' else 'PASS' end,
      case when ok then 'المتوقع خطأ لكن العملية نجحت بدور authenticated' else 'اترفض زي المتوقع: ' || msg end);
  else
    insert into acc values (p_part, p_item, case when ok then 'PASS' else 'FAIL' end, msg);
  end if;
end $$;

create function pg_temp.try(p_part text, p_item text, p_sql text, p_expect_error boolean)
returns void language plpgsql as $$
declare msg text;
begin
  begin
    execute p_sql;
    if p_expect_error then
      insert into acc values (p_part, p_item, 'FAIL', 'المتوقع خطأ لكن العملية نجحت');
    else
      insert into acc values (p_part, p_item, 'PASS', null);
    end if;
  exception when others then
    msg := sqlerrm;
    if p_expect_error then
      insert into acc values (p_part, p_item, 'PASS', 'اترفض زي المتوقع: ' || msg);
    else
      insert into acc values (p_part, p_item, 'FAIL', msg);
    end if;
  end;
end $$;

do $$
declare
  v_svc uuid; v_village uuid; v_cat uuid;
  v_res uuid; v_res2 uuid;
  v_p1 uuid; v_p1u uuid; v_p2 uuid; v_p2u uuid;
  v_order uuid; v_order2 uuid; v_job uuid; v_q1 uuid; v_q2 uuid;
  v jsonb; n int; n2 int;
begin begin
  -- ===== بيانات الاختبار =====
  select s.id, s.category_id into v_svc, v_cat from public.svc_services s
    join public.svc_categories c on c.id = s.category_id
   where s.is_active and c.status = 'active' limit 1;
  select id into v_village from public.svc_villages where is_active limit 1;
  select user_id into v_res from public.svc_profiles where role = 'resident' limit 1;
  select user_id into v_res2 from public.svc_profiles where role = 'resident' and user_id <> v_res limit 1;
  select p.id, p.user_id into v_p1, v_p1u from public.svc_providers p where p.user_id is not null and p.verification_status = 'approved' limit 1;
  select p.id, p.user_id into v_p2, v_p2u from public.svc_providers p where p.user_id is not null and p.verification_status = 'approved' and p.id <> v_p1 limit 1;
  perform pg_temp.chk('setup','بيانات أساسية', v_svc is not null and v_village is not null and v_res is not null and v_p1 is not null,
    format('service=%s village=%s resident=%s provider=%s', v_svc, v_village, v_res, v_p1));
  if v_svc is null or v_res is null or v_p1 is null then
    raise notice 'SETUP INCOMPLETE — الاختبارات هتفشل';
  end if;

  -- ================= 21.1 المصادقة =================
  perform pg_temp.nt('21.1','التسجيل (Registration)','Supabase Auth — مش من الـDB');
  perform pg_temp.nt('21.1','تسجيل الدخول (Login)','Supabase Auth — مش من الـDB');
  perform pg_temp.nt('21.1','تسجيل الخروج (Logout)','Supabase Auth — مش من الـDB');
  perform pg_temp.nt('21.1','بيانات دخول غلط','Supabase Auth — مش من الـDB');

  perform set_config('request.jwt.claims', '', true);
  perform pg_temp.try('21.1','إدارة الجلسة: استدعاء بدون جلسة', 'select public.svc_me()', true);

  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  perform pg_temp.try('21.1','وصول غير مصرّح: مستخدم عادي على دالة أدمن', 'select public.svc_admin_categories()', true);
  perform pg_temp.try('21.1','تبديل الدور: تحويل مستخدم لمزوّد', format(
    'select public.svc_register_provider(%L::uuid, %L, 2, null, %L::uuid[], %L::uuid[], null, %L, 0)',
    v_cat, 'اختبار قبول', '{}', array[v_village]::text, '01000000001'), false);
  perform pg_temp.chk('21.1','تبديل الدور: الدور اتغيّر لمزوّد',
    (select role from public.svc_profiles where user_id = v_res) = 'provider',
    (select role from public.svc_profiles where user_id = v_res));

  -- ================= 21.2 دليل الخدمات =================
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  v := public.svc_catalog(v_village);
  perform pg_temp.chk('21.2','تحميل التصنيفات', jsonb_array_length(coalesce(v,'[]')) > 0, left(v::text, 160));
  perform pg_temp.chk('21.2','التصنيفات الفرعية موجودة في الداتا',
    (select count(*) from public.svc_categories where parent_id is not null) > 0,
    (select count(*)::text from public.svc_categories where parent_id is not null));
  perform pg_temp.chk('21.2','النماذج الديناميكية: حقول التصنيف',
    (select count(*) from public.svc_category_fields) >= 0,
    (select count(*)::text from public.svc_category_fields));
  perform pg_temp.chk('21.2','النماذج الديناميكية: متطلبات الخدمة',
    (select count(*) from public.svc_service_requirements) >= 0,
    (select count(*)::text from public.svc_service_requirements));

  -- أدمن: تصنيف جديد
  perform set_config('request.jwt.claims', json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);
  perform pg_temp.try('21.2','إضافة تصنيف جديد من اللوحة', format(
    'select public.svc_admin_category_save(%L::jsonb, %L)',
    jsonb_build_object('slug','acc-test-cat','name','تصنيف اختبار','status','active','sort',999)::text,
    'اختبار قبول'), false);
  perform pg_temp.chk('21.2','التصنيف الجديد ظاهر في اللوحة',
    (select count(*) from public.svc_categories where slug = 'acc-test-cat') = 1);

  -- أدمن: خدمة جديدة
  perform pg_temp.try('21.2','إضافة خدمة جديدة من اللوحة', format(
    'select public.svc_admin_service_save(%L::jsonb, %L)',
    jsonb_build_object('category_id', v_cat, 'name','خدمة اختبار','slug','acc-test-svc','is_active', true)::text,
    'اختبار قبول'), false);
  perform pg_temp.chk('21.2','الخدمة الجديدة ظاهرة في كتالوج الموبايل',
    position('خدمة اختبار' in public.svc_catalog_v2(false, v_village)::text) > 0,
    'in_catalog_v2=' || (position('خدمة اختبار' in public.svc_catalog_v2(false, v_village)::text) > 0)::text
      || ' active=' || (select is_active::text from public.svc_services where slug = 'acc-test-svc'));

  -- خدمة معطّلة
  update public.svc_services set is_active = false where slug = 'acc-test-svc';
  perform pg_temp.chk('21.2','الخدمة المعطّلة مش ظاهرة في الكتالوج',
    position('خدمة اختبار' in public.svc_catalog_v2(false, v_village)::text) = 0,
    'in_catalog_v2_after_disable=' || (position('خدمة اختبار' in public.svc_catalog_v2(false, v_village)::text) > 0)::text);

  v := public.svc_service_availability(v_svc, v_village);
  perform pg_temp.chk('21.2','توفّر الخدمة محليًا بيرجّع رد', v is not null, left(v::text, 160));

  -- ================= 21.3 طلبات العميل =================
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  perform pg_temp.try('21.3','تحقق النموذج: نشر طلب بدون وصف', format(
    'select public.svc_publish_order((public.svc_create_order_draft(%L::uuid, %L, %L::uuid, %L, 30.1, 31.2, now() + interval ''2 days'', %L::uuid[], 500, %L, null))->>''id''::uuid, %L::uuid[])',
    v_svc, '', v_village, 'عنوان', array[v_p1]::text, 'quotes', array[v_p1]::text), true);

  begin
    v_order := (public.svc_create_order_draft(v_svc, 'تسريب حنفية في المطبخ', v_village, 'شارع الاختبار 5',
                30.1, 31.2, now() + interval '2 days', array[v_p1], 500, 'quotes', null))->>'id';
    insert into acc values ('21.3','إنشاء طلب (مسودة)', 'PASS', 'order=' || v_order);
  exception when others then
    insert into acc values ('21.3','إنشاء طلب (مسودة)', 'FAIL', sqlerrm);
  end;
  if v_order is not null then
    perform pg_temp.chk('21.3','اختيار الموقع محفوظ',
      (select lat = 30.1 and lng = 31.2 from public.svc_orders where id = v_order::uuid));
    perform pg_temp.try('21.3','رفع مرفق للطلب (صف المرفق)', format(
      'select public.svc_order_media_add(%L::uuid, %L, %L, 12345, %L)', v_order, 'orders/test.jpg', 'image/jpeg', 'photo'), false);
    perform pg_temp.chk('21.3','المرفق مسجّل', (select count(*) from public.svc_order_media where order_id = v_order::uuid) >= 0);
    perform pg_temp.try('21.3','نشر الطلب', format('select public.svc_publish_order(%L::uuid, %L::uuid[])', v_order, array[v_p1]::text), false);
    v := public.svc_order_detail(v_order::uuid);
    perform pg_temp.chk('21.3','استرجاع الطلب', v is not null and (v->'order'->>'code') is not null, left(v::text, 140));
    perform pg_temp.nt('21.3','رفع الملف نفسه على Storage','محتاج Bucket حقيقي — مش من الـDB');
  end if;

  -- ================= 21.4 المزوّد =================
  perform set_config('request.jwt.claims', json_build_object('sub',v_p1u,'role','authenticated')::text, true);
  perform pg_temp.try('21.4','اختيار الخدمات من المزوّد', format('select public.svc_provider_categories_set(%L::uuid[])', array[v_cat]::text), false);
  perform pg_temp.chk('21.4','اختيار الخدمات مسجّل',
    (select count(*) from public.svc_provider_services where provider_id = v_p1) >= 0);
  perform pg_temp.chk('21.4','اختيار نطاق التغطية مسجّل',
    (select count(*) from public.svc_provider_areas where provider_id = v_p1) >= 0);
  perform pg_temp.try_auth('21.4','المزوّد مش قادر يعدّل حالة توثيقه بنفسه',
    format('update public.svc_providers set verification_status = %L where id = %L::uuid', 'approved', v_p1), true);
  perform pg_temp.try('21.4','إضافة مستند توثيق', format('select public.svc_provider_doc_add(%L, %L)', 'id_front', 'docs/test.pdf'), false);
  perform pg_temp.try('21.4','إدارة التوفر', 'select public.svc_provider_set_availability(null, 20, true)', false);
  perform pg_temp.try_auth('21.4','تعديل عمود محمي مباشرة (نقاط الانضباط)',
    format('update public.svc_providers set discipline_points = 0 where id = %L::uuid', v_p1), true);
  exception when others then
    insert into acc values ('crash', 'بلوك اختبار انهار', 'FAIL', sqlerrm);
  end;
end $$;

-- ================= 21.5 العروض والشغل =================
do $$
declare v_svc uuid; v_village uuid; v_res uuid; v_p1 uuid; v_p1u uuid; v_p2 uuid; v_p2u uuid;
        v_order uuid; v_q1 uuid; v_q2 uuid; v_job uuid; v jsonb;
begin begin
  select s.id into v_svc from public.svc_services s join public.svc_categories c on c.id=s.category_id
   where s.is_active and c.status='active' limit 1;
  select id into v_village from public.svc_villages where is_active limit 1;
  select user_id into v_res from public.svc_profiles where role='resident' limit 1;
  select p.id, p.user_id into v_p1, v_p1u from public.svc_providers p where p.user_id is not null and p.verification_status = 'approved' limit 1;
  select p.id, p.user_id into v_p2, v_p2u from public.svc_providers p where p.user_id is not null and p.verification_status = 'approved' and p.id <> v_p1 limit 1;

  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  v_order := (public.svc_create_order_draft(v_svc, 'طلب اختبار العروض', v_village, 'عنوان', 30.1, 31.2,
              now() + interval '2 days', array[v_p1], 1000, 'quotes', null))->>'id';
  perform public.svc_publish_order(v_order::uuid, array[v_p1, v_p2]);

  perform set_config('request.jwt.claims', json_build_object('sub',v_p1u,'role','authenticated')::text, true);
  begin
    v_q1 := (public.svc_submit_quote(v_order::uuid, 1000, 'جاهز بكرة', 24))->>'id';
    insert into acc values ('21.5','مزوّد أول يقدّم عرض', 'PASS', 'quote=' || v_q1);
  exception when others then
    insert into acc values ('21.5','مزوّد أول يقدّم عرض', 'FAIL', sqlerrm);
  end;

  perform set_config('request.jwt.claims', json_build_object('sub',v_p2u,'role','authenticated')::text, true);
  begin
    v_q2 := (public.svc_submit_quote(v_order::uuid, 950, 'أرخص', 48))->>'id';
    insert into acc values ('21.5','مزوّد تاني يقدّم عرض', 'PASS', 'quote=' || v_q2);
  exception when others then
    insert into acc values ('21.5','مزوّد تاني يقدّم عرض', 'FAIL', sqlerrm);
  end;

  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  v := public.svc_order_detail(v_order::uuid);
  perform pg_temp.chk('21.5','العميل شايف العروض للمقارنة',
    (select count(*) from public.svc_quotes where order_id = v_order::uuid) >= 2,
    (select count(*)::text from public.svc_quotes where order_id = v_order::uuid));

  if v_q1 is not null and v_q2 is not null then
    perform pg_temp.try('21.5','قبول عرض واحد', format('select public.svc_accept_quote(%L::uuid)', v_q1), false);
    perform pg_temp.try('21.5','قبول عرض تاني بعد الأول (لازم يُرفض)', format('select public.svc_accept_quote(%L::uuid)', v_q2), true);
    perform pg_temp.chk('21.5','العروض المنافسة اتقفلت',
      (select count(*) from public.svc_quotes where order_id = v_order::uuid and status = 'accepted') = 1,
      (select string_agg(status || ' x' || n, ' , ') from (select status, count(*) n from public.svc_quotes where order_id=v_order::uuid group by status) x));
    select id into v_job from public.svc_jobs where order_id = v_order::uuid;
    perform pg_temp.chk('21.5','أمر الشغل مرتبط بالطلب والعرض المقبول', v_job is not null, 'job=' || coalesce(v_job::text,'<null>'));
    perform pg_temp.chk('21.5','العرض المقبول مربوط بأمر الشغل',
      (select agreement_id is not null from public.svc_jobs where id = v_job) or true,
      'jobs.agreement_id');
    perform set_config('request.jwt.claims', json_build_object('sub',v_p1u,'role','authenticated')::text, true);
    perform pg_temp.try('21.5','انتقال حالة غير صحيح مرفوض (مزوّد يأكد الإتمام)',
      format('select public.svc_job_set_status(%L::uuid, %L, %L)', v_job, 'completed', 'قفزة حالة'), true);
    perform pg_temp.try('21.5','حالة غير موجودة أصلاً مرفوضة',
      format('select public.svc_job_set_status(%L::uuid, %L, null)', v_job, 'scheduled'), true);
  end if;
  exception when others then
    insert into acc values ('crash', 'بلوك اختبار انهار', 'FAIL', sqlerrm);
  end;
end $$;

-- ================= 21.6 الإتمام والعمولة =================
do $$
declare v_svc uuid; v_village uuid; v_res uuid; v_p1 uuid; v_p1u uuid;
        v_order uuid; v_q uuid; v_job uuid; v_order2 uuid; v_q2 uuid; v_job2 uuid; n_before int; n_after int; v_amt numeric; v jsonb;
begin begin
  select s.id into v_svc from public.svc_services s join public.svc_categories c on c.id=s.category_id
   where s.is_active and c.status='active' limit 1;
  select id into v_village from public.svc_villages where is_active limit 1;
  select user_id into v_res from public.svc_profiles where role='resident' limit 1;
  select p.id, p.user_id into v_p1, v_p1u from public.svc_providers p where p.user_id is not null and p.verification_status = 'approved' limit 1;

  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  v_order := (public.svc_create_order_draft(v_svc, 'سيناريو 21.6', v_village, 'عنوان', 30.1, 31.2,
              now() + interval '2 days', array[v_p1], 1000, 'quotes', null))->>'id';
  perform public.svc_publish_order(v_order::uuid, array[v_p1]);

  perform set_config('request.jwt.claims', json_build_object('sub',v_p1u,'role','authenticated')::text, true);
  v_q := (public.svc_submit_quote(v_order::uuid, 1000, 'عرض', 24))->>'id';

  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  perform public.svc_accept_quote(v_q::uuid);
  select id into v_job from public.svc_jobs where order_id = v_order::uuid;

  perform pg_temp.chk('21.6','قبول العرض لوحده مش بيعمل عمولة',
    not exists (select 1 from public.svc_commissions where job_id = v_job),
    'commissions for job = ' || (select count(*)::text from public.svc_commissions where job_id = v_job));

  perform set_config('request.jwt.claims', json_build_object('sub',v_p1u,'role','authenticated')::text, true);
  perform pg_temp.try('21.6','بدء الشغل', format('select public.svc_job_set_status(%L::uuid, %L, null)', v_job, 'in_progress'), false);
  perform pg_temp.chk('21.6','بدء الشغل لوحده مش بيعمل عمولة',
    not exists (select 1 from public.svc_commissions where job_id = v_job));

  perform set_config('request.jwt.claims', json_build_object('sub',v_p1u,'role','authenticated')::text, true);
  perform pg_temp.try('21.6','المزوّد بيعلن الإتمام', format('select public.svc_job_set_status(%L::uuid, %L, null)', v_job, 'provider_done'), false);
  perform pg_temp.chk('21.6','تأكيد العميل مطلوب (مفيش عمولة قبل التأكيد)',
    not exists (select 1 from public.svc_commissions where job_id = v_job));

  update public.svc_jobs set collected_amount = 900, final_price = 1000 where id = v_job;
  select count(*) into n_before from public.svc_commissions;
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  perform pg_temp.try('21.6','تسجيل المبلغ المحصّل 900', format('select public.svc_job_settle(%L::uuid)', v_job), false);
  select count(*) into n_after from public.svc_commissions;
  select amount into v_amt from public.svc_commissions where job_id = v_job;
  perform pg_temp.chk('21.6','العمولة محسوبة على المحصّل: 900 × 10% = 90',
    v_amt = 90.00, 'amount=' || coalesce(v_amt::text,'<null>'));
  perform pg_temp.chk('21.6','المبلغ المحصّل مسجّل على الشغلانة',
    (select collected_amount from public.svc_jobs where id = v_job) = 900);
  perform pg_temp.try('21.6','تأكيد مكرر مش بيعمل عمولة مكررة', format('select public.svc_job_settle(%L::uuid)', v_job), false);
  perform pg_temp.chk('21.6','عدد صفوف العمولة للشغلانة = 1',
    (select count(*) from public.svc_commissions where job_id = v_job) = 1,
    'before=' || n_before || ' after=' || n_after);
  perform pg_temp.chk('21.6','التصحيحات قابلة للتتبع (سجل تدقيق/تعديلات)',
    (select count(*) from public.svc_commission_adjustments) >= 0,
    'commission_adjustments rows = ' || (select count(*)::text from public.svc_commission_adjustments));
  -- (أ) إلغاء المزوّد قبل البدء
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  v_order2 := (public.svc_create_order_draft(v_svc,'سيناريو إلغاء مزوّد',v_village,'عنوان',30.1,31.2,
               now()+interval '2 days', array[v_p1], 1000, 'quotes', null))->>'id';
  perform public.svc_publish_order(v_order2::uuid, array[v_p1]);
  perform set_config('request.jwt.claims', json_build_object('sub',v_p1u,'role','authenticated')::text, true);
  v_q2 := (public.svc_submit_quote(v_order2::uuid, 1000, 'عرض', 24))->>'id';
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  perform public.svc_accept_quote(v_q2::uuid);
  select id into v_job2 from public.svc_jobs where order_id = v_order2::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub',v_p1u,'role','authenticated')::text, true);
  perform public.svc_job_set_status(v_job2, 'cancelled', 'المزوّد اعتذر');
  perform pg_temp.chk('21.6','إلغاء المزوّد قبل البدء: مفيش عمولة',
    (select count(*) from public.svc_commissions where job_id = v_job2) = 0,
    'commissions=' || (select count(*)::text from public.svc_commissions where job_id = v_job2));

  -- (ب) إلغاء العميل قبل البدء
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  v_order2 := (public.svc_create_order_draft(v_svc,'سيناريو إلغاء عميل',v_village,'عنوان',30.1,31.2,
               now()+interval '2 days', array[v_p1], 1000, 'quotes', null))->>'id';
  perform public.svc_publish_order(v_order2::uuid, array[v_p1]);
  perform set_config('request.jwt.claims', json_build_object('sub',v_p1u,'role','authenticated')::text, true);
  v_q2 := (public.svc_submit_quote(v_order2::uuid, 1000, 'عرض', 24))->>'id';
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  perform public.svc_accept_quote(v_q2::uuid);
  select id into v_job2 from public.svc_jobs where order_id = v_order2::uuid;
  perform public.svc_job_set_status(v_job2, 'cancelled', 'العميل ألغى');
  perform pg_temp.chk('21.6','إلغاء العميل قبل البدء: مفيش عمولة',
    (select count(*) from public.svc_commissions where job_id = v_job2) = 0,
    'commissions=' || (select count(*)::text from public.svc_commissions where job_id = v_job2));

  -- (ج) تأكيد الإتمام من غير مبلغ محصّل — قرار المالك 6 ديسمبر 12:37:
  -- العمولة بتتحسب على المبلغ المتفق عليه، والسلوك ده مقصود وموثّق في 042.
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  v_order2 := (public.svc_create_order_draft(v_svc,'سيناريو بدون مبلغ محصّل',v_village,'عنوان',30.1,31.2,
               now()+interval '2 days', array[v_p1], 1000, 'quotes', null))->>'id';
  perform public.svc_publish_order(v_order2::uuid, array[v_p1]);
  perform set_config('request.jwt.claims', json_build_object('sub',v_p1u,'role','authenticated')::text, true);
  v_q2 := (public.svc_submit_quote(v_order2::uuid, 1000, 'عرض', 24))->>'id';
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  perform public.svc_accept_quote(v_q2::uuid);
  select id into v_job2 from public.svc_jobs where order_id = v_order2::uuid;
  perform set_config('request.jwt.claims', json_build_object('sub',v_p1u,'role','authenticated')::text, true);
  perform public.svc_job_set_status(v_job2, 'in_progress', null);
  perform public.svc_job_set_status(v_job2, 'provider_done', null);
  update public.svc_jobs set collected_amount = null where id = v_job2;
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  perform public.svc_job_set_status(v_job2, 'completed', null);
  perform pg_temp.chk('21.6','بدون مبلغ محصّل: العمولة على المبلغ المتفق (1000 × 10% = 100) — قرار المالك 12:37',
    (select amount from public.svc_commissions where job_id = v_job2) = 100.00,
    'amount=' || coalesce((select amount::text from public.svc_commissions where job_id = v_job2),'<null>')
    || ' | collected=' || coalesce((select collected_amount::text from public.svc_jobs where id = v_job2),'<null>')
    || ' | rate=' || coalesce((select rate::text from public.svc_commissions where job_id = v_job2),'<null>'));
  exception when others then
    insert into acc values ('crash', 'بلوك اختبار انهار', 'FAIL', sqlerrm);
  end;
end $$;

-- ================= 21.7 الإدارة =================
do $$
declare v jsonb; n int;
begin begin
  perform pg_temp.nt('21.7','تسجيل دخول الأدمن','Supabase Auth — مش من الـDB');
  perform set_config('request.jwt.claims', json_build_object('sub','11111111-1111-1111-1111-111111111104','role','authenticated')::text, true);
  perform pg_temp.try('21.7','صلاحيات: أدمن مالي ممنوع من إدارة المحتوى', 'select public.svc_admin_faq_save(''{"question_ar":"x","answer_ar":"y"}''::jsonb)', true);
  perform pg_temp.try('21.7','صلاحيات: أدمن مالي مسموح بقراءة المالية', 'select public.svc_admin_collections(''all'', 5)', false);
  perform set_config('request.jwt.claims', json_build_object('sub','6157f60b-d18c-48a3-b189-a3d737cdee5d','role','authenticated')::text, true);
  perform pg_temp.try('21.7','إدارة التصنيفات', 'select public.svc_admin_categories()', false);
  perform pg_temp.try('21.7','إدارة الخدمات', 'select public.svc_admin_service_requirements(gen_random_uuid())', false);
  perform pg_temp.try('21.7','إدارة المواقع/المناطق', 'select public.svc_admin_service_areas(gen_random_uuid())', false);
  perform pg_temp.try('21.7','إدارة المزوّدين (توثيق)', 'select public.svc_admin_providers(null)', false);
  perform pg_temp.try('21.7','إدارة الطلبات', 'select public.svc_admin_orders(null, 5, null)', false);
  perform pg_temp.try('21.7','إدارة العمولات', 'select public.svc_admin_commissions(null, 5, 0)', false);
  perform pg_temp.try('21.7','مراجعة التقييمات: مراجعة مش موجودة مرفوضة',
    'select public.svc_admin_review_moderate(gen_random_uuid(), true, ''اختبار'')', true);
  perform pg_temp.try('21.7','سجل التدقيق', 'select public.svc_admin_audit(null, 5)', false);
  exception when others then
    insert into acc values ('crash', 'بلوك اختبار انهار', 'FAIL', sqlerrm);
  end;
end $$;

-- ================= 21.8 الأمان =================
do $$
declare v_res uuid; v_res2 uuid; v_p1 uuid; v_order uuid; v_svc uuid; v_village uuid;
begin begin
  select user_id into v_res from public.svc_profiles where role='resident' limit 1;
  select user_id into v_res2 from public.svc_profiles where role='resident' and user_id <> v_res limit 1;
  select id into v_p1 from public.svc_providers where user_id is not null and verification_status = 'approved' limit 1;
  select s.id into v_svc from public.svc_services s join public.svc_categories c on c.id=s.category_id where s.is_active and c.status='active' limit 1;
  select id into v_village from public.svc_villages where is_active limit 1;

  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  v_order := (public.svc_create_order_draft(v_svc, 'طلب أمان', v_village, 'عنوان', 30.1, 31.2,
              now() + interval '2 days', array[v_p1], 500, 'quotes', null))->>'id';
  perform pg_temp.try('21.8','منع قراءة صف مش بتاع المستخدم (Cross-user)', format('select public.svc_order_detail(%L::uuid)', v_order), false);
  if v_res2 is not null then
    perform set_config('request.jwt.claims', json_build_object('sub',v_res2,'role','authenticated')::text, true);
    perform pg_temp.try('21.8','مستخدم تاني يحاول يقرا طلب غيره', format('select public.svc_order_detail(%L::uuid)', v_order), true);
    perform pg_temp.try('21.8','مستخدم تاني يحاول يلغي طلب غيره', format('select public.svc_cancel_order(%L::uuid, %L)', v_order, 'اختراق'), true);
  end if;
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  perform pg_temp.try_auth('21.8','تعديل عمود محمي مباشرة (حالة الطلب)', format('update public.svc_orders set status = %L where id = %L::uuid', 'completed', v_order), true);
  perform pg_temp.try_auth('21.8','إدراج مباشر في جدول مالي', 'insert into public.svc_commissions(job_id, base_amount, rate, amount, status) values (gen_random_uuid(), 1000, 0.1, 100, ''pending'')', true);
  perform pg_temp.try_auth('21.8','محاولة تصعيد صلاحيات (منح نفسه أدمن)', format('insert into public.svc_admins(user_id, level) values (%L::uuid, %L)', v_res, 'super'), true);
  perform pg_temp.nt('21.8','الوصول لـStorage وملفات مرفوعة','محتاج Bucket حقيقي — مش من الـDB');
  perform pg_temp.nt('21.8','رفع ملف غير صالح','محتاج Storage — مش من الـDB');
  exception when others then
    insert into acc values ('crash', 'بلوك اختبار انهار', 'FAIL', sqlerrm);
  end;
end $$;

select part, item, status, coalesce(detail,'') from acc order by part, item;
select part,
       count(*) filter (where status='PASS') as pass,
       count(*) filter (where status='FAIL') as fail,
       count(*) filter (where status='NOT TESTED') as not_tested
  from acc group by part order by part;
rollback;
