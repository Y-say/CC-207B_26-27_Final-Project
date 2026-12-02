grant insert, update on public.branch_hours to authenticated;

drop policy if exists "Branch owners insert own hours"
  on public.branch_hours;
drop policy if exists "Branch owners update own hours"
  on public.branch_hours;

create policy "Branch owners insert own hours"
  on public.branch_hours
  for insert to authenticated
  with check (
    branch_id = public.my_branch_id()
    and public.my_staff_role() = 'owner'
  );

create policy "Branch owners update own hours"
  on public.branch_hours
  for update to authenticated
  using (
    branch_id = public.my_branch_id()
    and public.my_staff_role() = 'owner'
  )
  with check (
    branch_id = public.my_branch_id()
    and public.my_staff_role() = 'owner'
  );
