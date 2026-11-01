create or replace function public.delete_loan_record(p_loan_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status text;
begin
  if not public.current_user_is_admin() then
    raise exception 'Fitur ini hanya untuk administrator.'
      using errcode = '42501';
  end if;

  select status
    into v_status
    from public.loans
    where id = p_loan_id
    for update;

  if not found then
    raise exception 'Riwayat peminjaman tidak ditemukan.'
      using errcode = '22023';
  end if;

  if v_status not in ('returned', 'rejected') then
    raise exception 'Hanya riwayat yang dikembalikan atau ditolak yang dapat dihapus.'
      using errcode = '22023';
  end if;

  delete from public.loans where id = p_loan_id;
end;
$$;

revoke all on function public.delete_loan_record(uuid) from public, anon;
grant execute on function public.delete_loan_record(uuid) to authenticated;
