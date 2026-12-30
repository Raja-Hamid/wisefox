-- record_opening_deposit(): a client-created goal with a starting saved_amount
-- gets an 'Opening deposit' contribution, so its history adds up.
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

select has_trigger('public', 'savings', 'savings_record_opening_deposit', 'opening-deposit trigger is attached to savings');
select ok(not has_function_privilege('authenticated', 'public.record_opening_deposit()', 'execute'), 'authenticated cannot execute record_opening_deposit directly');

insert into auth.users (id, email)
values ('a0000000-0000-4000-8000-00000000000a', 'alice@test.local');

-- Act as Alice.
set local role authenticated;
set local request.jwt.claims to '{"sub": "a0000000-0000-4000-8000-00000000000a", "role": "authenticated"}';

select lives_ok(
  $$insert into public.savings (id, category, description, total_amount, saved_amount, deadline)
    values ('a3000000-0000-4000-8000-000000000001', 'Education', 'Exam fees', 1000, 400.50, current_date + 30)$$,
  'a client can create a goal with a starting saved amount'
);

select results_eq(
  $$select amount, note, user_id from public.saving_contributions where saving_id = 'a3000000-0000-4000-8000-000000000001'$$,
  $$values (400.50::numeric, 'Opening deposit'::text, 'a0000000-0000-4000-8000-00000000000a'::uuid)$$,
  'the starting saved amount is recorded as one opening deposit'
);

select lives_ok(
  $$insert into public.savings (id, category, description, total_amount, deadline)
    values ('a3000000-0000-4000-8000-000000000002', 'Other', 'Nothing yet', 500, current_date + 30)$$,
  'a client can create a goal with nothing saved'
);

select is(
  (select count(*)::int from public.saving_contributions where saving_id = 'a3000000-0000-4000-8000-000000000002'),
  0,
  'a goal that starts at zero has no contributions'
);

-- The trigger's flag must not leak: a direct contribution insert is still refused.
select throws_ok(
  $$insert into public.saving_contributions (saving_id, amount) values ('a3000000-0000-4000-8000-000000000001', 5)$$,
  '42501', 'saving contributions can only be added through add_saving_contribution()',
  'a direct contribution insert is still rejected after a goal insert'
);

-- Ledger and balance agree after a later deposit.
select results_eq(
  $$select saved_amount from public.add_saving_contribution('a3000000-0000-4000-8000-000000000001', 99.50)$$,
  $$values (500.00::numeric)$$,
  'a later deposit adds to the opening balance'
);

reset role;

select is(
  (select sum(amount) from public.saving_contributions where saving_id = 'a3000000-0000-4000-8000-000000000001'),
  (select saved_amount from public.savings where id = 'a3000000-0000-4000-8000-000000000001'),
  'the contributions add up to the saved amount'
);

select * from finish();
rollback;
