alter table public.profiles
  drop constraint if exists profiles_role_check;

alter table public.profiles
  add constraint profiles_role_check
  check (role in ('admin', 'mhs', 'dosen'));

alter table public.profiles
  add column if not exists nidn text not null default '',
  add column if not exists nip text not null default '';

alter table public.loans
  add column if not exists borrower_role text not null default 'mhs',
  add column if not exists nidn text not null default '',
  add column if not exists nip text not null default '';

alter table public.loans
  drop constraint if exists loans_borrower_role_check;

alter table public.loans
  add constraint loans_borrower_role_check
  check (borrower_role in ('mhs', 'dosen'));

update public.loans
set borrower_role = profiles.role,
    nidn = profiles.nidn,
    nip = profiles.nip
from public.profiles
where loans.user_id = profiles.id
  and profiles.role in ('mhs', 'dosen');

alter table public.audit_logs
  drop constraint if exists audit_logs_actor_role_check;

alter table public.audit_logs
  add constraint audit_logs_actor_role_check
  check (actor_role in ('admin', 'mhs', 'dosen'));

drop policy if exists "Students can update their own profile"
  on public.profiles;
create policy "Non-admin users can update their own profile"
  on public.profiles for update to authenticated
  using (
    id = (select auth.uid())
    and role in ('mhs', 'dosen')
  )
  with check (
    id = (select auth.uid())
    and role in ('mhs', 'dosen')
  );

grant update (nidn, nip) on public.profiles to authenticated;

create or replace function public.enforce_lecturer_identifiers_role()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.role <> 'dosen'
     and (new.nidn is distinct from old.nidn or new.nip is distinct from old.nip) then
    raise exception 'NIDN dan NIP hanya dapat diubah pada profil Dosen.'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists enforce_lecturer_identifiers_role on public.profiles;
create trigger enforce_lecturer_identifiers_role
  before update of nidn, nip on public.profiles
  for each row execute function public.enforce_lecturer_identifiers_role();

revoke all on function public.enforce_lecturer_identifiers_role()
  from public, anon, authenticated;

drop policy if exists "Verified students can read their loans and admins can read all"
  on public.loans;
create policy "Borrowers and admins can read loans"
  on public.loans for select to authenticated
  using (
    (select public.current_user_is_admin())
    or (
      user_id = (select auth.uid())
      and exists (
        select 1
        from public.profiles
        where id = (select auth.uid())
          and (
            role = 'dosen'
            or (role = 'mhs' and school_email_verified)
          )
      )
    )
  );

create or replace function public.current_user_can_borrow()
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
      and role in ('mhs', 'dosen')
      and is_active
  );
$$;

revoke all on function public.current_user_can_borrow() from public, anon;
grant execute on function public.current_user_can_borrow() to authenticated;

create or replace function public.admin_update_lecturer_identifiers(
  p_lecturer_id uuid,
  p_nidn text,
  p_nip text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_nidn text := trim(coalesce(p_nidn, ''));
  v_nip text := trim(coalesce(p_nip, ''));
begin
  if not public.current_user_is_admin() then
    raise exception 'Fitur ini hanya untuk administrator.'
      using errcode = '42501';
  end if;
  if char_length(v_nidn) > 40 or char_length(v_nip) > 40 then
    raise exception 'NIDN dan NIP maksimal 40 karakter.'
      using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.profiles
    where id = p_lecturer_id and role = 'dosen'
  ) then
    raise exception 'Akun dosen tidak ditemukan.'
      using errcode = 'P0002';
  end if;

  update public.profiles
  set nidn = v_nidn, nip = v_nip, updated_at = now()
  where id = p_lecturer_id;
end;
$$;

revoke all on function public.admin_update_lecturer_identifiers(uuid, text, text)
  from public, anon;
grant execute on function public.admin_update_lecturer_identifiers(uuid, text, text)
  to authenticated;

