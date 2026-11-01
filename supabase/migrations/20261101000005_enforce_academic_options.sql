create or replace function public.validate_student_academic_options()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.role <> 'mhs' or auth.uid() is distinct from new.id then
    return new;
  end if;
  if (tg_op = 'INSERT' or new.prodi is distinct from old.prodi)
     and new.prodi <> ''
     and not exists (
       select 1 from public.student_profile_options
       where kind = 'prodi' and value = new.prodi and is_active
     ) then
    raise exception 'Pilih program studi dari daftar Administrator.'
      using errcode = '22023';
  end if;
  if (tg_op = 'INSERT' or new.angkatan is distinct from old.angkatan)
     and new.angkatan <> ''
     and not exists (
       select 1 from public.student_profile_options
       where kind = 'angkatan' and value = new.angkatan and is_active
     ) then
    raise exception 'Pilih angkatan/semester dari daftar Administrator.'
      using errcode = '22023';
  end if;
  if (tg_op = 'INSERT' or new.kelas is distinct from old.kelas)
     and new.kelas <> ''
     and not exists (
       select 1 from public.student_profile_options
       where kind = 'kelas' and value = new.kelas and is_active
     ) then
    raise exception 'Pilih kode kelas dari daftar Administrator.'
      using errcode = '22023';
  end if;
  return new;
end;
$$;

drop trigger if exists validate_student_academic_options on public.profiles;
create trigger validate_student_academic_options
before insert or update of prodi, angkatan, kelas on public.profiles
for each row execute function public.validate_student_academic_options();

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
  if not found or not v_profile.is_active or v_profile.role <> 'mhs'
     or v_profile.nim = '' or v_profile.prodi = '' or v_profile.angkatan = ''
     or v_profile.kelas = '' or v_profile.alamat = ''
     or v_profile.photo_path = '' or v_profile.ktm_path = '' then
    raise exception 'Lengkapi profil aktif dan unggah foto profil serta KTM sebelum meminjam.'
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
    user_id, item_id, item_name, item_code, borrower_name, nim, prodi,
    status, started_at, due_at, note
  ) values (
    v_uid, v_item.id, v_item.name, v_item.code, v_profile.name,
    v_profile.nim, v_profile.prodi, 'pending', null, null, v_item.return_note
  ) returning id into v_loan_id;
  return v_loan_id;
end;
$$;
