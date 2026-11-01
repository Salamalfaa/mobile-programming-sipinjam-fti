alter table public.inventory_items
  add column if not exists image_url text not null default '';

insert into storage.buckets (
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
)
values (
  'inventory-images',
  'inventory-images',
  true,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Anyone can view inventory images" on storage.objects;
create policy "Anyone can view inventory images"
  on storage.objects for select
  using (bucket_id = 'inventory-images');

drop policy if exists "Admins can upload inventory images" on storage.objects;
create policy "Admins can upload inventory images"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'inventory-images'
    and (select public.current_user_is_admin())
  );

drop policy if exists "Admins can update inventory images" on storage.objects;
create policy "Admins can update inventory images"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'inventory-images'
    and (select public.current_user_is_admin())
  )
  with check (
    bucket_id = 'inventory-images'
    and (select public.current_user_is_admin())
  );

drop policy if exists "Admins can delete inventory images" on storage.objects;
create policy "Admins can delete inventory images"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'inventory-images'
    and (select public.current_user_is_admin())
  );

drop function if exists public.save_inventory_item(
  uuid, text, text, text, text, integer, integer, text
);

create function public.save_inventory_item(
  p_id uuid,
  p_emoji text,
  p_name text,
  p_code text,
  p_category text,
  p_total integer,
  p_duration_minutes integer,
  p_return_note text,
  p_image_url text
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
     or p_duration_minutes not between 5 and 1440
     or char_length(coalesce(p_image_url, '')) > 2048 then
    raise exception 'Data inventaris tidak valid.' using errcode = '22023';
  end if;

  if p_id is null then
    insert into public.inventory_items (
      emoji, name, code, category, total, available,
      duration_minutes, return_note, image_url
    ) values (
      coalesce(nullif(trim(p_emoji), ''), '📦'),
      trim(p_name),
      trim(p_code),
      coalesce(nullif(trim(p_category), ''), 'Umum'),
      p_total,
      p_total,
      p_duration_minutes,
      coalesce(p_return_note, ''),
      coalesce(trim(p_image_url), '')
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
        image_url = coalesce(trim(p_image_url), ''),
        updated_at = now()
    where id = p_id;
  return p_id;
end;
$$;

revoke all on function public.save_inventory_item(
  uuid, text, text, text, text, integer, integer, text, text
) from public, anon;
grant execute on function public.save_inventory_item(
  uuid, text, text, text, text, integer, integer, text, text
) to authenticated;
