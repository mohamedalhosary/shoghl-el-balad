-- 050_retention_policy.sql
-- سياسة الاحتفاظ والمسح (المواصفة سطر 1953) — قرار المالك 6 ديسمبر 2026:
--   الأرقام زي ما هي، الصفوف تفضل بعد التشويه (مفيش حذف نهائي للصفوف المالية أو الطلبات)،
--   حذف الحساب: الشخصي يتشال والمالي يفضل باسم مستعار، ومن غير pg_cron — تشغيل يدوي.
--   السويتش retention_enabled مقفول، والتنفيذ الفعلي ممنوع لحد ما المالك يفتحه.
-- إضافة بس — مفيش دالة موجودة اتغير توقيعها أو رجوعها.
begin;

create table if not exists public.svc_retention_policy (
  code text primary key,
  data_class text not null,
  target text not null,
  action text not null check (action in ('anonymize','delete_files','delete_rows','keep')),
  months integer not null default 0,
  enabled boolean not null default true,
  notes text,
  updated_at timestamptz not null default now()
);

alter table public.svc_retention_policy enable row level security;
drop policy if exists svc_retention_policy_read on public.svc_retention_policy;
create policy svc_retention_policy_read on public.svc_retention_policy
  for select to authenticated using (true);
revoke all on public.svc_retention_policy from anon, authenticated;
grant select on public.svc_retention_policy to authenticated;

insert into public.svc_retention_policy(code, data_class, target, action, months, notes) values
 ('orders_anonymize','طلبات مغلقة','svc_orders','anonymize',24,'العنوان والإحداثيات والوصف الحر بيتفضّوا؛ الصف والمبالغ بيفضلوا'),
 ('order_media_files','مرفقات طلبات','svc-order-photos','delete_files',12,'ملفات الصور و PDF بتتمسح بعد 12 شهر من إغلاق الطلب'),
 ('order_messages','رسائل الطلبات','svc_messages','delete_rows',24,null),
 ('notifications','إشعارات','svc_notifications','delete_rows',3,null),
 ('push_outbox','طابور الإشعارات','svc_push_outbox','delete_rows',1,null),
 ('quote_events','أحداث العروض','svc_quote_events','delete_rows',24,null),
 ('audit_log','سجل التدقيق','svc_audit','delete_rows',36,null),
 ('provider_docs_rejected','مستندات مزوّد مرفوضة','svc-provider-docs','delete_files',3,'المستند المرفوض نهائيًا بيتمسح بعد 3 شهور'),
 ('reports','شكاوى','svc_reports','delete_rows',36,null),
 ('disputes','نزاعات','svc_disputes','delete_rows',36,null),
 ('commissions','سجلات مالية','svc_commissions','keep',0,'ممنوع أي مسح — سجل مالي'),
 ('receipts','سجلات مالية','svc_receipts','keep',0,'ممنوع أي مسح — سجل مالي'),
 ('transactions','سجلات مالية','svc_transactions','keep',0,'ممنوع أي مسح — سجل مالي'),
 ('payouts','سجلات مالية','svc_payouts','keep',0,'ممنوع أي مسح — سجل مالي'),
 ('refunds','سجلات مالية','svc_refunds','keep',0,'ممنوع أي مسح — سجل مالي'),
 ('commission_settlements','سجلات مالية','svc_commission_settlements','keep',0,'ممنوع أي مسح — سجل مالي'),
 ('commission_adjustments','سجلات مالية','svc_commission_adjustments','keep',0,'ممنوع أي مسح — سجل مالي')
on conflict (code) do nothing;

insert into public.svc_feature_flags(key, is_enabled, description_ar)
values ('retention_enabled', false, 'تنفيذ سياسة الاحتفاظ — مقفول لحد قرار المالك')
on conflict (key) do nothing;

create or replace function public.svc_retention_enabled() returns boolean
language sql stable security definer set search_path to 'public','pg_temp' as $$
  select coalesce((select is_enabled from public.svc_feature_flags where key = 'retention_enabled'), false);
$$;

