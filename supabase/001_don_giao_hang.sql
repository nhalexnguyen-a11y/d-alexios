-- ĐÃ CHẠY trên project xfgqtgzgptavhqjjklkh (02/12/2026).
-- D-Alexios: theo dõi giao hàng. Dùng chung project Supabase và tài khoản với Alexios.
-- Phân quyền riêng (dlv_members), không phụ thuộc profiles.role của Alexios.
-- Vai trò: super_admin (quản lý thành viên), ceo, manager, sales.

create or replace function public.dlv_touch() returns trigger
language plpgsql set search_path = public as $$
begin new.updated_at := now(); return new; end; $$;

create table if not exists public.dlv_members (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  role text not null check (role in ('super_admin','ceo','manager','sales')),
  added_by uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists dlv_members_added_by_idx on public.dlv_members(added_by);
drop trigger if exists dlv_members_touch on public.dlv_members;
create trigger dlv_members_touch before update on public.dlv_members for each row execute function public.dlv_touch();

-- Super Admin của Alexios là Super Admin đầu tiên của D-Alexios
insert into public.dlv_members(user_id, role, added_by)
select id, 'super_admin', id from public.profiles where role = 'super_admin'
on conflict (user_id) do nothing;

create or replace function public.dlv_my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from public.dlv_members where user_id = auth.uid();
$$;
create or replace function public.dlv_is_member() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.dlv_members where user_id = auth.uid());
$$;
create or replace function public.dlv_is_lead() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.dlv_members where user_id = auth.uid() and role in ('super_admin','ceo','manager'));
$$;
create or replace function public.dlv_is_owner() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.dlv_members where user_id = auth.uid() and role = 'super_admin');
$$;

create or replace function public.dlv_keep_owner() returns trigger
language plpgsql set search_path = public as $$
begin
  if (tg_op = 'DELETE' and old.role = 'super_admin') or (tg_op = 'UPDATE' and old.role = 'super_admin' and new.role <> 'super_admin') then
    if not exists (select 1 from public.dlv_members where role = 'super_admin' and user_id <> old.user_id) then
      raise exception 'Phải còn ít nhất một Super Admin';
    end if;
  end if;
  return coalesce(new, old);
end; $$;
drop trigger if exists dlv_members_keep_owner on public.dlv_members;
create trigger dlv_members_keep_owner before update or delete on public.dlv_members for each row execute function public.dlv_keep_owner();

alter table public.dlv_members enable row level security;
create policy dlv_members_select on public.dlv_members for select to authenticated using ((select public.dlv_is_member()));
create policy dlv_members_insert on public.dlv_members for insert to authenticated with check ((select public.dlv_is_owner()));
create policy dlv_members_update on public.dlv_members for update to authenticated using ((select public.dlv_is_owner())) with check ((select public.dlv_is_owner()));
create policy dlv_members_delete on public.dlv_members for delete to authenticated using ((select public.dlv_is_owner()));
grant select, insert, update, delete on public.dlv_members to authenticated;
revoke all on public.dlv_members from anon;

-- Đơn giao hàng: một dòng một đơn. Nội dung 11 bước lưu dạng JSON để thêm trường không cần đổi bảng.
create table if not exists public.dlv_orders (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  customer text not null,
  machine text not null,
  brand text not null default '',
  owner_id uuid references public.profiles(id) on delete set null default auth.uid(),
  machine_id uuid references public.machines(id) on delete set null,
  src text not null default 'manual' check (src in ('manual','alexios')),
  steps jsonb not null default '{}'::jsonb,
  docs jsonb not null default '{}'::jsonb,
  xdocs jsonb not null default '{}'::jsonb,
  costs jsonb not null default '{}'::jsonb,
  created_by uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references public.profiles(id) on delete set null default auth.uid()
);
create index if not exists dlv_orders_owner_idx on public.dlv_orders(owner_id);
create index if not exists dlv_orders_machine_idx on public.dlv_orders(machine_id);
create index if not exists dlv_orders_created_by_idx on public.dlv_orders(created_by);
create index if not exists dlv_orders_updated_by_idx on public.dlv_orders(updated_by);
create unique index if not exists dlv_orders_machine_uniq on public.dlv_orders(machine_id) where machine_id is not null;

