update public.profiles
set school_email = case
      when lower(coalesce(school_email, '')) ~ '@mhs\.unhasy\.ac\.id$'
        then school_email
      else null
    end,
    school_email_verified = case
      when lower(coalesce(school_email, '')) ~ '@mhs\.unhasy\.ac\.id$'
        then school_email_verified
      else false
    end,
    pending_school_email = case
      when lower(coalesce(pending_school_email, '')) ~ '@mhs\.unhasy\.ac\.id$'
        then pending_school_email
      else null
    end
where (school_email is not null
       and lower(school_email) !~ '@mhs\.unhasy\.ac\.id$')
   or (pending_school_email is not null
       and lower(pending_school_email) !~ '@mhs\.unhasy\.ac\.id$');

delete from public.school_email_verifications
where lower(email) !~ '@mhs\.unhasy\.ac\.id$';

alter table public.school_email_verifications
  drop constraint if exists school_email_verifications_email_check;
alter table public.school_email_verifications
  add constraint school_email_verifications_email_check
  check (lower(email) ~ '@mhs\.unhasy\.ac\.id$');

alter table public.profiles
  drop constraint if exists profiles_school_email_domain_check,
  drop constraint if exists profiles_pending_school_email_domain_check;
alter table public.profiles
  add constraint profiles_school_email_domain_check
    check (school_email is null
           or lower(school_email) ~ '@mhs\.unhasy\.ac\.id$'),
  add constraint profiles_pending_school_email_domain_check
    check (pending_school_email is null
           or lower(pending_school_email) ~ '@mhs\.unhasy\.ac\.id$');

create or replace function public.create_profile_for_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_is_campus_email boolean :=
    new.raw_user_meta_data ->> 'school_email_verification' is distinct from 'true'
    and lower(coalesce(new.email, '')) ~ '@mhs\.unhasy\.ac\.id$';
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
    and lower(coalesce(new.email, '')) ~ '@mhs\.unhasy\.ac\.id$';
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
  if v_email !~ '^[^@\s]+@mhs\.unhasy\.ac\.id$' then
    raise exception 'Gunakan email mahasiswa resmi berdomain @mhs.unhasy.ac.id.'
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
  if v_email !~ '^[^@\s]+@mhs\.unhasy\.ac\.id$' then
    raise exception 'Email mahasiswa harus berdomain @mhs.unhasy.ac.id.'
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
