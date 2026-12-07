-- قراءة بس: الصف الوحيد + قيم kind المسموحة.
select 'أ: الصف'::text as s,
  (select string_agg('status=' || status || ' · attempts=' || attempts || ' · is_test=' || is_test
                     || ' · last_error=' || coalesce(last_error,'NULL')
                     || ' · next_attempt_at=' || coalesce(next_attempt_at::text,'NULL')
                     || ' · sent_at=' || coalesce(sent_at::text,'NULL')
                     || ' · created=' || created_at::text, ' ⟂ ')
     from public.svc_push_outbox) as d
union all
select 'ب: قيم kind المسموحة',
  (select pg_get_constraintdef(oid) from pg_constraint where conname = 'svc_push_outbox_kind_chk');
