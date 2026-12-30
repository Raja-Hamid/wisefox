-- profiles: one row per auth user, created by the handle_new_user() trigger.
-- Replaces the old client-inserted public.users table.

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  email text,
  first_name text,
  last_name text,
  avatar_path text,
  currency text not null default 'PKR',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_currency_format check (currency ~ '^[A-Z]{3}$'),
  constraint profiles_first_name_length check (char_length(first_name) <= 100),
  constraint profiles_last_name_length check (char_length(last_name) <= 100)
);

comment on table public.profiles is 'Per-user profile. Created by handle_new_user(); clients may only read and update their own row.';
comment on column public.profiles.currency is 'ISO 4217 display currency. No conversion is done.';
comment on column public.profiles.avatar_path is 'Object path inside the avatars bucket, under the <user id>/ folder.';

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- Row level security: own row only. There is no insert or delete policy:
-- rows are created by the signup trigger and removed by the auth.users cascade.
alter table public.profiles enable row level security;

create policy "profiles_select_own"
  on public.profiles
  for select
  to authenticated
  using ((select auth.uid()) = id);

create policy "profiles_update_own"
  on public.profiles
  for update
  to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- Privileges: replace the broad Data API defaults with exactly what the app needs.
-- id and email are not client-updatable.
revoke all on table public.profiles from anon, authenticated;
grant select on table public.profiles to authenticated;
grant update (first_name, last_name, avatar_path, currency) on table public.profiles to authenticated;

-- Creates the profile row for every new auth user. Names come from the
-- signUp(data: {first_name, last_name}) metadata, falling back to the
-- given_name/family_name claims that OAuth providers send.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email, first_name, last_name)
  values (
    new.id,
    new.email,
    nullif(trim(coalesce(new.raw_user_meta_data ->> 'first_name', new.raw_user_meta_data ->> 'given_name')), ''),
    nullif(trim(coalesce(new.raw_user_meta_data ->> 'last_name', new.raw_user_meta_data ->> 'family_name')), '')
  );
  return new;
end;
$$;

revoke execute on function public.handle_new_user() from public, anon, authenticated;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
