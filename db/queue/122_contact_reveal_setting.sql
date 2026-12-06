-- 122_contact_reveal_setting.sql — كشف أرقام التواصل عند «تأكيد الطلب» (on_way) مش عند القبول
-- قرار محمد: «إخفاء أرقام الهواتف وبيانات التواصل قبل تأكيد الطلب».
--
-- `svc_settings.contact_reveal_at` ∈ confirmed | accepted (الافتراضي confirmed):
--   confirmed → الرقم بيظهر من on_way (arrived, started, provider_done, completed)
--   accepted  → زي الوضع القديم: من agreed
-- svc_order_detail و svc_provider_detail: نفس التوقيع ونفس شكل الرد، الحقل phone بس بيرجع null لحد الحالة.
-- التعديل بيتعمل على **تعريف الدالة الحي** (مش نسخة قديمة من عندي): بيستبدل الجملة الثابتة بنداء
-- svc_contact_revealed(status). لو الجملة الأصلية مش موجودة في الدالة الحية، الملف بيرفض ومايغيّرش حاجة.
-- ⚠️ ده بيقفل الرقم عن العميل/المزوّد في حالة agreed: التطبيق لازم يتحمّل phone = null هناك.

begin;

alter table public.svc_settings add column if not exists contact_reveal_at text not null default 'confirmed';
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'svc_settings_contact_reveal_chk') then
    alter table public.svc_settings add constraint svc_settings_contact_reveal_chk check (contact_reveal_at in ('confirmed','accepted'));
  end if;
end $$;

create or replace function public.svc_contact_revealed(p_status text)
returns boolean language sql stable security definer set search_path to 'public','pg_temp' as $f$
  select case when coalesce((select s.contact_reveal_at from public.svc_settings s where s.id = 1), 'confirmed') = 'accepted'
              then p_status in ('agreed','on_way','arrived','started','provider_done','completed')
              else p_status in ('on_way','arrived','started','provider_done','completed') end;
$f$;
revoke all on function public.svc_contact_revealed(text) from public, anon;
grant execute on function public.svc_contact_revealed(text) to authenticated;

create or replace function public.svc_admin_contact_reveal_set(p_at text, p_reason text)
returns jsonb language plpgsql security definer set search_path to 'public','pg_temp' as $f$
declare b text;
begin
  perform public.svc_require_permission('finance.settings');
  if p_at not in ('confirmed','accepted') or coalesce(btrim(p_reason),'') = '' then raise exception 'القيمة والسبب مطلوبين' using errcode='P0001'; end if;
  select contact_reveal_at into b from public.svc_settings where id = 1;
  update public.svc_settings set contact_reveal_at = p_at, updated_at = now() where id = 1;
  perform public.svc_audit_write('contact_reveal','settings','1', jsonb_build_object('at', b), jsonb_build_object('at', p_at), p_reason);
  return jsonb_build_object('ok', true);
end $f$;
revoke all on function public.svc_admin_contact_reveal_set(text, text) from public, anon;
grant execute on function public.svc_admin_contact_reveal_set(text, text) to authenticated;

do $$
declare lit text := 'o.status in (''agreed'',''on_way'',''arrived'',''started'',''provider_done'',''completed'')';
        fn text; def text; n int;
begin
  foreach fn in array array['public.svc_order_detail(uuid)', 'public.svc_provider_detail(uuid)'] loop
    def := pg_get_functiondef(fn::regprocedure);
    if position(lit in def) = 0 then
      if position('svc_contact_revealed' in def) > 0 then
        raise notice '122: % اتعدّلت قبل كده، تخطي', fn; continue;
      end if;
      raise exception '122: الجملة الأصلية مش موجودة في % الحية — التنفيذ متوقف، مفيش تعديل', fn;
    end if;
    def := replace(def, lit, 'public.svc_contact_revealed(o.status)');
    execute def;
  end loop;
end $$;

-- ═══ تحقق ═══
do $$
declare d1 text; d2 text; a boolean; b boolean; c boolean; st text;
begin
  begin
    d1 := pg_get_functiondef('public.svc_order_detail(uuid)'::regprocedure);
    d2 := pg_get_functiondef('public.svc_provider_detail(uuid)'::regprocedure);
    if position('svc_contact_revealed(o.status)' in d1) = 0 or position('svc_contact_revealed(o.status)' in d2) = 0 then
      raise exception 'التحقق فشل: الدالتين مش بيستخدموا الإعداد'; end if;
    update public.svc_settings set contact_reveal_at = 'confirmed' where id = 1;
    if public.svc_contact_revealed('sent') or public.svc_contact_revealed('quoted') or public.svc_contact_revealed('agreed') then
      raise exception 'التحقق فشل: الرقم ظاهر قبل التأكيد'; end if;
    if not (public.svc_contact_revealed('on_way') and public.svc_contact_revealed('completed')) then
      raise exception 'التحقق فشل: الرقم مخفي بعد التأكيد'; end if;
    if public.svc_contact_revealed('cancelled') or public.svc_contact_revealed('draft') then raise exception 'التحقق فشل: ظاهر في حالة غلط'; end if;
    update public.svc_settings set contact_reveal_at = 'accepted' where id = 1;
    if not public.svc_contact_revealed('agreed') then raise exception 'التحقق فشل: وضع accepted'; end if;
    raise notice '122: التحقق نجح — الرقم مخفي لحد on_way (والإعداد بيرجّعه لـagreed لو اتطلب).';
    raise exception using errcode='P0001', message='__OK__';
  exception when others then
    if sqlerrm = '__OK__' then raise notice '122: خلص التحقق ورجّع الإعداد (الافتراضي confirmed).';
    else raise exception '122: التحقق فشل — %', sqlerrm; end if;
  end;
end $$;

commit;
