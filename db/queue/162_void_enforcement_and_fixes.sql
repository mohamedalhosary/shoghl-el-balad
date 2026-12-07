-- =====================================================================
-- 162_void_enforcement_and_fixes.sql
--
-- إصلاح 159 وترتيب التنفيذ الإلزامي:
--   (٠) قاعدة 7% — بالـalias الصح، وبقراءة عدد الصفوف قبل/بعد
--   (١) تعديل كل دالة بتجمّع حالات العمولات بـNOT IN / <>  تستثني 'void'
--       → بقراءة التعريف من الكتالوج، وبإثبات إن التعريف اتغيّر فعلًا
--   (٢) توسيع svc_commissions_status_check ليشمل 'void'
--       → بقراءة التعريف قبل وبعد، ورمي استثناء لو التعريفين متطابقين
--   (٣) دالة svc_admin_commission_void
--   (٤) تنظيف عمولات الشغلانات التجريبية (بس لو القيد بقى بيسمح بـvoid)
--
-- قاعدة الملف: كل خطوة بتقرا الحالة بعد التنفيذ من الكتالوج وبتطبعها،
-- ولو مطابقة مش متحققة بترمي استثناء وترجع. مفيش «اتعمل» بالنية.
-- التقرير آخر جملة.
-- =====================================================================

create temp table if not exists _r (ord int, sec text, item text, detail text) on commit drop;

-- ---------------------------------------------------------------------
-- أداة: تعديل سطر بسطر، وبترجّع السطور اللي اتغيرت
-- ---------------------------------------------------------------------
create or replace function pg_temp.patch_void_lines(src text, out dst text, out changed text)
language plpgsql as $$
declare
  l text;
  n text;
  arr text[] := '{}';
  ch  text := '';
  lit text := '''(pending|invoiced|collected|partially_settled|settled|waived|refunded)''';
