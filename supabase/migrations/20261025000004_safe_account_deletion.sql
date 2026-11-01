alter table public.loans
  alter column user_id drop not null;

alter table public.loans
  drop constraint if exists loans_user_id_fkey,
  add constraint loans_user_id_fkey
    foreign key (user_id) references auth.users (id) on delete set null,
  drop constraint if exists loans_returned_by_fkey,
  add constraint loans_returned_by_fkey
    foreign key (returned_by) references auth.users (id) on delete set null;

create or replace function public.prepare_auth_user_deletion()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if exists (
    select 1
      from public.loans
      where user_id = old.id
        and status in ('pending', 'approved', 'active')
  ) then
    raise exception 'Akun tidak dapat dihapus karena masih memiliki pinjaman yang belum selesai.'
      using errcode = '23514';
  end if;

  update public.loans
    set user_id = case when user_id = old.id then null else user_id end,
        returned_by = case when returned_by = old.id then null else returned_by end,
        borrower_name = case
          when user_id = old.id then 'Akun dihapus'
          else borrower_name
        end,
        nim = case when user_id = old.id then '' else nim end,
        prodi = case when user_id = old.id then '' else prodi end
    where user_id = old.id
       or returned_by = old.id;

  return old;
end;
$$;

drop trigger if exists prepare_auth_user_deletion on auth.users;
create trigger prepare_auth_user_deletion
  before delete on auth.users
  for each row execute function public.prepare_auth_user_deletion();

revoke all on function public.prepare_auth_user_deletion() from public, anon, authenticated;
