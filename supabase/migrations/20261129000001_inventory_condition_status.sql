alter table public.inventory_items
  add column if not exists condition_status text not null default 'baik';

update public.inventory_items
set condition_status = 'baik'
where condition_status not in ('baik', 'perlu_diperiksa', 'perlu_perbaikan');

alter table public.inventory_items
  alter column condition_status set default 'baik',
  alter column condition_status set not null;

alter table public.inventory_items
  drop constraint if exists inventory_items_condition_status_check;

alter table public.inventory_items
  add constraint inventory_items_condition_status_check
  check (condition_status in ('baik', 'perlu_diperiksa', 'perlu_perbaikan'));

drop function if exists public.save_inventory_item(
  uuid, text, text, text, text, integer, integer, text, text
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
  p_image_url text,
  p_condition_status text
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
     or char_length(coalesce(p_image_url, '')) > 2048
     or coalesce(p_condition_status, '') not in (
       'baik', 'perlu_diperiksa', 'perlu_perbaikan'
     ) then
    raise exception 'Data inventaris tidak valid.' using errcode = '22023';
  end if;

  if p_id is null then
    insert into public.inventory_items (
      emoji, name, code, category, condition_status, total, available,
      duration_minutes, return_note, image_url
    ) values (
      coalesce(nullif(trim(p_emoji), ''), '📦'),
      trim(p_name),
      trim(p_code),
      coalesce(nullif(trim(p_category), ''), 'Umum'),
      p_condition_status,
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
    raise exception
      'Jumlah total tidak boleh lebih kecil dari barang yang sedang dipinjam.'
      using errcode = '22023';
  end if;

  update public.inventory_items
  set emoji = coalesce(nullif(trim(p_emoji), ''), '📦'),
      name = trim(p_name),
      code = trim(p_code),
      category = coalesce(nullif(trim(p_category), ''), 'Umum'),
      condition_status = p_condition_status,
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
  uuid, text, text, text, text, integer, integer, text, text, text
) from public, anon;
grant execute on function public.save_inventory_item(
  uuid, text, text, text, text, integer, integer, text, text, text
) to authenticated;
