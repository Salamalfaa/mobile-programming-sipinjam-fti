create extension if not exists pg_net with schema extensions;
create extension if not exists supabase_vault with schema vault;

create table if not exists public.push_device_tokens (
  token text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  platform text not null default 'android' check (platform = 'android'),
  enabled boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists push_device_tokens_user_enabled_idx
  on public.push_device_tokens (user_id, enabled);

alter table public.push_device_tokens enable row level security;

drop policy if exists "Users can read their own push devices"
  on public.push_device_tokens;
create policy "Users can read their own push devices"
  on public.push_device_tokens for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Users can register their own push devices"
  on public.push_device_tokens;
create policy "Users can register their own push devices"
  on public.push_device_tokens for insert to authenticated
  with check (user_id = (select auth.uid()));

drop policy if exists "Users can update their own push devices"
  on public.push_device_tokens;
create policy "Users can update their own push devices"
  on public.push_device_tokens for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists "Users can remove their own push devices"
  on public.push_device_tokens;
create policy "Users can remove their own push devices"
  on public.push_device_tokens for delete to authenticated
  using (user_id = (select auth.uid()));

revoke all on public.push_device_tokens from anon;
grant select, insert, update, delete on public.push_device_tokens to authenticated;

create or replace function public.dispatch_loan_push_notification()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  function_url text;
  webhook_secret text;
begin
  if tg_op = 'UPDATE' and old.status is not distinct from new.status then
    return new;
  end if;

  select decrypted_secret
    into function_url
    from vault.decrypted_secrets
    where name = 'push_function_url'
    limit 1;

  select decrypted_secret
    into webhook_secret
    from vault.decrypted_secrets
    where name = 'push_webhook_secret'
    limit 1;

  if function_url is null or webhook_secret is null then
    raise warning 'Loan push secrets are missing from Supabase Vault.';
    return new;
  end if;

  perform net.http_post(
    url := function_url,
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-secret', webhook_secret
    ),
    body := jsonb_build_object(
      'type', tg_op,
      'table', tg_table_name,
      'schema', tg_table_schema,
      'record', to_jsonb(new),
      'old_record', case when tg_op = 'UPDATE' then to_jsonb(old) else null end
    )
  );

  return new;
end;
$$;

revoke all on function public.dispatch_loan_push_notification()
  from public, anon, authenticated;

drop trigger if exists dispatch_loan_push_notification on public.loans;
create trigger dispatch_loan_push_notification
  after insert or update of status on public.loans
  for each row execute function public.dispatch_loan_push_notification();
