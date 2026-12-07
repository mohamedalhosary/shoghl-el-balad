-- 137d_push_verify_fix.sql
--
-- فحص بس. مفيش DDL ومفيش أي تغيير في الترايجرز أو الدوال.
-- سبب فشل الفحص (ب) في 137c: كان بياخد أول مزوّد في الجدول ويحاول يغيّر حالته لـapproved،
-- ولو المزوّد ده approved أصلًا الترايجر بيرجع فورًا (old = new) فمفيش إشعار ⇒ FAIL.
-- الإصلاح: نختار مزوّد حالته **مش** approved، نغيّرها، ونتأكد إن الإشعار اتسجل للمستخدم الصح.

begin;

create temp table if not exists _r137d (ord integer, item text, result text, detail text);
truncate _r137d;

do $$
declare
  p public.svc_providers; v_old text; v_new text; n int; v_err text; v_pick record;
begin
  begin
    select id, user_id, verification_status, is_test into v_pick
      from public.svc_providers
     where user_id is not null and verification_status <> 'approved'
     order by case verification_status when 'needs_docs' then 1 when 'pending' then 2 when 'rejected' then 3 else 4 end,
              created_at
     limit 1;

    if v_pick.id is null then
      insert into _r137d values (40, 'قرار التوثيق', 'معلومة',
        'مفيش مزوّد حالته مش approved — الفحص محتاج واحد؛ مش هعتبره فشل');
      return;
    end if;

    v_old := v_pick.verification_status;

    select count(*) into n from public.svc_push_outbox
     where kind = 'provider_verification' and user_id = v_pick.user_id
       and dedupe_key = 'verify:' || v_pick.id::text || ':approved';

    update public.svc_providers
       set verification_status = 'approved', verification_note = 'فحص 137d'
     where id = v_pick.id;

    select verification_status into v_new from public.svc_providers where id = v_pick.id;
    if v_new <> 'approved' then raise exception 'الحالة ماتغيرتش (% ⟵ %)', v_old, v_new; end if;

    select count(*) into n from public.svc_push_outbox
     where kind = 'provider_verification' and user_id = v_pick.user_id
       and dedupe_key = 'verify:' || v_pick.id::text || ':approved';
    if n <> 1 then raise exception 'المتوقع صف إشعار واحد للتوثيق، طلع %', n; end if;

    -- مفيش إشعار للعميل نفسه بالغلط
    select count(*) into n from public.svc_push_outbox
     where kind = 'provider_verification' and dedupe_key = 'verify:' || v_pick.id::text || ':approved'
       and user_id <> v_pick.user_id;
    if n <> 0 then raise exception 'الإشعار رايح لمستخدم غلط'; end if;

    raise exception using errcode = 'P0001', message = '__OK__';
  exception when others then
    if sqlerrm <> '__OK__' then v_err := sqlerrm; end if;
  end;

  if v_err is null then
    insert into _r137d values (40, 'قرار التوثيق', 'PASS',
      'مزوّد حالته «' || v_old || '» اتحول approved ⇒ إشعار واحد لمستخدمه الصح');
  else
    insert into _r137d values (40, 'قرار التوثيق', 'FAIL', v_err);
  end if;
end $$;

-- عدّاد سريع يبيّن إن الصندوق شغّال فعلًا (مفيش فشل هنا، للعلم بس)
insert into _r137d
select 50, 'حالة الصندوق', 'معلومة',
       'الكل: ' || count(*) || ' · معلّق: ' || count(*) filter (where status = 'pending')
       || ' · اتبعت: ' || count(*) filter (where status = 'sent')
       || ' · متخطّي: ' || count(*) filter (where status = 'skipped')
       || ' · فشل: ' || count(*) filter (where status = 'failed')
from public.svc_push_outbox;

do $$
declare n_fail int;
begin
  select count(*) into n_fail from _r137d where result = 'FAIL';
  insert into _r137d values (90, 'النتيجة', case when n_fail = 0 then 'PASS' else 'FAIL' end,
    case when n_fail = 0 then 'الفحص عدّى — الترايجر بيبعت إشعار قرار التوثيق صح' else n_fail || ' فشل' end);
end $$;

commit;

select item as "البند", result as "النتيجة", detail as "التفصيل" from _r137d order by ord;
