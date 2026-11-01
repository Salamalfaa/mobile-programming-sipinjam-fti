alter table public.profiles
  add column if not exists github_username text not null default '',
  add column if not exists activation_notice_pending boolean not null default false;

update public.profiles
set school_email = null,
    school_email_verified = false,
    pending_school_email = null
where school_email is not null
  and lower(school_email) !~ '@([a-z0-9-]+\.)*unhasy\.ac\.id$';

delete from public.school_email_verifications
where lower(email) !~ '@([a-z0-9-]+\.)*unhasy\.ac\.id$';

alter table public.school_email_verifications
  drop constraint if exists school_email_verifications_email_check;
alter table public.school_email_verifications
  add constraint school_email_verifications_email_check
  check (lower(email) ~ '@([a-z0-9-]+\.)*unhasy\.ac\.id$');

create table if not exists public.student_profile_options (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('prodi', 'angkatan', 'kelas')),
  value text not null check (length(trim(value)) between 1 and 100),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (kind, value)
);

alter table public.student_profile_options enable row level security;
revoke all on public.student_profile_options from public, anon, authenticated;
grant select, insert, update, delete on public.student_profile_options to authenticated;

drop policy if exists "Students and admins can read profile options"
  on public.student_profile_options;
create policy "Students and admins can read profile options"
  on public.student_profile_options for select to authenticated
  using (is_active or (select public.current_user_is_admin()));

drop policy if exists "Admins manage student profile options"
  on public.student_profile_options;
create policy "Admins manage student profile options"
  on public.student_profile_options for all to authenticated
  using ((select public.current_user_is_admin()))
  with check ((select public.current_user_is_admin()));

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

create or replace function public.create_profile_for_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_is_campus_email boolean :=
    new.raw_user_meta_data ->> 'school_email_verification' is distinct from 'true'
    and lower(coalesce(new.email, '')) ~ '@([a-z0-9-]+\.)*unhasy\.ac\.id$';
begin
  insert into public.profiles (
    id, email, name, role, school_email, school_email_verified, github_username
  )
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(
      new.raw_user_meta_data ->> 'name',
      new.raw_user_meta_data ->> 'full_name',
      ''
    ),
    case
      when new.raw_app_meta_data ->> 'role' = 'admin' then 'admin'
      else 'mhs'
    end,
    case when v_is_campus_email then lower(new.email) else null end,
    v_is_campus_email and new.email_confirmed_at is not null,
    coalesce(
      new.raw_user_meta_data ->> 'user_name',
      new.raw_user_meta_data ->> 'preferred_username',
      ''
    )
  )
  on conflict (id) do update
    set email = excluded.email,
        name = case
          when excluded.name = '' then public.profiles.name
          else excluded.name
        end,
        github_username = case
          when excluded.github_username = '' then public.profiles.github_username
          else excluded.github_username
        end,
        updated_at = now();
  return new;
end;
$$;

create or replace function public.sync_profile_auth_email()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_is_campus_email boolean :=
    new.raw_user_meta_data ->> 'school_email_verification' is distinct from 'true'
    and lower(coalesce(new.email, '')) ~ '@([a-z0-9-]+\.)*unhasy\.ac\.id$';
begin
  update public.profiles
  set email = coalesce(new.email, ''),
      name = case
        when coalesce(new.raw_user_meta_data ->> 'name', '') <> ''
          then new.raw_user_meta_data ->> 'name'
        when coalesce(new.raw_user_meta_data ->> 'full_name', '') <> ''
          then new.raw_user_meta_data ->> 'full_name'
        else name
      end,
      github_username = coalesce(
        nullif(new.raw_user_meta_data ->> 'user_name', ''),
        nullif(new.raw_user_meta_data ->> 'preferred_username', ''),
        github_username
      ),
      school_email = case
        when v_is_campus_email then lower(new.email)
        else school_email
      end,
      school_email_verified = case
        when v_is_campus_email then new.email_confirmed_at is not null
        else school_email_verified
      end,
      pending_school_email = case
        when v_is_campus_email
          and new.email_confirmed_at is not null
          and pending_school_email = lower(new.email) then null
        else pending_school_email
      end,
      updated_at = now()
  where id = new.id;
  return new;
end;
$$;

update public.profiles p
set github_username = coalesce(
  nullif(u.raw_user_meta_data ->> 'user_name', ''),
  nullif(u.raw_user_meta_data ->> 'preferred_username', ''),
  p.github_username
)
from auth.users u
where p.id = u.id;

