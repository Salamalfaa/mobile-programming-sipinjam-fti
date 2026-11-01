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
    raise exception 'Silakan masuk sebelum menghubungkan email sekolah.'
      using errcode = '42501';
  end if;
  if v_email !~ '^[^@\s]+@([a-z0-9-]+\.)*sch\.id$' then
    raise exception 'Email sekolah harus menggunakan domain .sch.id.'
      using errcode = '22023';
  end if;
  if not exists (
    select 1 from public.profiles
    where id = v_uid and role = 'mhs'
  ) then
    raise exception 'Fitur ini hanya untuk akun mahasiswa.'
      using errcode = '42501';
  end if;
  if exists (
    select 1 from auth.users
    where lower(email) = v_email and id <> v_uid
  ) then
    raise exception 'Email sekolah sudah digunakan oleh akun lain.'
      using errcode = '23505';
  end if;
  if exists (
    select 1 from public.profiles
    where school_email = v_email
      and school_email_verified
      and id <> v_uid
  ) then
    raise exception 'Email sekolah sudah terhubung ke akun lain.'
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
    raise exception 'Email sekolah sedang diverifikasi untuk akun lain.'
      using errcode = '23505';
  end if;

  update public.profiles
    set pending_school_email = v_email, updated_at = now()
    where id = v_uid;
end;
$$;
