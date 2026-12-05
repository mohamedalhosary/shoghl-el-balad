-- =====================================================================
-- 005_amendments.sql — تعديلات المحفظة والضمان (قرار محمد، 6 ديسمبر)
-- 1) سحب/استرجاع للساكن  2) تحرير تلقائي بعد 48 ساعة  3) انتهاء الشحن المعلّق بعد 24 ساعة
-- 4) أرقام المحوّل المسجلة (whitelist)  5) تحرير فوري للعمالة اليومية
-- 6) نصوص الرسوم  7) عمولة على صافي المزوّد
-- =====================================================================

-- ---------- 1) السحب والاسترجاع (للمزّود والساكن) ----------
alter table public.svc_payouts alter column provider_id drop not null;
alter table public.svc_payouts add column if not exists kind text not null default 'provider_earning';
alter table public.svc_payouts add column if not exists reject_reason text;
alter table public.svc_payouts add column if not exists reviewed_by uuid;
alter table public.svc_payouts add column if not exists reviewed_at timestamptz;
alter table public.svc_payouts add column if not exists paid_at timestamptz;
alter table public.svc_payouts add column if not exists note text;
alter table public.svc_payouts add column if not exists is_test boolean not null default false;
alter table public.svc_payouts drop constraint if exists svc_payouts_status_check;
alter table public.svc_payouts add constraint svc_payouts_status_check
  check (status in ('requested','under_review','paid','rejected'));
alter table public.svc_payouts drop constraint if exists svc_payouts_kind_check;
alter table public.svc_payouts add constraint svc_payouts_kind_check
  check (kind in ('provider_earning','resident_refund'));

-- ---------- 2) التحرير التلقائي للضمان ----------
alter table public.svc_orders add column if not exists release_deadline timestamptz;
alter table public.svc_orders add column if not exists release_kind text not null default 'confirm';
alter table public.svc_orders add column if not exists auto_released boolean not null default false;
alter table public.svc_categories add column if not exists release_mode text not null default 'confirm';
alter table public.svc_categories drop constraint if exists svc_categories_release_mode_check;
alter table public.svc_categories add constraint svc_categories_release_mode_check
  check (release_mode in ('confirm','instant'));

-- ---------- 3) الشحن المعلّق ----------
alter table public.svc_topup_requests add column if not exists expires_at timestamptz;
alter table public.svc_topup_requests add column if not exists cancel_reason text;
alter table public.svc_topup_requests add column if not exists payer_id uuid;
update public.svc_topup_requests set expires_at = created_at + interval '24 hours' where expires_at is null;
alter table public.svc_topup_requests drop constraint if exists svc_topup_requests_status_check;
alter table public.svc_topup_requests add constraint svc_topup_requests_status_check
  check (status in ('pending','approved','rejected','expired'));

-- ---------- 4) أرقام المحوّل المسجلة ----------
create table if not exists public.svc_payer_numbers (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references auth.users(id) on delete cascade,
  phone       text not null,
  label       text,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  unique (user_id, phone)
);
create index if not exists svc_payer_numbers_user_idx on public.svc_payer_numbers(user_id);

-- ---------- 6) نصوص الرسوم + إعدادات المدد ----------
alter table public.svc_settings add column if not exists auto_release_hours int not null default 48;
alter table public.svc_settings add column if not exists topup_expiry_hours int not null default 24;
alter table public.svc_settings add column if not exists fee_note_topup text;
alter table public.svc_settings add column if not exists fee_note_withdraw text;
alter table public.svc_settings add column if not exists commission_note text;
update public.svc_settings set
  fee_note_topup = coalesce(fee_note_topup,
    'مفيش رسوم من التطبيق. شركة المحمول بتاخد رسم تحويل من الرقم اللي بيحوّل، مش منك كعميل عندنا.'),
  fee_note_withdraw = coalesce(fee_note_withdraw,
    'مفيش رسوم من التطبيق على السحب. لو استلمت كاش من منفذ، المنفذ نفسه ممكن ياخد رسم، وده مش علينا.'),
  commission_note = coalesce(commission_note,
    'عمولة التطبيق 10% بتتحسب على المبلغ اللي المزوّد بيستلمه، وبتظهر في السجل بالرقمين.')
where id = 1;

-- ---------- إشعارات داخل التطبيق ----------
create table if not exists public.svc_notifications (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references auth.users(id) on delete cascade,
  kind        text not null default 'system',
  title       text not null,
  body        text,
  order_id    uuid,
  read_at     timestamptz,
  created_at  timestamptz not null default now()
);
create index if not exists svc_notifications_user_idx on public.svc_notifications(user_id, created_at desc);
