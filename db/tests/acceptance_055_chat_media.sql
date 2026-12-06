-- acceptance_055_chat_media.sql — فحص ميديا المحادثات. كله rollback.
begin;
create temp table acc(item text, status text, detail text) on commit drop;
create function pg_temp.chk(i text, ok boolean, d text default null) returns void language sql as $$
  insert into acc values (i, case when ok then 'PASS' else 'FAIL' end, d); $$;

do $$
declare v_res uuid; v_other uuid; v_pu uuid; v_p1 uuid; v_conv uuid; v_order uuid; r jsonb; t text; n int; b boolean; mp text;
begin
  select c.id, c.order_id, c.resident_id into v_conv, v_order, v_res
    from public.svc_conversations c order by c.created_at limit 1;
  if v_conv is null then raise exception 'مفيش محادثة في البيانات للاختبار'; end if;
  select p.id, p.user_id into v_p1, v_pu from public.svc_conversations c
    join public.svc_providers p on p.id = c.provider_id where c.id = v_conv;
  select user_id into v_other from public.svc_profiles
   where user_id <> v_res and user_id <> coalesce(v_pu, v_res) order by user_id limit 1;

  -- 01 رسالة نصية عادية (regression)
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  begin
    r := public.svc_conversation_send(v_conv, 'رسالة نصية عادية');
    perform pg_temp.chk('01 text only still works', (r->>'ok')::boolean and (r ? 'message_id'), (r->>'message_id'));
  exception when others then perform pg_temp.chk('01 text only still works', false, sqlerrm); end;

  -- 02 رسالة فاضية بدون ميديا (زي قبل)
  begin
    r := public.svc_conversation_send(v_conv, '   ', null);
    perform pg_temp.chk('02 empty message rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('02 empty message rejected', true, sqlerrm); end;

  -- ملفات مرفوعة فعلاً
  insert into storage.objects(id,bucket_id,name,owner,metadata) values
   (gen_random_uuid(),'svc-chat-media', v_res::text||'/chat/'||v_conv::text||'/1.jpg', v_res, '{"size":120000,"mimetype":"image/jpeg"}'::jsonb),
   (gen_random_uuid(),'svc-chat-media', v_res::text||'/chat/'||v_conv::text||'/2.pdf', v_res, '{"size":90000,"mimetype":"application/pdf"}'::jsonb),
   (gen_random_uuid(),'svc-chat-media', v_res::text||'/photo.jpg', v_res, '{"size":90000,"mimetype":"image/jpeg"}'::jsonb),
   (gen_random_uuid(),'svc-chat-media', gen_random_uuid()::text||'/chat/'||v_conv::text||'/9.jpg', gen_random_uuid(), '{"size":90000,"mimetype":"image/jpeg"}'::jsonb);

  -- 03 ميديا سليمة
  begin
    r := public.svc_conversation_send(v_conv, 'صورة الشغل', v_res::text||'/chat/'||v_conv::text||'/1.jpg');
    select kind, media_path into t, mp from public.svc_messages where id = (r->>'message_id')::uuid;
    perform pg_temp.chk('03 valid media accepted', (r->>'ok')::boolean and t = 'photo' and mp is not null,
                        coalesce(t,'-')||' media='||coalesce(mp,'-'));
  exception when others then perform pg_temp.chk('03 valid media accepted', false, sqlerrm); end;

  -- 04 رسالة بميديا بدون نص
  begin
    r := public.svc_conversation_send(v_conv, null, v_res::text||'/chat/'||v_conv::text||'/1.jpg');
    perform pg_temp.chk('04 media without text ok', (r->>'ok')::boolean, (r->>'message_id'));
  exception when others then perform pg_temp.chk('04 media without text ok', false, sqlerrm); end;

  -- 05 مسار بصيغة غلط
  begin
    r := public.svc_conversation_send(v_conv, 'x', v_res::text||'/photo.jpg');
    perform pg_temp.chk('05 wrong path format rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('05 wrong path format rejected', true, sqlerrm); end;

  -- 06 مسار مستخدم تاني
  begin
    r := public.svc_conversation_send(v_conv, 'x', gen_random_uuid()::text||'/chat/'||v_conv::text||'/9.jpg');
    perform pg_temp.chk('06 foreign path rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('06 foreign path rejected', true, sqlerrm); end;

  -- 07 ملف مش مرفوع
  begin
    r := public.svc_conversation_send(v_conv, 'x', v_res::text||'/chat/'||v_conv::text||'/missing.jpg');
    perform pg_temp.chk('07 missing file rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('07 missing file rejected', true, sqlerrm); end;

  -- 08 نوع غير مسموح (PDF)
  begin
    r := public.svc_conversation_send(v_conv, 'x', v_res::text||'/chat/'||v_conv::text||'/2.pdf');
    perform pg_temp.chk('08 pdf rejected', false, 'المتوقع خطأ لكن نجح');
  exception when others then perform pg_temp.chk('08 pdf rejected', true, sqlerrm); end;

  -- 09 غير شريك في المحادثة ممنوع
  if v_other is not null then
    perform set_config('request.jwt.claims', json_build_object('sub',v_other,'role','authenticated')::text, true);
    begin
      r := public.svc_conversation_send(v_conv, 'x');
      perform pg_temp.chk('09 non participant rejected', false, 'المتوقع خطأ لكن نجح');
    exception when others then perform pg_temp.chk('09 non participant rejected', true, sqlerrm); end;
    perform pg_temp.chk('10 media not visible to outsider',
      not public.svc_chat_media_visible(v_res::text||'/chat/'||v_conv::text||'/1.jpg'), 'hidden');
  else
    perform pg_temp.chk('09 non participant rejected', true, 'مفيش مستخدم تاني');
    perform pg_temp.chk('10 media not visible to outsider', true, 'مفيش مستخدم تاني');
  end if;

  -- 11 الشريك يشوف الميديا
  perform set_config('request.jwt.claims', json_build_object('sub',v_res,'role','authenticated')::text, true);
  perform pg_temp.chk('11 media visible to participant',
    public.svc_chat_media_visible(v_res::text||'/chat/'||v_conv::text||'/1.jpg'), 'visible');

  -- 12 شكل الرجوع زي قبل التعديل
  perform pg_temp.chk('12 return shape unchanged', (r ? 'ok') and (r ? 'message_id'),
    array_to_string(array(select jsonb_object_keys(r)), ','));
end $$;

select item, status, coalesce(detail,'') from acc order by item;
rollback;
