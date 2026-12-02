-- ĐÃ CHẠY trên project xfgqtgzgptavhqjjklkh (02/12/2026).
-- Thêm vai trò CTO/COO: toàn quyền với đơn như CEO, dưới Super Admin (không quản lý thành viên).
alter table public.dlv_members drop constraint if exists dlv_members_role_check;
alter table public.dlv_members add constraint dlv_members_role_check check (role in ('super_admin','ceo','cto_coo','manager','sales'));
create or replace function public.dlv_is_lead() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.dlv_members where user_id = auth.uid() and role in ('super_admin','ceo','cto_coo','manager'));
$$;
