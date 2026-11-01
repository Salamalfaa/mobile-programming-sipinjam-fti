alter table public.profiles
  add column if not exists last_seen_at timestamptz;

create or replace function public.record_my_presence()
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_last_seen timestamptz;
begin
  if v_uid is null then
    raise exception 'Silakan masuk untuk memperbarui status kehadiran.'
      using errcode = '42501';
  end if;

  update public.profiles
    set last_seen_at = now()
    where id = v_uid
    returning last_seen_at into v_last_seen;

  if not found then
    raise exception 'Profil akun tidak ditemukan.';
  end if;

  return v_last_seen;
end;
$$;

revoke all on function public.record_my_presence() from public, anon;
grant execute on function public.record_my_presence() to authenticated;
