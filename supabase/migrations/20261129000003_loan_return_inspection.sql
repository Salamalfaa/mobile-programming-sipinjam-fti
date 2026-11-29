alter table public.loans
  add column if not exists returned_condition_status text,
  add column if not exists return_inspection_note text not null default '';

alter table public.loans
  drop constraint if exists loans_returned_condition_status_check;

alter table public.loans
  add constraint loans_returned_condition_status_check
  check (
    returned_condition_status is null
    or returned_condition_status in (
      'baik', 'perlu_diperiksa', 'perlu_perbaikan'
    )
  );

create or replace function public.mark_loan_returned(
  p_loan_id uuid,
  p_condition_status text,
  p_inspection_note text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_loan public.loans%rowtype;
  v_item public.inventory_items%rowtype;
begin
  if not public.current_user_is_admin() then
    raise exception 'Fitur ini hanya untuk administrator.'
      using errcode = '42501';
  end if;
  if coalesce(p_condition_status, '') not in (
    'baik', 'perlu_diperiksa', 'perlu_perbaikan'
  ) or char_length(coalesce(p_inspection_note, '')) > 1000 then
    raise exception 'Data pemeriksaan pengembalian tidak valid.'
      using errcode = '22023';
  end if;

  select * into v_loan
  from public.loans
  where id = p_loan_id
  for update;
  if not found or v_loan.status <> 'active' then
    raise exception 'Peminjaman aktif tidak ditemukan.'
      using errcode = '23514';
  end if;

  select * into v_item
  from public.inventory_items
  where id = v_loan.item_id
  for update;
  if not found or v_item.available >= v_item.total then
    raise exception 'Kuota inventaris tidak konsisten.'
      using errcode = '23514';
  end if;

  update public.loans
  set status = 'returned',
      returned_at = now(),
      returned_by = auth.uid(),
      returned_condition_status = p_condition_status,
      return_inspection_note = trim(coalesce(p_inspection_note, ''))
  where id = p_loan_id;

  update public.inventory_items
  set available = available + 1,
      condition_status = p_condition_status,
      updated_at = now()
  where id = v_item.id;
end;
$$;

revoke all on function public.mark_loan_returned(uuid, text, text)
  from public, anon;
grant execute on function public.mark_loan_returned(uuid, text, text)
  to authenticated;