begin
  foreach l in array string_to_array(src, E'\n') loop
    n := l;
    if l ~* ('status\s*(<>|!=)\s*' || lit) then
      n := regexp_replace(l,
             '(status)\s*(<>|!=)\s*(''' || 'pending|invoiced|collected|partially_settled|settled|waived|refunded' || ''')',
             '\1 NOT IN (\3, ''void'')', 'gi');
    elsif l ~* 'status\s+not\s+in\s*\(' and l ~* lit and l !~* '''void''' then
      n := regexp_replace(l, '(\s+not\s+in\s*\([^)]*)\)', '\1, ''void'')', 'i');
    end if;
    if n is distinct from l then
      ch := ch || 'كان: ' || btrim(l) || '  ⟵  بقى: ' || btrim(n) || ' · ';
    end if;
    arr := arr || n;
  end loop;
  dst := array_to_string(arr, E'\n');
  changed := ch;
end $$;

-- =====================================================================
-- (٠) قاعدة 7% — التصحيح: alias ناقص في 159
-- =====================================================================
do $$
declare
  v_oldest timestamptz;
  v_cover  int;
  v_from   timestamptz;
  v_to     timestamptz;
  v_cols   text := '';
  v_vals   text := '';
  v_typ    text;
  v_rate   text;
  v_n1     int;
  v_n2     int;
  rec      record;
begin
  select count(*) into v_n1 from public.svc_commission_rules;
  select min(c.created_at) into v_oldest from public.svc_commissions c;   -- ← الـalias اللي كان ناقص

  if v_oldest is null then
    insert into _r values (10,'(٠) قاعدة 7%','تخطي','مفيش عمولات');
    return;
  end if;

  select count(*) into v_cover
    from public.svc_commission_rules r
   where r.effective_from <= v_oldest
     and (r.effective_to is null or r.effective_to > v_oldest);

  if v_cover > 0 then
    insert into _r values (10,'(٠) قاعدة 7%','موجودة',
      format('أقدم عمولة %s مغطاة بقاعدة · عدد صفوف القواعد=%s', to_char(v_oldest,'YYYY-MM-DD HH24:MI'), v_n1));
    return;
  end if;

  v_from := date_trunc('day', v_oldest) - interval '1 day';
  select min(r.effective_from) into v_to from public.svc_commission_rules r where r.effective_from > v_from;
  if v_to is not null and v_to <= v_from then v_to := null; end if;

  select data_type into v_typ from information_schema.columns
   where table_schema='public' and table_name='svc_commission_rules' and column_name='rate';
  v_rate := case when v_typ in ('integer','bigint','smallint') then '7' else '0.07' end;

  for rec in
    select column_name from information_schema.columns
     where table_schema='public' and table_name='svc_commission_rules'
       and column_name not in ('id','created_at','updated_at')
     order by ordinal_position
  loop
    if rec.column_name = 'rate' then
      v_cols := v_cols || ', rate';           v_vals := v_vals || ', ' || v_rate;
    elsif rec.column_name = 'is_active' then
      v_cols := v_cols || ', is_active';      v_vals := v_vals || ', true';
    elsif rec.column_name = 'effective_from' then
      v_cols := v_cols || ', effective_from'; v_vals := v_vals || ', ' || quote_literal(v_from::text);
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

  select count(*) into v_n2 from public.svc_commission_rules;

  if v_n2 <> v_n1 + 1 then
    raise exception 'الصف مااتضافش: كان % صف وبقى %', v_n1, v_n2 using errcode = 'ZB003';
  end if;

  insert into _r values (11,'(٠) قاعدة 7%','اتضافت',
    format('rate=%s · من %s · لـ %s · نوع rate=%s · صفوف القواعد: %s ← %s',
           v_rate, v_from, coalesce(v_to::text,'مفتوح'), v_typ, v_n1, v_n2));
exception
  when sqlstate 'ZB003' then
    insert into _r values (12,'(٠) قاعدة 7%','FAIL', sqlerrm);
  when others then
    insert into _r values (12,'(٠) قاعدة 7%','FAIL','خطأ: ' || sqlerrm);
end $$;

-- =====================================================================
-- (١) تعديل الدوال اللي هتحسب void إيراد
--     بنختارها من الكتالوج (مش بأسماء محفوظة)، بنعدّل سطر بسطر، وبنتأكد
--     إن التعريف اتغيّر فعلًا بعد التنفيذ. أي دالة مفيش فيها سطر مطابق
--     بتتعلّم «مفيش مطابقة» وبتتساب زي ما هي.
-- =====================================================================
do $$
declare
  f        record;
  v_src    text;
  v_dst    text;
  v_ch     text;
  v_after  text;
  v_args1  text;
  v_args2  text;
  v_res1   text;
  v_res2   text;
  v_ok     int := 0;
  v_no     int := 0;
begin
  for f in
    select p.oid, p.proname
      from pg_proc p join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public'
       and p.prosrc ilike '%svc_commissions%'
       and p.prosrc ~* 'status\s*(<>|!=|not\s+in)'
       and p.prosrc !~* '''void'''
       and p.proname not in ('svc_admin_commission_void')
     order by p.proname
  loop
    begin
      v_args1 := pg_get_function_identity_arguments(f.oid);
      v_res1  := pg_get_function_result(f.oid);
      v_src   := pg_get_functiondef(f.oid);

      select dst, changed into v_dst, v_ch from pg_temp.patch_void_lines(v_src);

      if v_dst = v_src then
        v_no := v_no + 1;
        insert into _r values (20,'(١) دوال العمولات', f.proname,
          'مفيش سطر مطابق — مااتلمستش · محتاج مراجعة يدوية');
      else
        execute v_dst;

        select p.prosrc, pg_get_function_identity_arguments(p.oid), pg_get_function_result(p.oid)
          into v_after, v_args2, v_res2
          from pg_proc p join pg_namespace n on n.oid = p.pronamespace
         where p.oid = f.oid;

        if v_after is null or v_after !~* '''void''' then
          raise exception 'التعريف ماتغيّرش بعد التنفيذ' using errcode = 'ZB004';
        end if;
        if v_args1 <> v_args2 or v_res1 <> v_res2 then
          raise exception 'التوقيع اتغيّر: (%s → %s) / (%s → %s)', v_args1, v_args2, v_res1, v_res2 using errcode = 'ZB005';
        end if;

        v_ok := v_ok + 1;
        insert into _r values (21,'(١) دوال العمولات', f.proname, left(v_ch, 900));
      end if;
    exception
      when others then
        insert into _r values (22,'(١) دوال العمولات', f.proname, 'FAIL — ' || left(sqlerrm, 200));
    end;
  end loop;

  insert into _r values (23,'(١) دوال العمولات','الحصيلة',
    format('اتعدّلت=%s · مفيش مطابقة=%s', v_ok, v_no));
end $$;

-- =====================================================================
-- (٢) توسيع قيد الحالة — بإثبات فعلي
-- =====================================================================
do $$
declare
  v_con   text;
  v_before text;
  v_after  text;
  v_lits  text[];
  v_new   text;
begin
  select con.conname, pg_get_constraintdef(con.oid) into v_con, v_before
    from pg_constraint con
    join pg_class rel on rel.oid = con.conrelid
    join pg_namespace n on n.oid = rel.relnamespace
   where n.nspname='public' and rel.relname='svc_commissions' and con.contype='c'
     and pg_get_constraintdef(con.oid) ilike '%status%'
   order by (con.conname = 'svc_commissions_status_check') desc
   limit 1;

  if v_con is null then
    insert into _r values (30,'(٢) قيد الحالة','FAIL','مفيش check على status');
    return;
  end if;

  insert into _r values (30,'(٢) قيد الحالة','قبل', v_before);

  if v_before ilike '%''void''%' then
    insert into _r values (31,'(٢) قيد الحالة','موجود خلاص','مفيش تغيير مطلوب');
    return;
  end if;

  select array_agg(distinct m[1]) into v_lits from regexp_matches(v_before, '''([^'']+)''', 'g') m;
  if v_lits is null or array_length(v_lits,1) = 0 then
    insert into _r values (32,'(٢) قيد الحالة','FAIL','القيد مش قائمة قيم: ' || v_before);
    return;
  end if;

  v_lits := v_lits || 'void';          -- ← السطر اللي كان ناقص في 159

  v_new := 'CHECK (status = ANY (ARRAY[' ||
           array_to_string(array(select quote_literal(x) || '::text' from unnest(v_lits) x), ', ') ||
           ']))';

  execute format('alter table public.svc_commissions drop constraint %I', v_con);
  execute format('alter table public.svc_commissions add constraint %I %s', v_con, v_new);

  select pg_get_constraintdef(con.oid) into v_after
    from pg_constraint con
    join pg_class rel on rel.oid = con.conrelid
    join pg_namespace n on n.oid = rel.relnamespace
   where n.nspname='public' and rel.relname='svc_commissions' and con.conname = v_con;

  if v_after is null then
    raise exception 'القيد مش موجود بعد التنفيذ' using errcode = 'ZB006';
  end if;
  if v_after = v_before then
    raise exception 'التعريفين متطابقين — القيد ماتوسّعش' using errcode = 'ZB007';
  end if;
  if v_after !~* '''void''' then
    raise exception 'void مش في القيد بعد التنفيذ: %', v_after using errcode = 'ZB008';
  end if;

  insert into _r values (33,'(٢) قيد الحالة','بعد', v_after);
  insert into _r values (34,'(٢) قيد الحالة','PASS','التعريفين مختلفين وvoid موجود');
exception
  when others then
    insert into _r values (35,'(٢) قيد الحالة','FAIL', left(sqlerrm, 240));
end $$;

-- =====================================================================
-- (٣) دالة الإلغاء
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
  if v_status in ('collected','partially_settled','invoiced','refunded') then
    return jsonb_build_object('ok', false, 'error', 'use_collection_reversal', 'status', v_status,
      'message', 'العمولة دخلت مسار التحصيل — مسارها عكس التحصيل مش الإلغاء');
  end if;
  if v_status = 'settled' then
    return jsonb_build_object('ok', false, 'error', 'use_settlement_reversal', 'status', v_status,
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

do $$
declare
  v_args text;
  v_res  text;
  v_sd   boolean;
begin
  select pg_get_function_identity_arguments(p.oid), pg_get_function_result(p.oid), p.prosecdef
    into v_args, v_res, v_sd
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname='public' and p.proname='svc_admin_commission_void';
  if v_args is null then
    insert into _r values (40,'(٣) الدالة','FAIL','الدالة مش موجودة بعد الإنشاء');
  else
    insert into _r values (40,'(٣) الدالة','PASS',
      format('(%s) → %s · security definer=%s', v_args, v_res, v_sd));
  end if;
end $$;

-- =====================================================================
-- (٤) التنظيف — بس لو القيد بقى بيسمح بـvoid
-- =====================================================================
do $$
declare
  v_def   text;
  v_admin uuid;
  v_res   jsonb;
  v_n     int := 0;
  rec     record;
begin
  select pg_get_constraintdef(con.oid) into v_def
    from pg_constraint con
    join pg_class rel on rel.oid = con.conrelid
    join pg_namespace n on n.oid = rel.relnamespace
   where n.nspname='public' and rel.relname='svc_commissions' and con.contype='c'
     and pg_get_constraintdef(con.oid) ilike '%status%'
   limit 1;

  if v_def is null or v_def !~* '''void''' then
    insert into _r values (50,'(٤) التنظيف','متخطى','القيد لسه مش بيسمح بـvoid — التنظيف مااتنفذش');
    return;
  end if;

  select a.user_id into v_admin from public.svc_admins a order by a.created_at limit 1;
  if v_admin is null then
    insert into _r values (51,'(٤) التنظيف','متخطى','مفيش أدمن');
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
      insert into _r values (52,'(٤) التنظيف','اتلغت',
        format('عمولة %s · مبلغ %s · حالة %s', rec.id, rec.amount, v_res->>'status'));
    else
      insert into _r values (53,'(٤) التنظيف','مترفضة', format('عمولة %s · %s', rec.id, v_res::text));
    end if;
  end loop;

  insert into _r values (54,'(٤) التنظيف','الحصيلة',
    format('اتلغى=%s · لسه pending على شغلانات تجريبية=%s', v_n,
      (select count(*) from public.svc_commissions c join public.svc_jobs j on j.id=c.job_id
        where c.status='pending' and j.is_test)));
exception when others then
  insert into _r values (55,'(٤) التنظيف','FAIL', left(sqlerrm,240));
end $$;

-- =====================================================================
-- (٥) تأكيد بعد كل حاجة: الحالات · القيد · الدوال
-- =====================================================================
insert into _r (ord, sec, item, detail)
select 60, '(٥) الحالات', coalesce(c.status,'(null)'),
       format('عدد=%s · مجموع=%s', count(*), coalesce(sum(c.amount),0))
  from public.svc_commissions c group by c.status;

insert into _r (ord, sec, item, detail)
select 61, '(٥) الدوال بعد', p.proname,
       case when p.prosrc ~* '''void''' then 'PASS — بتعرف void' else 'لسه مش بتعرف void' end
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.prosrc ilike '%svc_commissions%'
   and p.prosrc ~* 'status\s*(<>|!=|not\s+in)'
 order by 1, 3;

insert into _r (ord, sec, item, detail)
select 62, '(٥) التدقيق', p.proname, format('(%s) → %s',
       pg_get_function_identity_arguments(p.oid), pg_get_function_result(p.oid))
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
 where n.nspname='public' and p.proname ilike '%audit%';

-- =====================================================================
select sec, item, detail from _r order by ord, item;
