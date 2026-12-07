-- =====================================================================
-- 152_retention_whitelist_errors.sql
-- توسيع تنفيذ سياسة الاحتفاظ على الجداول التلاتة الجديدة:
--   svc_errors · svc_error_groups · svc_admin_alerts
--
-- ليه ملف منفصل: `svc_admin_retention_run` بتاعة 050 فيها whitelist ثابت
-- لأسماء جداول معيّنة، ومش هلمسها. بدلها بوسّع `svc_admin_retention_extras`
-- (اللي أنا عملتها في 145) بنفس التوقيع ونفس شكل الرجوع.
--
-- تصحيح كمان: في 150 كتبت إن احتفاظ `svc_errors` «موجود في 050 وشغال» —
-- ده غلط. `svc_errors` **مش** في whitelist بتاع 050. التصحيح هنا.
--
-- مفيش أي حذف بيحصل في الملف ده. التنفيذ لسه مقفول بسويتش retention_enabled.
-- =====================================================================

begin;

-- ---------------------------------------------------------------- ١) تصحيح ملاحظة الاحتفاظ
update public.svc_retention_policy
   set notes = '90 يوم. مش مغطّى في whitelist بتاع 050 — التنفيذ عن طريق svc_admin_retention_extras.'
 where code = 'error_log';

update public.svc_retention_policy
   set notes = 'سنة بعد آخر ظهور (last_seen). التنفيذ عن طريق svc_admin_retention_extras.'
 where code = 'error_groups';

update public.svc_retention_policy
   set notes = '6 شهور. التنفيذ عن طريق svc_admin_retention_extras.'
 where code = 'admin_alerts';

-- ---------------------------------------------------------------- ٢) توسيع التنفيذ
create or replace function public.svc_admin_retention_extras(
  p_dry_run boolean default true
) returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  -- الجداول المسموح مسح صفوفها من هنا (قايمة مقفولة، مش أي جدول)
  c_deletable constant text[] := array['svc_errors','svc_error_groups','svc_admin_alerts'];
  c_cap       constant int    := 500;

  p        record;
  v_cnt    integer;
  v_aff    integer;
  v_cut    timestamptz;
  v_col    text;
  v_status text;
  v_items  jsonb := '[]'::jsonb;
begin
  perform public.svc_require_permission('settings.write');

  if not p_dry_run and not public.svc_retention_enabled() then
    raise exception 'تنفيذ سياسة الاحتفاظ مقفول — افتح السويتش retention_enabled الأول'
      using errcode = 'P0001';
  end if;

  for p in
    select * from public.svc_retention_policy
     where enabled and action in ('deactivate','delete_rows')
     order by code
  loop
    v_cnt := 0; v_aff := 0; v_status := 'ok'; v_col := 'created_at';
    v_cut := now() - make_interval(months => greatest(p.months, 1));

    if to_regclass('public.' || p.target) is null then
      v_status := 'skip: table not found';

    elsif p.action = 'deactivate' then
      if not exists (select 1 from information_schema.columns
                      where table_schema='public' and table_name=p.target and column_name='is_active') then
        v_status := 'skip: is_active missing';
      else
        if not exists (select 1 from information_schema.columns
                        where table_schema='public' and table_name=p.target and column_name='ends_at') then
          v_col := 'created_at';
          v_status := 'ok (ends_at مش موجود — استخدمت created_at)';
        else
          v_col := 'ends_at';
        end if;

        execute format('select count(*) from public.%I where is_active and %I < $1', p.target, v_col)
          into v_cnt using v_cut;

        if not p_dry_run and v_cnt > 0 then
          execute format('update public.%I set is_active = false where is_active and %I < $1', p.target, v_col)
            using v_cut;
          get diagnostics v_aff = row_count;
        end if;
      end if;

    elsif p.action = 'delete_rows' then
      if not (p.target = any(c_deletable)) then
        v_status := 'skip: مش في القايمة المسموحة';
      else
        -- svc_error_groups مفيهاش created_at — القياس على آخر ظهور
        if p.target = 'svc_error_groups' then
          v_col := 'last_seen';
        end if;

        if not exists (select 1 from information_schema.columns
                        where table_schema='public' and table_name=p.target and column_name=v_col) then
          v_status := 'skip: column not found';
        else
          execute format('select count(*) from public.%I where %I < $1', p.target, v_col)
            into v_cnt using v_cut;

          if not p_dry_run and v_cnt > 0 then
            if p.target = 'svc_error_groups' then
              -- صفوف المستخدمين المتأثرين بتتمسح مع مجموعتها
              execute format(
                'delete from public.svc_error_group_users u
                  where u.fingerprint in (select g.fingerprint from public.svc_error_groups g
                                           where g.%I < $1 order by g.%I limit $2)', v_col, v_col)
                using v_cut, c_cap;
            end if;

            execute format(
              'delete from public.%I where %I < $1', p.target, v_col)
              using v_cut;
            get diagnostics v_aff = row_count;
          end if;
        end if;
      end if;
    end if;

    v_items := v_items || jsonb_build_object(
      'code', p.code, 'target', p.target, 'action', p.action,
      'column', v_col, 'cutoff', v_cut,
      'candidates', v_cnt, 'affected', v_aff, 'result', v_status
    );
  end loop;

  return jsonb_build_object(
    'ok', true,
    'dry_run', p_dry_run,
    'retention_enabled', public.svc_retention_enabled(),
    'items', v_items
  );
end $$;

revoke all on function public.svc_admin_retention_extras(boolean) from public;
grant execute on function public.svc_admin_retention_extras(boolean) to authenticated;

commit;

-- =====================================================================
-- تقرير — آخر جملة في الملف
-- =====================================================================
select 'policy' as item, code as k,
       action || ' / ' || months::text || ' شهر / ' ||
       case when enabled then 'مفتوحة' else 'مقفولة' end as v
  from public.svc_retention_policy
 where target in ('svc_errors','svc_error_groups','svc_admin_alerts','svc_offers','svc_banners')
union all
select 'switch', 'retention_enabled',
       coalesce((select case when is_enabled then 'مفتوح' else 'مقفول' end
                   from public.svc_feature_flags where key='retention_enabled'), 'مش موجود')
union all
select 'function', 'svc_admin_retention_extras',
       case when exists (select 1 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
                          where n.nspname='public' and p.proname='svc_admin_retention_extras')
            then 'موجودة' else 'مفقودة' end
order by 1, 2;
