drop policy if exists "Admins can update their own profile" on public.profiles;
create policy "Admins can update their own profile"
  on public.profiles for update to authenticated
  using (
    id = (select auth.uid())
    and role = 'admin'
    and (select public.current_user_is_admin())
  )
  with check (
    id = (select auth.uid())
    and role = 'admin'
    and (select public.current_user_is_admin())
  );
