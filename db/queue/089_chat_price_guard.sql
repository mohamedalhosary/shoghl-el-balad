-- 087_chat_price_guard.sql — المزوّد ممنوع يبعت سعر في محادثة الطلب
-- قاعدة محمد: الأسعار بتبعت من خلال عرض سعر رسمي بس. العميل مسموح له يكتب ميزانيته.
--
-- اللي بيعمله الملف:
--   1) `svc_chat_price_guard(text)` — بترجّع سبب الرفض أو null.
--   2) تريجر على `svc_messages` بيفرّق بالدور: provider → يرفض لو فيه سعر، resident → يعدي.
--   3) نوع رسالة `kind='quote'` مربوط بـ`quote_id` — العرض الرسمي في نفس المحادثة.
--   4) `is_read` + `read_at` على الرسايل، و`svc_order_messages_mark_read`.
--   5) `svc_order_messages_paged` بنفس التوقيع + عمودين جداد (`is_read`, `quote_id`) — إضافة بس.
--
-- مفيش دالة موجودة اتغيّر توقيعها.

begin;

-- ---------------------------------------------------------------------------
-- 1) أعمدة الرسالة
-- ---------------------------------------------------------------------------
alter table public.svc_messages add column if not exists is_read boolean not null default false;
alter table public.svc_messages add column if not exists read_at timestamp with time zone;
alter table public.svc_messages add column if not exists quote_id uuid;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'svc_messages_quote_fk') then
    alter table public.svc_messages add constraint svc_messages_quote_fk
      foreign key (quote_id) references public.svc_quotes(id) on delete set null;
  end if;
end $$;

create index if not exists svc_messages_unread_idx on public.svc_messages(order_id, is_read) where not is_read;

-- ---------------------------------------------------------------------------
-- 2) فاحص السعر
--    بيرجّع نص الرفض أو null. متسامح مع الأرقام اللي مش أسعار (مواعيد، مسافات، أعداد).
-- ---------------------------------------------------------------------------
create or replace function public.svc_chat_price_guard(p_text text)
returns text
language plpgsql
immutable
as $function$
declare
  t text;
begin
  if p_text is null or btrim(p_text) = '' then
    return null;
  end if;

  -- أرقام عربية/فارسية → لاتينية، وشيل التشكيل، واضغط المسافات
  t := translate(p_text, '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789');
  t := regexp_replace(t, '[ًٌٍَُِّْـ]', '', 'g');
  t := regexp_replace(t, '\s+', ' ', 'g');

  -- عملة صريحة + رقم
  if t ~ '[0-9]' and t ~* '(جنيه|جنية|جنيهات|ريال|دولار|درهم|يورو|دينار|ج\.م|جم\b)' then
    return 'الأسعار بتتبعت في عرض سعر رسمي، مش في المحادثة';
  end if;

  -- رقم + وحدة مختصرة (200 ج / 2 ك / 3 الف)
  if t ~ '[0-9]\s*(ج|ك|الف|ألف)\b' then
    return 'الأسعار بتتبعت في عرض سعر رسمي، مش في المحادثة';
  end if;

  -- كلمة سعر/تكلفة + رقم
  if t ~ '[0-9]' and t ~* '(سعر|سعره|بسعر|سعار|تكلفة|التكلفة|تكلفته|هيعمل|هتكلف|تتكلف|بكام|كام)' then
    return 'الأسعار بتتبعت في عرض سعر رسمي، مش في المحادثة';
  end if;

  return null;
end $function$;

-- ---------------------------------------------------------------------------
-- 3) التريجر
-- ---------------------------------------------------------------------------
create or replace function public.svc_messages_price_guard_trg()
returns trigger
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_reason text;
  v_ok boolean;
begin
  -- رسالة عرض رسمي: لازم مربوطة بعرض سعر تابع لنفس الطلب ولسيّد الرسالة
  if coalesce(new.kind, 'text') = 'quote' then
    if new.quote_id is null then
      raise exception 'رسالة عرض السعر لازم تكون مربوطة بعرض سعر' using errcode = 'P0001';
    end if;
    select exists (
      select 1 from public.svc_quotes q
        join public.svc_providers p on p.id = q.provider_id
       where q.id = new.quote_id and q.order_id = new.order_id and p.user_id = new.sender_id)
      into v_ok;
    if not v_ok then
      raise exception 'عرض السعر ده مش تابع للطلب أو مش بتاعك' using errcode = 'P0001';
    end if;
    return new;
  end if;

  -- المزوّد بس هو اللي ممنوع يكتب سعر
  if new.sender_role = 'provider' then
    v_reason := public.svc_chat_price_guard(new.body);
    if v_reason is not null then
      raise exception '%', v_reason using errcode = 'P0001';
    end if;
  end if;

  return new;
end $function$;

drop trigger if exists svc_messages_price_guard on public.svc_messages;
create trigger svc_messages_price_guard before insert on public.svc_messages
  for each row execute function public.svc_messages_price_guard_trg();

