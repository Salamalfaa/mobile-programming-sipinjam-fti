alter table public.profiles
  add column if not exists deactivation_reason text not null default '';

drop function if exists public.set_profile_active(uuid, boolean);

create function public.set_profile_active(
  p_profile_id uuid,
  p_active boolean,
  p_reason text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_profile public.profiles%rowtype;
  v_reason text := coalesce(trim(p_reason), '');
begin
  if not public.current_user_is_admin() then
    raise exception 'Fitur ini hanya untuk administrator.'
      using errcode = '42501';
  end if;
  if p_profile_id = auth.uid() then
    raise exception 'Akun administrator yang sedang digunakan tidak dapat diubah.'
      using errcode = '22023';
  end if;
  if not p_active and (v_reason = '' or char_length(v_reason) > 500) then
    raise exception 'Alasan penonaktifan wajib diisi maksimal 500 karakter.'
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
      deactivation_reason = case when p_active then '' else v_reason end,
      activation_notice_pending = p_active and not v_profile.is_active,
      updated_at = now()
  where id = p_profile_id;
end;
$$;

revoke all on function public.set_profile_active(uuid, boolean, text)
  from public, anon;
grant execute on function public.set_profile_active(uuid, boolean, text)
  to authenticated;