create or replace function public.request_school_email_verification(p_email text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_email text := lower(trim(coalesce(p_email, '')));
begin
  if v_uid is null then
    raise exception 'Silakan masuk sebelum menghubungkan email mahasiswa.'
      using errcode = '42501';
  end if;
  if v_email !~ '^[^@\s]+@([a-z0-9-]+\.)*unhasy\.ac\.id$' then
    raise exception 'Gunakan email mahasiswa resmi berdomain unhasy.ac.id.'
      using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.profiles
    where id = v_uid and role = 'mhs' and is_active
  ) then
    raise exception 'Fitur ini hanya untuk akun mahasiswa aktif.'
      using errcode = '42501';
  end if;
  if exists (
    select 1 from auth.users
    where lower(email) = v_email and id <> v_uid
  ) then
    raise exception 'Email mahasiswa sudah digunakan oleh akun lain.'
      using errcode = '23505';
  end if;
  if exists (
    select 1 from public.profiles
    where school_email = v_email
      and school_email_verified
      and id <> v_uid
  ) then
    raise exception 'Email mahasiswa sudah tertaut ke akun lain.'
      using errcode = '23505';
  end if;

  delete from public.school_email_verifications
  where owner_id = v_uid and email <> v_email;

  insert into public.school_email_verifications (email, owner_id, expires_at)
  values (v_email, v_uid, now() + interval '1 hour')
  on conflict (email) do update
    set owner_id = excluded.owner_id,
        expires_at = excluded.expires_at,
        created_at = now()
    where public.school_email_verifications.owner_id = excluded.owner_id
       or public.school_email_verifications.expires_at <= now();
  if not found then
    raise exception 'Email mahasiswa sedang diverifikasi oleh akun lain.'
      using errcode = '23505';
  end if;

  update public.profiles
  set pending_school_email = v_email, updated_at = now()
  where id = v_uid;
end;
$$;

create or replace function public.complete_school_email_verification(
  p_email text,
  p_verified_user_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text := lower(trim(coalesce(p_email, '')));
  v_owner uuid;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Operasi ini hanya boleh dilakukan oleh backend.'
      using errcode = '42501';
  end if;
  if v_email !~ '^[^@\s]+@([a-z0-9-]+\.)*unhasy\.ac\.id$' then
    raise exception 'Email mahasiswa harus berdomain unhasy.ac.id.'
      using errcode = '22023';
  end if;
  if not exists (
    select 1 from auth.users
    where id = p_verified_user_id
      and lower(email) = v_email
      and email_confirmed_at is not null
      and raw_user_meta_data ->> 'school_email_verification' = 'true'
  ) then
    raise exception 'Alamat email mahasiswa belum berhasil diverifikasi.'
      using errcode = '42501';
  end if;

  select owner_id into v_owner
  from public.school_email_verifications
  where email = v_email and expires_at > now()
  for update;
  if not found then
    select id into v_owner
    from public.profiles
    where school_email = v_email and school_email_verified;
    if found then return v_owner; end if;
    raise exception 'Permintaan verifikasi tidak ditemukan atau kedaluwarsa.'
      using errcode = 'P0002';
  end if;
  if not exists (
    select 1 from public.profiles where id = v_owner and role = 'mhs'
  ) then
    raise exception 'Akun mahasiswa pemilik email tidak ditemukan.'
      using errcode = 'P0002';
  end if;

  update public.profiles
  set school_email = v_email,
      school_email_verified = true,
      pending_school_email = null,
      updated_at = now()
  where id = v_owner;
  delete from public.school_email_verifications where owner_id = v_owner;
  return v_owner;
end;
$$;

create or replace function public.admin_update_student_academics(
  p_student_id uuid,
  p_prodi text,
  p_angkatan text,
  p_kelas text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_prodi text := trim(coalesce(p_prodi, ''));
  v_angkatan text := trim(coalesce(p_angkatan, ''));
  v_kelas text := trim(coalesce(p_kelas, ''));
begin
  if not public.current_user_is_admin() then
    raise exception 'Fitur ini hanya untuk administrator.'
      using errcode = '42501';
  end if;
  if not exists (
    select 1 from public.profiles where id = p_student_id and role = 'mhs'
  ) then
    raise exception 'Akun mahasiswa tidak ditemukan.' using errcode = 'P0002';
  end if;
  if v_prodi = '' or v_angkatan = '' or v_kelas = '' then
    raise exception 'Program studi, angkatan/semester, dan kode kelas wajib diisi.'
      using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.student_profile_options
    where kind = 'prodi' and value = v_prodi and is_active
  ) or not exists (
    select 1 from public.student_profile_options
    where kind = 'angkatan' and value = v_angkatan and is_active
  ) or not exists (
    select 1 from public.student_profile_options
    where kind = 'kelas' and value = v_kelas and is_active
  ) then
    raise exception 'Pilih data akademik dari daftar yang sudah disusun.'
      using errcode = '22023';
  end if;

  update public.profiles
  set prodi = v_prodi, angkatan = v_angkatan, kelas = v_kelas,
      updated_at = now()
  where id = p_student_id;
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
  where id = auth.uid() and role = 'mhs' and is_active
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
    raise exception 'Fitur ini hanya untuk administrator.' using errcode = '42501';
  end if;
  if p_profile_id = auth.uid() then
    raise exception 'Akun administrator yang sedang digunakan tidak dapat diubah.'
      using errcode = '22023';
  end if;
  select * into v_profile from public.profiles
  where id = p_profile_id for update;
  if not found or v_profile.role <> 'mhs' then
    raise exception 'Akun mahasiswa tidak ditemukan.' using errcode = 'P0002';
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

revoke all on function public.admin_update_student_academics(uuid, text, text, text)
  from public, anon;
revoke all on function public.consume_activation_notice() from public, anon;
grant execute on function public.admin_update_student_academics(uuid, text, text, text)
  to authenticated;
grant execute on function public.consume_activation_notice() to authenticated;

grant select on public.student_profile_options to authenticated;
grant insert, update, delete on public.student_profile_options to authenticated;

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
