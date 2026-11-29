alter table public.loans
  add column if not exists requested_use_date date,
  add column if not exists requested_return_date date;

alter table public.loans
  drop constraint if exists loans_requested_dates_check;

alter table public.loans
  add constraint loans_requested_dates_check
  check (
    (requested_use_date is null and requested_return_date is null)
    or (
      requested_use_date is not null
      and requested_return_date is not null
      and requested_return_date >= requested_use_date
    )
  );

create or replace function public.request_loan(
  p_item_id uuid,
  p_qr_token text,
  p_use_date date,
  p_return_date date
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_loan_id uuid;
begin
  if p_use_date is null
     or p_return_date is null
     or p_use_date < (now() at time zone 'Asia/Jakarta')::date
     or p_return_date < p_use_date then
    raise exception 'Tanggal penggunaan atau pengembalian tidak valid.'
      using errcode = '22023';
  end if;

  v_loan_id := public.request_loan(p_item_id, p_qr_token);
  update public.loans
  set requested_use_date = p_use_date,
      requested_return_date = p_return_date
  where id = v_loan_id;

  return v_loan_id;
end;
$$;

revoke all on function public.request_loan(uuid, text, date, date)
  from public, anon;
grant execute on function public.request_loan(uuid, text, date, date)
  to authenticated;
