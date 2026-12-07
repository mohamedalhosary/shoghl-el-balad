-- 162b — حالة جدول القواعد بعد 162
select * from (
  select r.version::text as version, r.name, r.rate::text as rate, r.is_active::text as active,
         to_char(r.effective_from,'YYYY-MM-DD HH24:MI') as eff_from,
         coalesce(to_char(r.effective_to,'YYYY-MM-DD HH24:MI'),'-') as eff_to,
         left(coalesce(r.reason,'-'),60) as reason
    from public.svc_commission_rules r
   order by r.version
) t;
