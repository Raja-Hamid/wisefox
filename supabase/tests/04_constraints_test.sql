-- Check constraints reject bad values and accept every value the app writes.
begin;
create extension if not exists pgtap with schema extensions;
select plan(16);

insert into auth.users (id, email)
values ('a0000000-0000-4000-8000-00000000000a', 'alice@test.local');

insert into public.savings (id, user_id, category, description, total_amount, saved_amount, deadline)
values ('a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-00000000000a', 'Vehicle', 'Car', 1000, 0, current_date + 30);

-- incomes
select throws_ok(
  $$insert into public.incomes (user_id, type, amount) values ('a0000000-0000-4000-8000-00000000000a', 'Lottery', 10)$$,
  '23514', null, 'incomes: unknown type is rejected');
select throws_ok(
  $$insert into public.incomes (user_id, type, amount) values ('a0000000-0000-4000-8000-00000000000a', 'pocketMoney', 10)$$,
  '23514', null, 'incomes: the Dart enum name is rejected (display string required)');
select throws_ok(
  $$insert into public.incomes (user_id, type, amount) values ('a0000000-0000-4000-8000-00000000000a', 'Salary', 0)$$,
  '23514', null, 'incomes: zero amount is rejected');
select throws_ok(
  $$insert into public.incomes (user_id, type, amount) values ('a0000000-0000-4000-8000-00000000000a', 'Salary', -5)$$,
  '23514', null, 'incomes: negative amount is rejected');
select lives_ok(
  $$insert into public.incomes (user_id, type, amount)
    select 'a0000000-0000-4000-8000-00000000000a', t, 10
    from unnest(array['Salary', 'Business', 'Freelance', 'Pocket Money', 'Other']) as t$$,
  'incomes: all five display strings are accepted');

-- spendings
select throws_ok(
  $$insert into public.spendings (user_id, category, amount) values ('a0000000-0000-4000-8000-00000000000a', 'Rent', 10)$$,
  '23514', null, 'spendings: unknown category is rejected');
select throws_ok(
  $$insert into public.spendings (user_id, category, amount) values ('a0000000-0000-4000-8000-00000000000a', 'Food', 0)$$,
  '23514', null, 'spendings: zero amount is rejected');
select lives_ok(
  $$insert into public.spendings (user_id, category, amount)
    select 'a0000000-0000-4000-8000-00000000000a', c, 10
    from unnest(array['Food', 'Transportation', 'Entertainment', 'Shopping', 'Other']) as c$$,
  'spendings: all five display strings are accepted');

-- savings
select throws_ok(
  $$insert into public.savings (user_id, category, description, total_amount, deadline) values ('a0000000-0000-4000-8000-00000000000a', 'Holiday', 'x', 10, current_date)$$,
  '23514', null, 'savings: unknown category is rejected');
select throws_ok(
  $$insert into public.savings (user_id, category, description, total_amount, deadline) values ('a0000000-0000-4000-8000-00000000000a', 'electronicGadget', 'x', 10, current_date)$$,
  '23514', null, 'savings: the Dart enum name is rejected (display string required)');
select throws_ok(
  $$insert into public.savings (user_id, category, description, total_amount, deadline) values ('a0000000-0000-4000-8000-00000000000a', 'Other', 'x', 0, current_date)$$,
  '23514', null, 'savings: zero total_amount is rejected');
select throws_ok(
  $$insert into public.savings (user_id, category, description, total_amount, saved_amount, deadline) values ('a0000000-0000-4000-8000-00000000000a', 'Other', 'x', 10, -1, current_date)$$,
  '23514', null, 'savings: negative saved_amount is rejected');
select throws_ok(
  $$insert into public.savings (user_id, category, description, total_amount, saved_amount, deadline) values ('a0000000-0000-4000-8000-00000000000a', 'Other', 'x', 10, 11, current_date)$$,
  '23514', null, 'savings: saved_amount above total_amount is rejected');
select lives_ok(
  $$insert into public.savings (user_id, category, description, total_amount, saved_amount, deadline)
    select 'a0000000-0000-4000-8000-00000000000a', c, 'goal', 100, 100, current_date
    from unnest(array['Vehicle', 'Property', 'Education', 'Electronic Gadget', 'Other']) as c$$,
  'savings: all five display strings are accepted, saved_amount may equal the total');

-- saving_contributions
select throws_ok(
  $$insert into public.saving_contributions (saving_id, user_id, amount) values ('a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-00000000000a', 0)$$,
  '23514', null, 'contributions: zero amount is rejected');

-- profiles
select throws_ok(
  $$update public.profiles set currency = 'rupees' where id = 'a0000000-0000-4000-8000-00000000000a'$$,
  '23514', null, 'profiles: currency must be a three-letter upper-case code');

select * from finish();
rollback;
