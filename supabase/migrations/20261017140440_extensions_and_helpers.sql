-- Extensions and shared helpers used by every WiseFox table.

-- gen_random_uuid() is built in; pgcrypto provides crypt()/gen_salt() for the local seed.
create extension if not exists pgcrypto with schema extensions;

-- Keeps updated_at current on every UPDATE. Attached per table as a BEFORE UPDATE trigger.
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- Trigger functions are never called directly by clients.
revoke execute on function public.set_updated_at() from public, anon, authenticated;
