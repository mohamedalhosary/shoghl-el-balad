select table_name, string_agg(column_name, ', ' order by ordinal_position) as cols
  from information_schema.columns
 where table_schema='public'
   and table_name in ('svc_provider_coverage','svc_provider_areas','svc_providers','svc_settings','svc_villages','svc_areas','svc_provider_services','svc_order_targets','svc_quote_events')
 group by table_name order by table_name;
