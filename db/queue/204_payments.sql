-- 204: جدول المدفوعات + دالة تحديث الطلب بعد الدفع (للتنفيذ من الباك اند).
-- مفيش أي مفاتيح هنا. الأسرار في Supabase Edge Functions فقط.
create table if not exists public.svc_payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.svc_orders(id) on delete cascade,
  provider text not null default 'paymob',
  provider_ref text,
  provider_txn text,
  merchant_order_id text,
  amount numeric(12,2) not null,
  currency text not null default 'EGP',
  commission numeric(12,2),
  status text not null default 'created'
    check (status in ('created','pending','paid','failed','refunded')),
  raw jsonb,
  paid_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists svc_payments_merchant_order_id_key
  on public.svc_payments (merchant_order_id) where merchant_order_id is not null;
create index if not exists svc_payments_order_idx on public.svc_payments (order_id);

alter table public.svc_payments enable row level security;

-- العميل بيشوف مدفوعاته، المزوّد بيشوف مدفوعات طلباته، الأدمن بيشوف الكل.
drop policy if exists svc_payments_select on public.svc_payments;
create policy svc_payments_select on public.svc_payments
  for select to authenticated
  using (
    public.svc_is_admin()
    or exists (select 1 from public.svc_orders o where o.id = order_id and o.resident_id = auth.uid())
    or exists (select 1 from public.svc_orders o join public.svc_providers p on p.id = o.provider_id
                where o.id = order_id and p.user_id = auth.uid())
  );

-- الدالة اللي الـwebhook بيناديها بعد توقيع صحيح. مالهاش أي وصول للمستخدمين.
create or replace function public.svc_payment_paid(p_payment uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public', 'pg_temp'
as $$
declare pay public.svc_payments; o public.svc_orders;
begin
  select * into pay from public.svc_payments where id = p_payment;
  if pay.id is null then raise exception 'عملية الدفع مش موجودة' using errcode = 'P0001'; end if;
  if pay.status <> 'paid' then raise exception 'العملية مش مدفوعة' using errcode = 'P0001'; end if;

  select * into o from public.svc_orders where id = pay.order_id;
  if o.id is null then raise exception 'الطلب مش موجود' using errcode = 'P0001'; end if;

  insert into public.svc_transactions(kind, order_id, provider_id, user_id, amount, direction, method, idempotency_key)
  values ('payment', pay.order_id, o.provider_id, o.resident_id, pay.amount, 'in', 'paymob',
          'pay:' || pay.id::text)
  on conflict (idempotency_key) do nothing;

  return jsonb_build_object('ok', true, 'payment', pay.id, 'order', o.id, 'amount', pay.amount);
end $$;
