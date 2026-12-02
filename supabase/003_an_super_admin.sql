-- ĐÃ CHẠY trên project xfgqtgzgptavhqjjklkh (02/12/2026).
-- Ẩn Super Admin khỏi người dùng khác (giống S-Alexios): mỗi Super Admin chỉ thấy chính mình.
create or replace function public.dlv_staff()
returns table(id uuid, full_name text, username text, role text)
language sql stable security definer set search_path = public as $$
  select p.id, p.full_name, p.username, m.role
  from public.dlv_members m join public.profiles p on p.id = m.user_id
  where public.dlv_is_member() and (m.role <> 'super_admin' or m.user_id = auth.uid())
  order by coalesce(p.full_name, p.username);
$$;
drop policy if exists dlv_members_select on public.dlv_members;
create policy dlv_members_select on public.dlv_members for select to authenticated
  using (user_id = (select auth.uid()) or ((select public.dlv_is_member()) and role <> 'super_admin'));
create or replace function public.dlv_candidates()
returns table(id uuid, full_name text, username text)
language sql stable security definer set search_path = public as $$
  select p.id, p.full_name, p.username from public.profiles p
  where public.dlv_is_owner() and p.role <> 'super_admin'
    and not exists (select 1 from public.dlv_members m where m.user_id = p.id)
  order by coalesce(p.full_name, p.username);
$$;
create or replace function public.dlv_won_machines()
returns table(machine_id uuid, customer text, product text, model text, brand text, value numeric, owner_name text)
language sql stable security definer set search_path = public as $$
  select m.id, c.name, coalesce(nullif(m.product,''), m.data->>'product'), coalesce(nullif(m.model,''), m.data->>'model'),
         coalesce(m.data->>'brand',''),
         nullif(regexp_replace(coalesce(m.data->>'value',''), '[^0-9.]', '', 'g'), '')::numeric,
         case when pr.role = 'super_admin' and pr.id <> auth.uid() then null
              else coalesce(pr.full_name, pr.username, c.owner_name_snapshot) end
  from public.machines m
  join public.projects p on p.id = m.project_id
  join public.customers c on c.id = p.customer_id
  left join public.profiles pr on pr.id = c.owner_id
  where public.dlv_is_member() and m.data->>'status' = 'Đã chốt'
  order by c.name;
$$;
