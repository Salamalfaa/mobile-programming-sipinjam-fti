create or replace function public.current_user_is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
      from public.profiles
      where id = (select auth.uid())
        and role = 'admin'
        and is_active
  );
$$;

create or replace function public.current_user_is_student()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
      from public.profiles
      where id = (select auth.uid())
        and role = 'mhs'
        and is_active
  );
$$;

revoke all on function public.current_user_is_admin() from public, anon;
revoke all on function public.current_user_is_student() from public, anon;
grant execute on function public.current_user_is_admin() to authenticated;
grant execute on function public.current_user_is_student() to authenticated;

create or replace function public.request_loan(
  p_item_id uuid,
  p_qr_token text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_profile public.profiles%rowtype;
  v_item public.inventory_items%rowtype;
  v_loan_id uuid;
begin
  if v_uid is null or not public.current_user_is_student() then
    raise exception 'Peminjaman hanya untuk akun mahasiswa aktif.'
      using errcode = '42501';
  end if;

  select * into v_profile from public.profiles where id = v_uid for update;
  if not found or not v_profile.is_active
     or v_profile.role <> 'mhs'
     or v_profile.nim = ''
     or v_profile.prodi = ''
     or v_profile.angkatan = ''
     or v_profile.kelas = ''
     or v_profile.alamat = ''
     or v_profile.photo_path = ''
     or v_profile.ktm_path = '' then
    raise exception 'Lengkapi profil aktif dan unggah foto profil serta KTM sebelum meminjam.'
      using errcode = '23514';
  end if;
  if not v_profile.school_email_verified then
    raise exception 'Verifikasi email sekolah berdomain .sch.id di menu Profil sebelum meminjam.'
      using errcode = '23514';
  end if;

  select * into v_item
    from public.inventory_items
    where id = p_item_id
    for update;
  if not found or not v_item.active or v_item.available < 1 then
    raise exception 'Barang tidak tersedia.' using errcode = '23514';
  end if;
  if not exists (
    select 1
      from public.inventory_qr_tokens
      where item_id = v_item.id
        and token::text = trim(coalesce(p_qr_token, ''))
  ) then
    raise exception 'QR barang tidak valid.' using errcode = '23514';
  end if;

  update public.inventory_items
    set available = available - 1, updated_at = now()
    where id = v_item.id;
  insert into public.loans (
    user_id, item_id, item_name, item_code, borrower_name, nim, prodi,
    status, started_at, due_at, note
  ) values (
    v_uid, v_item.id, v_item.name, v_item.code, v_profile.name,
    v_profile.nim, v_profile.prodi, 'pending', null, null, v_item.return_note
  ) returning id into v_loan_id;
  return v_loan_id;
end;
$$;

create or replace function public.confirm_loan_qr(p_token text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_loan public.loans%rowtype;
  v_item public.inventory_items%rowtype;
  v_loan_id uuid;
begin
  if v_uid is null or not public.current_user_is_student() then
    raise exception 'Konfirmasi QR hanya untuk akun mahasiswa aktif.'
      using errcode = '42501';
  end if;
  select l.id into v_loan_id
    from public.loan_qr_tokens q
    join public.loans l on l.id = q.loan_id
    where q.token::text = trim(coalesce(p_token, ''))
      and q.expires_at > now()
      and l.user_id = v_uid
      and l.status = 'approved'
    for update of l;
  if not found then
    raise exception 'QR tidak valid, kedaluwarsa, atau bukan milik akun Anda.'
      using errcode = '23514';
  end if;

  select * into v_loan from public.loans where id = v_loan_id for update;
  select * into v_item
    from public.inventory_items
    where id = v_loan.item_id
    for update;
  if not found or not v_item.active then
    raise exception 'Barang tidak lagi tersedia.' using errcode = '23514';
  end if;

  update public.loans
    set status = 'active',
        started_at = now(),
        due_at = now() + make_interval(mins => v_item.duration_minutes)
    where id = v_loan_id;
  delete from public.loan_qr_tokens where loan_id = v_loan_id;
end;
$$;

revoke all on function public.request_loan(uuid, text) from public, anon;
revoke all on function public.confirm_loan_qr(text) from public, anon;
grant execute on function public.request_loan(uuid, text) to authenticated;
grant execute on function public.confirm_loan_qr(text) to authenticated;
