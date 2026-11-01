insert into public.profiles (
  id,
  email,
  name,
  role,
  school_email,
  school_email_verified
)
select
  u.id,
  coalesce(u.email, ''),
  coalesce(u.raw_user_meta_data ->> 'name', ''),
  case
    when u.raw_app_meta_data ->> 'role' = 'admin' then 'admin'
    else 'mhs'
  end,
  case
    when u.raw_user_meta_data ->> 'school_email_verification' is distinct from 'true'
      and lower(coalesce(u.email, '')) ~ '@([a-z0-9-]+\.)*sch\.id$'
      then lower(u.email)
    else null
  end,
  u.raw_user_meta_data ->> 'school_email_verification' is distinct from 'true'
    and u.email_confirmed_at is not null
    and lower(coalesce(u.email, '')) ~ '@([a-z0-9-]+\.)*sch\.id$'
from auth.users u
where not exists (
  select 1
  from public.profiles p
  where p.id = u.id
)
on conflict (id) do nothing;
