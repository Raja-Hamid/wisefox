-- Deleting a user cascades to every child row; delete_my_account() deletes only the caller.
begin;
create extension if not exists pgtap with schema extensions;
select plan(17);

insert into auth.users (id, email)
values
  ('a0000000-0000-4000-8000-00000000000a', 'alice@test.local'),
  ('b0000000-0000-4000-8000-00000000000b', 'bob@test.local'),
  ('c0000000-0000-4000-8000-00000000000c', 'carol@test.local');

insert into public.incomes (user_id, type, amount)
select u, 'Salary', 100
from unnest(array['a0000000-0000-4000-8000-00000000000a', 'b0000000-0000-4000-8000-00000000000b', 'c0000000-0000-4000-8000-00000000000c']::uuid[]) as u;

insert into public.spendings (user_id, category, amount)
select u, 'Food', 10
from unnest(array['a0000000-0000-4000-8000-00000000000a', 'b0000000-0000-4000-8000-00000000000b', 'c0000000-0000-4000-8000-00000000000c']::uuid[]) as u;

insert into public.savings (id, user_id, category, description, total_amount, saved_amount, deadline)
values
  ('a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-00000000000a', 'Vehicle', 'Car', 1000, 100, current_date + 30),
  ('b3000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-00000000000b', 'Vehicle', 'Car', 1000, 100, current_date + 30);

insert into public.saving_contributions (saving_id, user_id, amount)
values
  ('a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-00000000000a', 100),
  ('b3000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-00000000000b', 100);

select lives_ok(
  $$delete from auth.users where id = 'a0000000-0000-4000-8000-00000000000a'$$,
  'deleting an auth user succeeds'
);
select is((select count(*)::int from public.profiles where id = 'a0000000-0000-4000-8000-00000000000a'), 0, 'cascade removes the profile');
select is((select count(*)::int from public.incomes where user_id = 'a0000000-0000-4000-8000-00000000000a'), 0, 'cascade removes incomes');
select is((select count(*)::int from public.spendings where user_id = 'a0000000-0000-4000-8000-00000000000a'), 0, 'cascade removes spendings');
select is((select count(*)::int from public.savings where user_id = 'a0000000-0000-4000-8000-00000000000a'), 0, 'cascade removes savings');
select is((select count(*)::int from public.saving_contributions where user_id = 'a0000000-0000-4000-8000-00000000000a'), 0, 'cascade removes saving contributions');
select is(
  (select count(*)::int from public.incomes where user_id in ('b0000000-0000-4000-8000-00000000000b', 'c0000000-0000-4000-8000-00000000000c')),
  2,
  'other users'' rows survive'
);

-- anon cannot call delete_my_account.
set local role anon;
set local request.jwt.claims to '{"role": "anon"}';

select throws_ok(
  $$select public.delete_my_account()$$,
  '42501', null,
  'anon cannot call delete_my_account'
);

reset role;

-- Bob deletes his own account. While he still has an avatar the RPC refuses,
-- so a public avatar can never outlive the account.
set local role authenticated;
set local request.jwt.claims to '{"sub": "b0000000-0000-4000-8000-00000000000b", "role": "authenticated"}';

insert into storage.objects (bucket_id, name) values ('avatars', 'b0000000-0000-4000-8000-00000000000b/avatar.jpg');

select throws_ok(
  $$select public.delete_my_account()$$,
  '55000', 'Delete your avatar files before deleting the account',
  'delete_my_account refuses while the caller still has avatar files'
);

reset role;

select is((select count(*)::int from auth.users where id = 'b0000000-0000-4000-8000-00000000000b'), 1, 'a refused deletion keeps the auth user');
select is((select count(*)::int from storage.objects where name like 'b0000000-0000-4000-8000-00000000000b/%'), 1, 'a refused deletion keeps the avatar object');

-- Carol's avatar does not block Bob.
insert into storage.objects (bucket_id, name) values ('avatars', 'c0000000-0000-4000-8000-00000000000c/avatar.jpg');

-- The app removes the folder through the Storage API (simulated here) before calling the RPC.
set local storage.allow_delete_query to 'true';
delete from storage.objects where name = 'b0000000-0000-4000-8000-00000000000b/avatar.jpg';
reset storage.allow_delete_query;

set local role authenticated;
set local request.jwt.claims to '{"sub": "b0000000-0000-4000-8000-00000000000b", "role": "authenticated"}';

select lives_ok($$select public.delete_my_account()$$, 'a signed-in user can delete their account');

reset role;

select is((select count(*)::int from auth.users where id = 'b0000000-0000-4000-8000-00000000000b'), 0, 'delete_my_account removes the caller''s auth user');
select is((select count(*)::int from public.saving_contributions where user_id = 'b0000000-0000-4000-8000-00000000000b'), 0, 'delete_my_account cascades to child rows');
select is((select count(*)::int from auth.users where id = 'c0000000-0000-4000-8000-00000000000c'), 1, 'delete_my_account leaves other users alone');
select is((select count(*)::int from storage.objects where name like 'c0000000-0000-4000-8000-00000000000c/%'), 1, 'delete_my_account leaves other users'' avatars alone');

-- A signed-in role without a user id deletes nothing.
set local role authenticated;
set local request.jwt.claims to '{"role": "authenticated"}';

select throws_ok($$select public.delete_my_account()$$, '42501', 'Not authenticated', 'delete_my_account requires a user id');

reset role;

select * from finish();
rollback;
