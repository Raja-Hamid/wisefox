-- Signup trigger and profile row access.
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

insert into auth.users (id, email, raw_user_meta_data)
values
  ('a0000000-0000-4000-8000-00000000000a', 'alice@test.local', '{"first_name": "Alice", "last_name": "Anders"}'),
  ('b0000000-0000-4000-8000-00000000000b', 'bob@test.local', '{"first_name": "Bob", "last_name": "Brown"}'),
  ('c0000000-0000-4000-8000-00000000000c', 'nometa@test.local', '{}'),
  ('d0000000-0000-4000-8000-00000000000d', 'oauth@test.local', '{"given_name": "Gina", "family_name": "Google"}');

select results_eq(
  $$select email, first_name, last_name, currency, avatar_path from public.profiles where id = 'a0000000-0000-4000-8000-00000000000a'$$,
  $$values ('alice@test.local'::text, 'Alice'::text, 'Anders'::text, 'PKR'::text, null::text)$$,
  'signup trigger creates the profile from raw_user_meta_data with currency PKR'
);

select results_eq(
  $$select first_name, last_name from public.profiles where id = 'c0000000-0000-4000-8000-00000000000c'$$,
  $$values (null::text, null::text)$$,
  'signup without names still creates a profile'
);

select results_eq(
  $$select first_name, last_name from public.profiles where id = 'd0000000-0000-4000-8000-00000000000d'$$,
  $$values ('Gina'::text, 'Google'::text)$$,
  'OAuth given_name/family_name are used as a fallback'
);

-- Act as Alice.
set local role authenticated;
set local request.jwt.claims to '{"sub": "a0000000-0000-4000-8000-00000000000a", "role": "authenticated"}';

select results_eq(
  $$select id from public.profiles$$,
  $$values ('a0000000-0000-4000-8000-00000000000a'::uuid)$$,
  'a user sees only their own profile'
);

select results_eq(
  $$update public.profiles set first_name = 'Alicia', currency = 'USD' where id = 'a0000000-0000-4000-8000-00000000000a' returning first_name, currency$$,
  $$values ('Alicia'::text, 'USD'::text)$$,
  'a user can update their own profile'
);

select is_empty(
  $$update public.profiles set first_name = 'Hacked' where id = 'b0000000-0000-4000-8000-00000000000b' returning id$$,
  'a user cannot update another profile'
);

select throws_ok(
  $$update public.profiles set email = 'x@test.local' where id = 'a0000000-0000-4000-8000-00000000000a'$$,
  '42501', null,
  'a user cannot change their profile email'
);

select throws_ok(
  $$insert into public.profiles (id, email) values ('a0000000-0000-4000-8000-00000000000a', 'dup@test.local')$$,
  '42501', null,
  'a user cannot insert profiles'
);

reset role;

select is(
  (select first_name from public.profiles where id = 'b0000000-0000-4000-8000-00000000000b'),
  'Bob',
  'the other profile is unchanged'
);

select * from finish();
rollback;
