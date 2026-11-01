create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text not null default '',
  name text not null default '',
  role text not null default 'mhs' check (role in ('admin', 'mhs')),
  nim text not null default '',
  prodi text not null default '',
  angkatan text not null default '',
  kelas text not null default '',
  alamat text not null default '',
  photo_path text not null default '',
  ktm_path text not null default '',
  school_email text,
  school_email_verified boolean not null default false,
  pending_school_email text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create unique index if not exists profiles_school_email_unique
  on public.profiles (school_email)
  where school_email is not null and school_email_verified;

create table if not exists public.school_email_verifications (
  email text primary key,
  owner_id uuid not null references auth.users (id) on delete cascade,
  expires_at timestamptz not null,
  created_at timestamptz not null default now(),
  check (lower(email) ~ '@([a-z0-9-]+\.)*sch\.id$')
);

alter table public.school_email_verifications enable row level security;
revoke all on public.school_email_verifications from public, anon, authenticated;
grant all on public.school_email_verifications to service_role;

create table if not exists public.inventory_items (
  id uuid primary key default gen_random_uuid(),
  emoji text not null default '📦',
  name text not null,
  code text not null unique,
  category text not null default 'Umum',
  total integer not null check (total > 0),
  available integer not null check (available >= 0 and available <= total),
  duration_minutes integer not null check (duration_minutes between 5 and 1440),
  return_note text not null default '',
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.loans (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete restrict,
  item_id uuid not null references public.inventory_items (id) on delete restrict,
  item_name text not null,
  item_code text not null,
  borrower_name text not null,
  nim text not null,
  prodi text not null,
  status text not null default 'active' check (status in ('active', 'returned')),
  started_at timestamptz not null default now(),
  due_at timestamptz not null,
  returned_at timestamptz,
  returned_by uuid references auth.users (id),
  note text not null default '',
  created_at timestamptz not null default now()
);

create index if not exists loans_user_id_started_at_idx
  on public.loans (user_id, started_at desc);
create index if not exists loans_item_id_status_idx
  on public.loans (item_id, status);

create or replace function public.current_user_is_admin()
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce((auth.jwt() -> 'app_metadata' ->> 'role') = 'admin', false);
$$;

create or replace function public.create_profile_for_auth_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (
    id, email, name, role, school_email, school_email_verified
  )
  values (
    new.id,
    coalesce(new.email, ''),
    coalesce(new.raw_user_meta_data ->> 'name', ''),
    case
      when new.raw_app_meta_data ->> 'role' = 'admin' then 'admin'
      else 'mhs'
    end,
    case
      when new.raw_user_meta_data ->> 'school_email_verification' is distinct from 'true'
        and lower(coalesce(new.email, '')) ~ '@([a-z0-9-]+\.)*sch\.id$'
        then lower(new.email)
      else null
    end,
    new.raw_user_meta_data ->> 'school_email_verification' is distinct from 'true'
      and new.email_confirmed_at is not null
      and lower(coalesce(new.email, '')) ~ '@([a-z0-9-]+\.)*sch\.id$'
  )
  on conflict (id) do update
    set email = excluded.email,
        name = case when excluded.name = '' then public.profiles.name else excluded.name end,
        school_email = excluded.school_email,
        school_email_verified = excluded.school_email_verified,
        updated_at = now();
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.create_profile_for_auth_user();

create or replace function public.sync_profile_auth_email()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_is_school_email boolean :=
    new.raw_user_meta_data ->> 'school_email_verification' is distinct from 'true'
    and lower(coalesce(new.email, '')) ~ '@([a-z0-9-]+\.)*sch\.id$';
begin
  update public.profiles
    set email = coalesce(new.email, ''),
        school_email = case
          when v_is_school_email then lower(new.email)
          else school_email
        end,
        school_email_verified = case
          when v_is_school_email then new.email_confirmed_at is not null
          else school_email_verified
        end,
        pending_school_email = case
          when v_is_school_email
            and new.email_confirmed_at is not null
            and pending_school_email = lower(new.email) then null
          else pending_school_email
        end,
        updated_at = now()
    where id = new.id;
  return new;
end;
$$;

drop trigger if exists on_auth_user_email_changed on auth.users;
create trigger on_auth_user_email_changed
  after update of email, email_confirmed_at on auth.users
  for each row
  when (
    old.email is distinct from new.email
    or old.email_confirmed_at is distinct from new.email_confirmed_at
  )
  execute function public.sync_profile_auth_email();

update public.profiles p
  set school_email = lower(u.email),
      school_email_verified = true,
      updated_at = now()
  from auth.users u
  where p.id = u.id
    and u.raw_user_meta_data ->> 'school_email_verification' is distinct from 'true'
    and u.email_confirmed_at is not null
    and lower(coalesce(u.email, '')) ~ '@([a-z0-9-]+\.)*sch\.id$';

create or replace function public.request_school_email_verification(p_email text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_email text := lower(trim(coalesce(p_email, '')));
  v_owner uuid;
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
       or public.school_email_verifications.expires_at <= now()
  returning owner_id into v_owner;
  if not found then
    raise exception 'Email sekolah sedang diverifikasi untuk akun lain.'
      using errcode = '23505';
  end if;

  update public.profiles
    set pending_school_email = v_email, updated_at = now()
    where id = v_uid;
end;
$$;

create or replace function public.cancel_school_email_verification()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Silakan masuk kembali.' using errcode = '42501';
  end if;
  delete from public.school_email_verifications
    where owner_id = v_uid;
  update public.profiles
    set pending_school_email = null, updated_at = now()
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
  if not exists (
    select 1 from auth.users
    where id = p_verified_user_id
      and lower(email) = v_email
      and email_confirmed_at is not null
  ) then
    raise exception 'Alamat email belum berhasil diverifikasi.'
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
    if found then
      return v_owner;
    end if;
    raise exception 'Permintaan verifikasi tidak ditemukan atau sudah kedaluwarsa.'
      using errcode = 'P0002';
  end if;
  if not exists (
    select 1 from public.profiles
    where id = v_owner and role = 'mhs'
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

revoke all on function public.request_school_email_verification(text)
  from public, anon;
revoke all on function public.cancel_school_email_verification()
  from public, anon;
revoke all on function public.complete_school_email_verification(text, uuid)
  from public, anon, authenticated;
grant execute on function public.request_school_email_verification(text)
  to authenticated;
grant execute on function public.cancel_school_email_verification()
  to authenticated;
grant execute on function public.complete_school_email_verification(text, uuid)
  to service_role;

alter table public.profiles enable row level security;
alter table public.inventory_items enable row level security;
alter table public.loans enable row level security;

drop policy if exists "Users can read own profile and admins can read all" on public.profiles;
create policy "Users can read own profile and admins can read all"
  on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select public.current_user_is_admin()));

drop policy if exists "Students can update their own profile" on public.profiles;
create policy "Students can update their own profile"
  on public.profiles for update to authenticated
  using (id = (select auth.uid()) and role = 'mhs')
  with check (id = (select auth.uid()) and role = 'mhs');

revoke update on public.profiles from anon, authenticated;
grant update (
  name, nim, prodi, angkatan, kelas, alamat,
  photo_path, ktm_path, pending_school_email, updated_at
)
  on public.profiles to authenticated;

drop policy if exists "Authenticated users can read active inventory" on public.inventory_items;
create policy "Authenticated users can read active inventory"
  on public.inventory_items for select to authenticated
  using (active or (select public.current_user_is_admin()));

drop policy if exists "Admins can manage inventory" on public.inventory_items;
create policy "Admins can manage inventory"
  on public.inventory_items for all to authenticated
  using ((select public.current_user_is_admin()))
  with check ((select public.current_user_is_admin()));

drop policy if exists "Users can read their loans and admins can read all" on public.loans;
create policy "Verified students can read their loans and admins can read all"
  on public.loans for select to authenticated
  using (
    (select public.current_user_is_admin())
    or (
      user_id = (select auth.uid())
      and exists (
        select 1
        from public.profiles
        where id = (select auth.uid())
          and school_email_verified
      )
    )
  );

revoke all on public.profiles, public.inventory_items, public.loans from anon;
grant select on public.profiles, public.inventory_items, public.loans to authenticated;
grant insert, update, delete on public.inventory_items to authenticated;

create or replace function public.save_inventory_item(
  p_id uuid,
  p_emoji text,
  p_name text,
  p_code text,
  p_category text,
  p_total integer,
  p_duration_minutes integer,
  p_return_note text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_id uuid;
  v_borrowed integer;
begin
  if not public.current_user_is_admin() then
    raise exception 'Fitur ini hanya untuk administrator.' using errcode = '42501';
  end if;
  if nullif(trim(p_name), '') is null
     or nullif(trim(p_code), '') is null
     or p_total < 1
     or p_duration_minutes not between 5 and 1440 then
    raise exception 'Data inventaris tidak valid.' using errcode = '22023';
  end if;

  if p_id is null then
    insert into public.inventory_items (
      emoji, name, code, category, total, available,
      duration_minutes, return_note
    ) values (
      coalesce(nullif(trim(p_emoji), ''), '📦'),
      trim(p_name),
      trim(p_code),
      coalesce(nullif(trim(p_category), ''), 'Umum'),
      p_total,
      p_total,
      p_duration_minutes,
      coalesce(p_return_note, '')
    )
    returning id into v_id;
    return v_id;
  end if;

  select total - available into v_borrowed
    from public.inventory_items
    where id = p_id
    for update;
  if not found then
    raise exception 'Barang inventaris tidak ditemukan.' using errcode = 'P0002';
  end if;
  if p_total < v_borrowed then
    raise exception 'Jumlah total tidak boleh lebih kecil dari barang yang sedang dipinjam.'
      using errcode = '22023';
  end if;

  update public.inventory_items
    set emoji = coalesce(nullif(trim(p_emoji), ''), '📦'),
        name = trim(p_name),
        code = trim(p_code),
        category = coalesce(nullif(trim(p_category), ''), 'Umum'),
        total = p_total,
        available = p_total - v_borrowed,
        duration_minutes = p_duration_minutes,
        return_note = coalesce(p_return_note, ''),
        updated_at = now()
    where id = p_id;
  return p_id;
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
  if not found
     or v_profile.role <> 'mhs'
     or v_profile.nim = ''
     or v_profile.prodi = ''
     or v_profile.angkatan = ''
     or v_profile.kelas = ''
     or v_profile.alamat = ''
     or v_profile.photo_path = ''
     or v_profile.ktm_path = '' then
    raise exception 'Lengkapi profil dan unggah KTM sebelum meminjam.'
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
    due_at, note
  ) values (
    v_uid, v_item.id, v_item.name, v_item.code, v_profile.name,
    v_profile.nim, v_profile.prodi,
    now() + make_interval(mins => v_item.duration_minutes),
    v_item.return_note
  ) returning id into v_loan_id;
  return v_loan_id;
end;
$$;

create or replace function public.mark_loan_returned(p_loan_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_loan public.loans%rowtype;
  v_item public.inventory_items%rowtype;
begin
  if not public.current_user_is_admin() then
    raise exception 'Fitur ini hanya untuk administrator.' using errcode = '42501';
  end if;
  select * into v_loan from public.loans where id = p_loan_id for update;
  if not found or v_loan.status <> 'active' then
    raise exception 'Peminjaman aktif tidak ditemukan.' using errcode = '23514';
  end if;
  select * into v_item from public.inventory_items where id = v_loan.item_id for update;
  if not found or v_item.available >= v_item.total then
    raise exception 'Kuota inventaris tidak konsisten.' using errcode = '23514';
  end if;

  update public.loans
    set status = 'returned', returned_at = now(), returned_by = auth.uid()
    where id = p_loan_id;
  update public.inventory_items
    set available = available + 1, updated_at = now()
    where id = v_item.id;
end;
$$;

revoke all on function public.save_inventory_item(uuid, text, text, text, text, integer, integer, text) from public, anon;
revoke all on function public.request_loan(uuid) from public, anon;
revoke all on function public.mark_loan_returned(uuid) from public, anon;
grant execute on function public.save_inventory_item(uuid, text, text, text, text, integer, integer, text) to authenticated;
grant execute on function public.request_loan(uuid) to authenticated;
grant execute on function public.mark_loan_returned(uuid) to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'student-documents',
  'student-documents',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Users can read their documents and admins can review" on storage.objects;
create policy "Users can read their documents and admins can review"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'student-documents'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or (select public.current_user_is_admin())
    )
  );

drop policy if exists "Users can upload their own documents" on storage.objects;
create policy "Users can upload their own documents"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'student-documents'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and coalesce((metadata ->> 'size')::bigint, 0) < 5242880
  );

drop policy if exists "Users can replace their own documents" on storage.objects;
create policy "Users can replace their own documents"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'student-documents'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'student-documents'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and coalesce((metadata ->> 'size')::bigint, 0) < 5242880
  );

do $$
declare
  v_table text;
begin
  foreach v_table in array array['profiles', 'inventory_items', 'loans'] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = v_table
    ) then
      execute format('alter publication supabase_realtime add table public.%I', v_table);
    end if;
  end loop;
end;
$$;