create or replace function public.dlv_orders_stamp() returns trigger
language plpgsql set search_path = public as $$
begin new.updated_at := now(); new.updated_by := auth.uid(); return new; end; $$;
drop trigger if exists dlv_orders_stamp on public.dlv_orders;
create trigger dlv_orders_stamp before update on public.dlv_orders for each row execute function public.dlv_orders_stamp();

alter table public.dlv_orders enable row level security;
create policy dlv_orders_select on public.dlv_orders for select to authenticated using ((select public.dlv_is_member()));
create policy dlv_orders_insert on public.dlv_orders for insert to authenticated with check ((select public.dlv_is_member()));
create policy dlv_orders_update on public.dlv_orders for update to authenticated
  using ((select public.dlv_is_lead()) or owner_id = (select auth.uid()))
  with check ((select public.dlv_is_lead()) or owner_id = (select auth.uid()));
create policy dlv_orders_delete on public.dlv_orders for delete to authenticated using ((select public.dlv_is_lead()));
grant select, insert, update, delete on public.dlv_orders to authenticated;
revoke all on public.dlv_orders from anon;

-- Danh sách thành viên kèm tên (cho chọn người phụ trách)
create or replace function public.dlv_staff()
returns table(id uuid, full_name text, username text, role text)
language sql stable security definer set search_path = public as $$
  select p.id, p.full_name, p.username, m.role
  from public.dlv_members m join public.profiles p on p.id = m.user_id
  where public.dlv_is_member()
  order by coalesce(p.full_name, p.username);
$$;
-- Tài khoản Alexios chưa vào D-Alexios (Super Admin thêm thành viên)
create or replace function public.dlv_candidates()
returns table(id uuid, full_name text, username text)
language sql stable security definer set search_path = public as $$
  select p.id, p.full_name, p.username from public.profiles p
  where public.dlv_is_owner() and not exists (select 1 from public.dlv_members m where m.user_id = p.id)
  order by coalesce(p.full_name, p.username);
$$;
-- Máy đã chốt bên Alexios (trạng thái "Đã chốt") để tạo đơn giao hàng
create or replace function public.dlv_won_machines()
returns table(machine_id uuid, customer text, product text, model text, brand text, value numeric, owner_name text)
language sql stable security definer set search_path = public as $$
  select m.id, c.name, coalesce(nullif(m.product,''), m.data->>'product'), coalesce(nullif(m.model,''), m.data->>'model'),
         coalesce(m.data->>'brand',''),
         nullif(regexp_replace(coalesce(m.data->>'value',''), '[^0-9.]', '', 'g'), '')::numeric,
         coalesce(pr.full_name, pr.username, c.owner_name_snapshot)
  from public.machines m
  join public.projects p on p.id = m.project_id
  join public.customers c on c.id = p.customer_id
  left join public.profiles pr on pr.id = c.owner_id
  where public.dlv_is_member() and m.data->>'status' = 'Đã chốt'
  order by c.name;
$$;

revoke execute on function public.dlv_my_role(), public.dlv_is_member(), public.dlv_is_lead(), public.dlv_is_owner(),
  public.dlv_staff(), public.dlv_candidates(), public.dlv_won_machines() from public, anon;
grant execute on function public.dlv_my_role(), public.dlv_is_member(), public.dlv_is_lead(), public.dlv_is_owner(),
  public.dlv_staff(), public.dlv_candidates(), public.dlv_won_machines() to authenticated;
revoke execute on function public.dlv_keep_owner(), public.dlv_touch(), public.dlv_orders_stamp() from public, anon, authenticated;