-- ---------------------------------------------------------------------------
-- 4) إرسال عرض رسمي جوه المحادثة
-- ---------------------------------------------------------------------------
create or replace function public.svc_chat_send_quote_message(p_order uuid, p_quote uuid, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  q public.svc_quotes;
  v_pid uuid;
  v_body text;
  v_id uuid;
begin
  if uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated');
  end if;

  select * into q from public.svc_quotes where id = p_quote;
  if q is null or q.order_id <> p_order then
    return jsonb_build_object('ok', false, 'error', 'quote_not_found');
  end if;
  select p.id into v_pid from public.svc_providers p where p.user_id = uid;
  if v_pid is null or v_pid <> q.provider_id then
    return jsonb_build_object('ok', false, 'error', 'not_your_quote', 'message', 'العرض ده مش بتاعك');
  end if;

  v_body := 'عرض سعر رسمي: ' || to_char(q.price, 'FM999999990.00') || ' جنيه'
            || case when q.eta_minutes is not null then ' — التسليم بعد ' || q.eta_minutes || ' دقيقة' else '' end
            || case when btrim(coalesce(p_note, '')) <> '' then ' — ' || btrim(p_note) else '' end;

  insert into public.svc_messages(order_id, sender_id, sender_role, body, kind, quote_id)
  values (p_order, uid, 'provider', v_body, 'quote', p_quote)
  returning id into v_id;

  return jsonb_build_object('ok', true, 'message_id', v_id, 'quote_id', p_quote, 'body', v_body);
end $function$;

-- ---------------------------------------------------------------------------
-- 5) قراءة الرسائل
-- ---------------------------------------------------------------------------
create or replace function public.svc_order_messages_mark_read(p_order uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare
  uid uuid := auth.uid();
  v_ok boolean;
  n int;
begin
  if uid is null then
    return jsonb_build_object('ok', false, 'error', 'not_authenticated');
  end if;
  select exists (select 1 from public.svc_orders o where o.id = p_order and o.resident_id = uid)
      or exists (select 1 from public.svc_jobs j join public.svc_providers p on p.id = j.provider_id
                  where j.order_id = p_order and p.user_id = uid)
      or exists (select 1 from public.svc_quotes q join public.svc_providers p on p.id = q.provider_id
                  where q.order_id = p_order and p.user_id = uid)
    into v_ok;
  if not v_ok then
    return jsonb_build_object('ok', false, 'error', 'not_allowed');
  end if;

  update public.svc_messages
     set is_read = true, read_at = now()
   where order_id = p_order and sender_id <> uid and not is_read;
  get diagnostics n = row_count;
  return jsonb_build_object('ok', true, 'marked', n);
end $function$;

-- ---------------------------------------------------------------------------
-- 6) نفس دالة 076 + عمودين جداد (is_read, quote_id) — نفس التوقيع ونفس شكل الرد
-- ---------------------------------------------------------------------------
create or replace function public.svc_order_messages_paged(p_order uuid, p_cursor text default null, p_limit integer default 50)
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public', 'pg_temp'
as $function$
declare uid uuid := auth.uid(); lim int := least(greatest(coalesce(p_limit,50),1),200);
        c_ts timestamptz; c_id uuid; rows jsonb; nxt text; ok boolean;
begin
  if uid is null then raise exception 'لازم تسجل دخول' using errcode = 'P0001'; end if;
  select exists (select 1 from public.svc_orders o where o.id = p_order and o.resident_id = uid)
      or exists (select 1 from public.svc_jobs j join public.svc_providers p on p.id = j.provider_id
                  where j.order_id = p_order and p.user_id = uid)
    into ok;
  if not ok then raise exception 'مالكش صلاحية على الطلب ده' using errcode = 'P0001'; end if;
  select ts, id into c_ts, c_id from public.svc_cursor_parse(p_cursor);
  with page as (
    select m.id, m.sender_id, m.sender_role, m.body, m.kind, m.media_path, m.created_at,
           m.is_read, m.quote_id
      from public.svc_messages m
     where m.order_id = p_order
       and (c_ts is null or (m.created_at, m.id) < (c_ts, c_id))
     order by m.created_at desc, m.id desc
     limit lim
  )
  select coalesce(jsonb_agg(to_jsonb(page) order by page.created_at desc), '[]'::jsonb),
         (select public.svc_cursor_make(p.created_at, p.id) from page p order by p.created_at asc, p.id asc limit 1)
    into rows, nxt from page;
  return jsonb_build_object('items', rows, 'next_cursor', case when jsonb_array_length(rows) = lim then nxt else null end);
end $function$;

grant execute on function public.svc_chat_price_guard(text) to authenticated;
grant execute on function public.svc_chat_send_quote_message(uuid, uuid, text) to authenticated;
grant execute on function public.svc_order_messages_mark_read(uuid) to authenticated;
grant execute on function public.svc_order_messages_paged(uuid, text, integer) to authenticated;

commit;