create or replace function public.set_profile_active(
  p_profile_id uuid,
  p_active boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_profile public.profiles%rowtype;
begin
  if not public.current_user_is_admin() then
    raise exception 'Fitur ini hanya untuk administrator.'
      using errcode = '42501';
  end if;
  if p_profile_id = auth.uid() then
    raise exception 'Akun administrator yang sedang digunakan tidak dapat diubah.'
      using errcode = '22023';
  end if;
  select * into v_profile from public.profiles
  where id = p_profile_id for update;
  if not found or v_profile.role not in ('mhs', 'dosen') then
    raise exception 'Akun mahasiswa atau dosen tidak ditemukan.'
      using errcode = 'P0002';
  end if;
  if not p_active and exists (
    select 1 from public.loans
    where user_id = p_profile_id and status in ('pending', 'approved', 'active')
  ) then
    raise exception 'Akun masih memiliki peminjaman yang belum selesai.'
      using errcode = '23514';
  end if;

  update public.profiles
  set is_active = p_active,
      activation_notice_pending = p_active and not v_profile.is_active,
      updated_at = now()
  where id = p_profile_id;
end;
$$;

create or replace function public.consume_activation_notice()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_pending boolean;
begin
  select activation_notice_pending into v_pending
  from public.profiles
  where id = auth.uid() and role in ('mhs', 'dosen') and is_active
  for update;
  if not found then return false; end if;
  if v_pending then
    update public.profiles
    set activation_notice_pending = false, updated_at = now()
    where id = auth.uid();
  end if;
  return coalesce(v_pending, false);
end;
$$;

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
  if v_uid is null or not public.current_user_can_borrow() then
    raise exception 'Peminjaman hanya untuk akun mahasiswa atau dosen aktif.'
      using errcode = '42501';
  end if;

  select * into v_profile from public.profiles where id = v_uid for update;
  if v_profile.role = 'mhs' then
    if v_profile.nim = '' or v_profile.prodi = '' or v_profile.angkatan = ''
       or v_profile.kelas = '' or v_profile.alamat = ''
       or v_profile.photo_path = '' or v_profile.ktm_path = '' then
      raise exception 'Lengkapi profil mahasiswa dan unggah foto profil serta KTM sebelum meminjam.'
        using errcode = '23514';
    end if;
    if not exists (
      select 1 from public.student_profile_options
      where kind = 'prodi' and value = v_profile.prodi and is_active
    ) or not exists (
      select 1 from public.student_profile_options
      where kind = 'angkatan' and value = v_profile.angkatan and is_active
    ) or not exists (
      select 1 from public.student_profile_options
      where kind = 'kelas' and value = v_profile.kelas and is_active
    ) then
      raise exception 'Perbarui data akademik menggunakan pilihan terbaru dari Administrator.'
        using errcode = '23514';
    end if;
    if not v_profile.school_email_verified
       or lower(coalesce(v_profile.school_email, ''))
         !~ '@([a-z0-9-]+\.)*unhasy\.ac\.id$' then
      raise exception 'Verifikasi email mahasiswa resmi @unhasy.ac.id sebelum meminjam.'
        using errcode = '23514';
    end if;
  elsif v_profile.role = 'dosen' then
    if v_profile.name = '' or v_profile.alamat = ''
       or v_profile.photo_path = '' then
      raise exception 'Lengkapi nama, alamat, dan foto profil sebelum meminjam.'
        using errcode = '23514';
    end if;
  else
    raise exception 'Role akun tidak diizinkan untuk meminjam.'
      using errcode = '42501';
  end if;

  select * into v_item from public.inventory_items
  where id = p_item_id for update;
  if not found or not v_item.active or v_item.available < 1 then
    raise exception 'Barang tidak tersedia.' using errcode = '23514';
  end if;
  if not exists (
    select 1 from public.inventory_qr_tokens
    where item_id = v_item.id
      and token::text = trim(coalesce(p_qr_token, ''))
  ) then
    raise exception 'QR barang tidak valid.' using errcode = '23514';
  end if;

  update public.inventory_items
  set available = available - 1, updated_at = now()
  where id = v_item.id;
  insert into public.loans (
    user_id, item_id, item_name, item_code, borrower_name, borrower_role,
    nim, prodi, nidn, nip, status, started_at, due_at, note
  ) values (
    v_uid, v_item.id, v_item.name, v_item.code, v_profile.name,
    v_profile.role, v_profile.nim, v_profile.prodi, v_profile.nidn,
    v_profile.nip, 'pending', null, null, v_item.return_note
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
  v_loan_id uuid;
  v_loan public.loans%rowtype;
  v_item public.inventory_items%rowtype;
begin
  if v_uid is null or not public.current_user_can_borrow() then
    raise exception 'Konfirmasi QR hanya untuk akun mahasiswa atau dosen aktif.'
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

revoke all on function public.set_profile_active(uuid, boolean)
  from public, anon;
revoke all on function public.consume_activation_notice()
  from public, anon;
revoke all on function public.request_loan(uuid, text)
  from public, anon;
revoke all on function public.confirm_loan_qr(text)
  from public, anon;
grant execute on function public.set_profile_active(uuid, boolean)
  to authenticated;
grant execute on function public.consume_activation_notice()
  to authenticated;
grant execute on function public.request_loan(uuid, text)
  to authenticated;
grant execute on function public.confirm_loan_qr(text)
  to authenticated;

update public.loans
set borrower_name = 'Akun dihapus',
    nim = '',
    prodi = '',
    nidn = '',
    nip = ''
where user_id is null;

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
      prodi = case when user_id = old.id then '' else prodi end,
      nidn = case when user_id = old.id then '' else nidn end,
      nip = case when user_id = old.id then '' else nip end
  where user_id = old.id
     or returned_by = old.id;

  return old;
end;
$$;

drop trigger if exists prepare_auth_user_deletion on auth.users;
create trigger prepare_auth_user_deletion
  before delete on auth.users
  for each row execute function public.prepare_auth_user_deletion();

revoke all on function public.prepare_auth_user_deletion()
  from public, anon, authenticated;
