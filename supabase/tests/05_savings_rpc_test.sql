-- add_saving_contribution() and the saved_amount guard.
begin;
create extension if not exists pgtap with schema extensions;
select plan(17);

insert into auth.users (id, email)
values
  ('a0000000-0000-4000-8000-00000000000a', 'alice@test.local'),
  ('b0000000-0000-4000-8000-00000000000b', 'bob@test.local');

insert into public.savings (id, user_id, category, description, total_amount, saved_amount, deadline)
values
  ('a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-00000000000a', 'Vehicle', 'Car', 1000, 100, current_date + 30),
  ('b3000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-00000000000b', 'Property', 'House', 5000, 0, current_date + 30);

-- Act as Alice.
set local role authenticated;
set local request.jwt.claims to '{"sub": "a0000000-0000-4000-8000-00000000000a", "role": "authenticated"}';

select results_eq(
  $$select id, saved_amount from public.add_saving_contribution('a3000000-0000-4000-8000-000000000001', 250, now(), 'Deposit')$$,
  $$values ('a3000000-0000-4000-8000-000000000001'::uuid, 350.00::numeric)$$,
  'a deposit returns the updated saving'
);

select results_eq(
  $$select amount, note, user_id from public.saving_contributions where saving_id = 'a3000000-0000-4000-8000-000000000001'$$,
  $$values (250.00::numeric, 'Deposit'::text, 'a0000000-0000-4000-8000-00000000000a'::uuid)$$,
  'the deposit is recorded as a contribution'
);

select results_eq(
  $$select saved_amount from public.add_saving_contribution('a3000000-0000-4000-8000-000000000001', -50)$$,
  $$values (300.00::numeric)$$,
  'a withdrawal lowers the saved amount'
);

select throws_ok(
  $$select public.add_saving_contribution('a3000000-0000-4000-8000-000000000001', -300.01)$$,
  '22023', null,
  'a withdrawal below zero is rejected'
);

select throws_ok(
  $$select public.add_saving_contribution('a3000000-0000-4000-8000-000000000001', 700.01)$$,
  '22023', null,
  'a deposit above the target is rejected'
);

select throws_ok(
  $$select public.add_saving_contribution('a3000000-0000-4000-8000-000000000001', 0)$$,
  '22023', null,
  'a zero contribution is rejected'
);

select throws_ok(
  $$select public.add_saving_contribution('b3000000-0000-4000-8000-000000000001', 10)$$,
  'P0002', 'Saving goal not found',
  'contributing to another user''s goal is rejected'
);

select results_eq(
  $$select saved_amount from public.add_saving_contribution('a3000000-0000-4000-8000-000000000001', 700)$$,
  $$values (1000.00::numeric)$$,
  'a deposit up to exactly the target is accepted'
);

select is(
  (select count(*)::int from public.saving_contributions where saving_id = 'a3000000-0000-4000-8000-000000000001'),
  3,
  'rejected calls leave no contribution rows'
);

-- The RPC's flag must not leak into later statements of the same transaction.
select throws_ok(
  $$update public.savings set saved_amount = 0 where id = 'a3000000-0000-4000-8000-000000000001'$$,
  '42501', 'saved_amount can only be changed through add_saving_contribution()',
  'a direct saved_amount update is rejected'
);

select throws_ok(
  $$insert into public.saving_contributions (saving_id, amount) values ('a3000000-0000-4000-8000-000000000001', 5)$$,
  '42501', 'saving contributions can only be added through add_saving_contribution()',
  'a direct contribution insert is rejected'
);

select lives_ok(
  $$update public.savings set description = 'Electric car', total_amount = 2000, deadline = current_date + 60 where id = 'a3000000-0000-4000-8000-000000000001'$$,
  'other saving columns can still be edited directly'
);

select throws_ok(
  $$update public.savings set total_amount = 500 where id = 'a3000000-0000-4000-8000-000000000001'$$,
  '23514', null,
  'the target cannot drop below the saved amount'
);

select lives_ok(
  $$insert into public.savings (category, description, total_amount, saved_amount, deadline) values ('Education', 'Course', 100, 40, current_date + 10)$$,
  'a new goal may start with an opening saved_amount'
);

reset role;

select is(
  (select saved_amount from public.savings where id = 'a3000000-0000-4000-8000-000000000001'),
  1000.00::numeric,
  'saved_amount is unchanged by the rejected direct update'
);

select lives_ok(
  $$update public.savings set saved_amount = 10 where id = 'b3000000-0000-4000-8000-000000000001'$$,
  'privileged roles (seed, service) are not restricted by the guard'
);

set local role anon;
set local request.jwt.claims to '{"role": "anon"}';

select throws_ok(
  $$select public.add_saving_contribution('a3000000-0000-4000-8000-000000000001', 1)$$,
  '42501', null,
  'anon cannot call add_saving_contribution'
);

reset role;

select * from finish();
rollback;