create or replace function public.svc_admin_retention_preview()
returns jsonb language plpgsql stable security definer set search_path to 'public','pg_temp' as $$
declare p public.svc_retention_policy; n bigint; items jsonb := '[]'::jsonb; total bigint := 0;
begin
  perform public.svc_require_permission('settings.read');
  for p in select * from public.svc_retention_policy order by code loop
    n := 0;
    if not p.enabled or p.action = 'keep' then
      n := 0;
    elsif p.code = 'orders_anonymize' then
      select count(*) into n from public.svc_orders o
       where o.status in ('completed','cancelled')
         and o.updated_at < now() - make_interval(months => p.months)
         and (o.address_text is not null or o.lat is not null or o.lng is not null
              or coalesce(o.description,'') not in ('','[محذوف بالسياسة]'));
    elsif p.code = 'order_media_files' then
      select count(*) into n from public.svc_order_media m
        join public.svc_orders o on o.id = m.order_id
       where o.status in ('completed','cancelled')
         and o.updated_at < now() - make_interval(months => p.months);
    elsif p.code = 'provider_docs_rejected' then
      select count(*) into n from public.svc_provider_docs d
       where d.status = 'rejected'
         and coalesce(d.reviewed_at, d.created_at) < now() - make_interval(months => p.months);
    elsif p.action = 'delete_rows' and p.target in
          ('svc_messages','svc_notifications','svc_push_outbox','svc_quote_events','svc_audit','svc_reports','svc_disputes') then
      execute format('select count(*) from public.%I t where t.created_at < now() - make_interval(months => $1)', p.target)
        into n using p.months;
    end if;
    total := total + n;
    items := items || jsonb_build_object('code', p.code, 'data_class', p.data_class, 'target', p.target,
                                         'action', p.action, 'months', p.months, 'enabled', p.enabled, 'would_affect', n);
  end loop;
  return jsonb_build_object('ok', true, 'dry_run', true, 'retention_enabled', public.svc_retention_enabled(),
                            'total_would_affect', total, 'items', items);
end $$;

create or replace function public.svc_admin_retention_run(p_dry_run boolean default true)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $$
declare p public.svc_retention_policy; ids uuid[]; paths text[]; n bigint; done_n bigint;
        cap int := 500; res jsonb := '[]'::jsonb; total bigint := 0;
begin
  perform public.svc_require_permission('settings.write');
  if p_dry_run then return public.svc_admin_retention_preview(); end if;
  if not public.svc_retention_enabled() then
    raise exception 'تنفيذ سياسة الاحتفاظ مقفول — افتح السويتش retention_enabled الأول' using errcode = 'P0001';
  end if;

  for p in select * from public.svc_retention_policy where enabled and action <> 'keep' order by code loop
    done_n := 0;
    if p.code = 'orders_anonymize' then
      with sel as (
        select o.id from public.svc_orders o
         where o.status in ('completed','cancelled')
           and o.updated_at < now() - make_interval(months => p.months)
           and (o.address_text is not null or o.lat is not null or o.lng is not null
                or coalesce(o.description,'') not in ('','[محذوف بالسياسة]'))
         order by o.updated_at limit cap)
      update public.svc_orders o set address_text = null, lat = null, lng = null,
             description = '[محذوف بالسياسة]', updated_at = o.updated_at
       where o.id in (select id from sel);
      get diagnostics done_n = row_count;

    elsif p.code = 'order_media_files' then
      perform set_config('storage.allow_delete_query', 'true', true);
      select array_agg(m.id), array_agg(m.file_path) into ids, paths from (
        select m.id, m.file_path from public.svc_order_media m
          join public.svc_orders o on o.id = m.order_id
         where o.status in ('completed','cancelled')
           and o.updated_at < now() - make_interval(months => p.months)
         order by m.created_at limit cap) m;
      if ids is not null then
        delete from storage.objects so
         where so.bucket_id = 'svc-order-photos'
           and (so.name = any(paths) or so.name = any(select 'svc-order-photos/'||x from unnest(paths) x));
        delete from public.svc_order_media m where m.id = any(ids);
        get diagnostics done_n = row_count;
      end if;

    elsif p.code = 'provider_docs_rejected' then
      perform set_config('storage.allow_delete_query', 'true', true);
      select array_agg(d.id), array_agg(d.file_path) into ids, paths from (
        select d.id, d.file_path from public.svc_provider_docs d
         where d.status = 'rejected'
           and coalesce(d.reviewed_at, d.created_at) < now() - make_interval(months => p.months)
         order by d.created_at limit cap) d;
      if ids is not null then
        delete from storage.objects so
         where so.bucket_id = 'svc-provider-docs'
           and (so.name = any(paths) or so.name = any(select 'svc-provider-docs/'||x from unnest(paths) x));
        delete from public.svc_provider_docs d where d.id = any(ids);
        get diagnostics done_n = row_count;
      end if;

    elsif p.action = 'delete_rows' and p.target in
          ('svc_messages','svc_notifications','svc_push_outbox','svc_quote_events','svc_audit','svc_reports','svc_disputes') then
      execute format('delete from public.%I t where t.id in (select t2.id from public.%I t2 where t2.created_at < now() - make_interval(months => $1) order by t2.created_at limit $2)',
                     p.target, p.target) using p.months, cap;
      get diagnostics done_n = row_count;
    end if;

    total := total + coalesce(done_n, 0);
    res := res || jsonb_build_object('code', p.code, 'target', p.target, 'action', p.action, 'affected', coalesce(done_n,0));
  end loop;

  perform public.svc_audit_write('retention_run', 'svc_retention_policy', null, null,
                                 jsonb_build_object('total', total, 'items', res), 'تشغيل سياسة الاحتفاظ');
  return jsonb_build_object('ok', true, 'dry_run', false, 'total_affected', total, 'items', res);
end $$;

commit;
