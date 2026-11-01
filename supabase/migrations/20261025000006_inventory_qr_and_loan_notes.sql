create table if not exists public.inventory_qr_tokens (
  item_id uuid primary key references public.inventory_items (id) on delete cascade,
  token uuid not null unique default gen_random_uuid(),
  created_at timestamptz not null default now()
);

alter table public.inventory_qr_tokens enable row level security;
revoke all on public.inventory_qr_tokens from public, anon, authenticated;

create or replace function public.create_inventory_qr_token()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.inventory_qr_tokens (item_id)
    values (new.id)
    on conflict (item_id) do nothing;
  return new;
end;
$$;

revoke all on function public.create_inventory_qr_token() from public, anon, authenticated;

drop trigger if exists inventory_items_create_qr_token on public.inventory_items;
create trigger inventory_items_create_qr_token
  after insert on public.inventory_items
  for each row execute function public.create_inventory_qr_token();

insert into public.inventory_qr_tokens (item_id)
  select id from public.inventory_items
  on conflict (item_id) do nothing;

create or replace function public.get_inventory_qr_token(p_item_id uuid)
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

  select q.token::text into v_token
    from public.inventory_qr_tokens q
    join public.inventory_items i on i.id = q.item_id
    where q.item_id = p_item_id and i.active;
  if v_token is null then
    raise exception 'QR barang tidak ditemukan atau barang tidak aktif.'
      using errcode = 'P0002';
  end if;
  return v_token;
end;
$$;

drop function if exists public.request_loan(uuid);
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

create or replace function public.set_loan_note(
  p_loan_id uuid,
  p_note text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.current_user_is_admin() then
    raise exception 'Fitur ini hanya untuk administrator.' using errcode = '42501';
  end if;
  if char_length(coalesce(p_note, '')) > 1000 then
    raise exception 'Catatan maksimal 1000 karakter.' using errcode = '22023';
  end if;

  update public.loans
    set note = trim(coalesce(p_note, ''))
    where id = p_loan_id;
  if not found then
    raise exception 'Data peminjaman tidak ditemukan.' using errcode = 'P0002';
  end if;
end;
$$;

revoke all on function public.get_inventory_qr_token(uuid) from public, anon;
revoke all on function public.request_loan(uuid, text) from public, anon;
revoke all on function public.set_loan_note(uuid, text) from public, anon;

grant execute on function public.get_inventory_qr_token(uuid) to authenticated;
grant execute on function public.request_loan(uuid, text) to authenticated;
grant execute on function public.set_loan_note(uuid, text) to authenticated;
