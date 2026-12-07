-- 139c — آخر ردود pg_net (بتورّي كود رد الدالة push-send على الـwebhook)
select id, status_code, left(content, 400) as content, created
  from net._http_response
 order by created desc
 limit 5;
