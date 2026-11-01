alter table public.profiles
  add column if not exists is_active boolean not null default true,
  add column if not exists display_preferences jsonb not null default '{}'::jsonb;

alter table public.loans
  alter column started_at drop not null,
  alter column due_at drop not null;

alter table public.loans
  drop constraint if exists loans_status_check;

alter table public.loans
  add constraint loans_status_check
  check (status in ('pending', 'approved', 'active', 'returned', 'rejected'));

create table if not exists public.loan_qr_tokens (
  loan_id uuid primary key references public.loans (id) on delete cascade,
  token uuid not null unique default gen_random_uuid(),
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);

alter table public.loan_qr_tokens enable row level security;
revoke all on public.loan_qr_tokens from public, anon;
grant select on public.loan_qr_tokens to authenticated;

drop policy if exists "Admins can read loan confirmation QR tokens"
  on public.loan_qr_tokens;
create policy "Admins can read loan confirmation QR tokens"
  on public.loan_qr_tokens for select to authenticated
  using ((select public.current_user_is_admin()));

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
    raise exception 'Akun administrator yang sedang digunakan tidak dapat dinonaktifkan.'
      using errcode = '22023';
  end if;

  select * into v_profile
    from public.profiles
    where id = p_profile_id
    for update;
  if not found or v_profile.role <> 'mhs' then
    raise exception 'Akun mahasiswa tidak ditemukan.' using errcode = 'P0002';
  end if;
  if not p_active and exists (
    select 1
      from public.loans
      where user_id = p_profile_id
        and status in ('pending', 'approved', 'active')
  ) then
    raise exception 'Akun masih memiliki peminjaman yang belum selesai.'
      using errcode = '23514';
  end if;

  update public.profiles
    set is_active = p_active,
        updated_at = now()
    where id = p_profile_id;
end;
$$;

create or replace function public.save_display_preferences(p_preferences jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'Silakan masuk untuk menyimpan preferensi.'
      using errcode = '42501';
  end if;
  if jsonb_typeof(p_preferences) <> 'object'
     or pg_catalog.octet_length(p_preferences::text) > 8192 then
    raise exception 'Preferensi tampilan tidak valid.' using errcode = '22023';
  end if;

  update public.profiles
    set display_preferences = p_preferences,
        updated_at = now()
    where id = auth.uid();
  if not found then
    raise exception 'Profil tidak ditemukan.' using errcode = 'P0002';
  end if;
end;
$$;

create or replace function public.request_loan(p_item_id uuid)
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
  if v_uid is null
     or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', 'mhs') <> 'mhs' then
    raise exception 'Peminjaman hanya untuk akun mahasiswa.' using errcode = '42501';
  end if;

  select * into v_profile from public.profiles where id = v_uid for update;
  if not found or not v_profile.is_active
     or v_profile.role <> 'mhs'
     or v_profile.nim = ''
     or v_profile.prodi = ''
     or v_profile.angkatan = ''
     or v_profile.kelas = ''
     or v_profile.alamat = ''
     or v_profile.ktm_path = '' then
    raise exception 'Lengkapi profil aktif dan unggah KTM sebelum meminjam.'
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

create or replace function public.approve_loan(p_loan_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_loan public.loans%rowtype;
  v_token uuid;
begin
  if not public.current_user_is_admin() then
    raise exception 'Fitur ini hanya untuk administrator.' using errcode = '42501';
  end if;
  select * into v_loan from public.loans where id = p_loan_id for update;
  if not found or v_loan.status not in ('pending', 'approved') then
    raise exception 'Pengajuan peminjaman tidak ditemukan.' using errcode = '23514';
  end if;
  if v_loan.status = 'pending' then
    update public.loans set status = 'approved' where id = p_loan_id;
  end if;

  insert into public.loan_qr_tokens (loan_id, expires_at)
    values (p_loan_id, now() + interval '15 minutes')
    on conflict (loan_id) do update
      set token = gen_random_uuid(),
          expires_at = now() + interval '15 minutes',
          created_at = now()
    returning token into v_token;
  return v_token::text;
end;
$$;

create or replace function public.get_loan_qr_token(p_loan_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_token text;
begin
  if not public.current_user_is_admin() then
    raise exception 'Fitur ini hanya untuk administrator.' using errcode = '42501';
  end if;
  select token::text into v_token
    from public.loan_qr_tokens
    where loan_id = p_loan_id and expires_at > now();
  if v_token is null then
    raise exception 'QR kedaluwarsa. Buat QR konfirmasi baru.'
      using errcode = 'P0002';
  end if;
  return v_token;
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
  if v_uid is null
     or coalesce(auth.jwt() -> 'app_metadata' ->> 'role', 'mhs') <> 'mhs' then
    raise exception 'Konfirmasi QR hanya untuk akun mahasiswa.' using errcode = '42501';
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

create or replace function public.reject_loan(p_loan_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_loan public.loans%rowtype;
begin
  if not public.current_user_is_admin() then
    raise exception 'Fitur ini hanya untuk administrator.' using errcode = '42501';
  end if;
  select * into v_loan from public.loans where id = p_loan_id for update;
  if not found or v_loan.status not in ('pending', 'approved') then
    raise exception 'Pengajuan peminjaman tidak ditemukan.' using errcode = '23514';
  end if;
  update public.loans set status = 'rejected' where id = p_loan_id;
  update public.inventory_items
    set available = least(total, available + 1),
        updated_at = now()
    where id = v_loan.item_id;
  delete from public.loan_qr_tokens where loan_id = p_loan_id;
end;
$$;

revoke all on function public.set_profile_active(uuid, boolean)
  from public, anon;
revoke all on function public.save_display_preferences(jsonb)
  from public, anon;
revoke all on function public.request_loan(uuid) from public, anon;
revoke all on function public.approve_loan(uuid) from public, anon;
revoke all on function public.get_loan_qr_token(uuid) from public, anon;
revoke all on function public.confirm_loan_qr(text) from public, anon;
revoke all on function public.reject_loan(uuid) from public, anon;

grant execute on function public.set_profile_active(uuid, boolean)
  to authenticated;
grant execute on function public.save_display_preferences(jsonb)
  to authenticated;
grant execute on function public.request_loan(uuid) to authenticated;
grant execute on function public.approve_loan(uuid) to authenticated;
grant execute on function public.get_loan_qr_token(uuid) to authenticated;
grant execute on function public.confirm_loan_qr(text) to authenticated;
grant execute on function public.reject_loan(uuid) to authenticated;
