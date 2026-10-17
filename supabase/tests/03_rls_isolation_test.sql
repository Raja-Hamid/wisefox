-- Cross-user isolation: Bob cannot select, insert, update or delete Alice's rows.
begin;
create extension if not exists pgtap with schema extensions;
select plan(26);

insert into auth.users (id, email, raw_user_meta_data)
values
  ('a0000000-0000-4000-8000-00000000000a', 'alice@test.local', '{"first_name": "Alice"}'),
  ('b0000000-0000-4000-8000-00000000000b', 'bob@test.local', '{"first_name": "Bob"}');

insert into public.incomes (id, user_id, type, amount, date)
values
  ('a1000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-00000000000a', 'Salary', 1000, now()),
  ('b1000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-00000000000b', 'Salary', 2000, now());

insert into public.spendings (id, user_id, category, amount, description, date)
values
  ('a2000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-00000000000a', 'Food', 100, 'Lunch', now()),
  ('b2000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-00000000000b', 'Food', 200, 'Dinner', now());

insert into public.savings (id, user_id, category, description, total_amount, saved_amount, deadline)
values
  ('a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-00000000000a', 'Vehicle', 'Car', 1000, 100, current_date + 30),
  ('b3000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-00000000000b', 'Property', 'House', 5000, 500, current_date + 30);

insert into public.saving_contributions (id, saving_id, user_id, amount)
values
  ('a4000000-0000-4000-8000-000000000001', 'a3000000-0000-4000-8000-000000000001', 'a0000000-0000-4000-8000-00000000000a', 100),
  ('b4000000-0000-4000-8000-000000000001', 'b3000000-0000-4000-8000-000000000001', 'b0000000-0000-4000-8000-00000000000b', 500);

-- Act as Bob.
set local role authenticated;
set local request.jwt.claims to '{"sub": "b0000000-0000-4000-8000-00000000000b", "role": "authenticated"}';

-- incomes
select is_empty($$select * from public.incomes where user_id = 'a0000000-0000-4000-8000-00000000000a'$$, 'incomes: cannot select another user''s rows');
select results_eq($$select id from public.incomes$$, $$values ('b1000000-0000-4000-8000-000000000001'::uuid)$$, 'incomes: sees only own rows');
select throws_ok(
  $$insert into public.incomes (user_id, type, amount) values ('a0000000-0000-4000-8000-00000000000a', 'Salary', 5)$$,
  '42501', null, 'incomes: cannot insert a row for another user');
select is_empty($$update public.incomes set amount = 1 where id = 'a1000000-0000-4000-8000-000000000001' returning id$$, 'incomes: cannot update another user''s row');
select is_empty($$delete from public.incomes where id = 'a1000000-0000-4000-8000-000000000001' returning id$$, 'incomes: cannot delete another user''s row');
select throws_ok(
  $$update public.incomes set user_id = 'a0000000-0000-4000-8000-00000000000a' where id = 'b1000000-0000-4000-8000-000000000001'$$,
  '42501', null, 'incomes: cannot hand a row to another user');

-- spendings
select is_empty($$select * from public.spendings where user_id = 'a0000000-0000-4000-8000-00000000000a'$$, 'spendings: cannot select another user''s rows');
select results_eq($$select id from public.spendings$$, $$values ('b2000000-0000-4000-8000-000000000001'::uuid)$$, 'spendings: sees only own rows');
select throws_ok(
  $$insert into public.spendings (user_id, category, amount) values ('a0000000-0000-4000-8000-00000000000a', 'Food', 5)$$,
  '42501', null, 'spendings: cannot insert a row for another user');
select is_empty($$update public.spendings set amount = 1 where id = 'a2000000-0000-4000-8000-000000000001' returning id$$, 'spendings: cannot update another user''s row');
select is_empty($$delete from public.spendings where id = 'a2000000-0000-4000-8000-000000000001' returning id$$, 'spendings: cannot delete another user''s row');
select throws_ok(
  $$update public.spendings set user_id = 'a0000000-0000-4000-8000-00000000000a' where id = 'b2000000-0000-4000-8000-000000000001'$$,
  '42501', null, 'spendings: cannot hand a row to another user');

-- savings
select is_empty($$select * from public.savings where user_id = 'a0000000-0000-4000-8000-00000000000a'$$, 'savings: cannot select another user''s rows');
select results_eq($$select id from public.savings$$, $$values ('b3000000-0000-4000-8000-000000000001'::uuid)$$, 'savings: sees only own rows');
select throws_ok(
  $$insert into public.savings (user_id, category, description, total_amount, deadline) values ('a0000000-0000-4000-8000-00000000000a', 'Other', 'x', 10, current_date)$$,
  '42501', null, 'savings: cannot insert a row for another user');
select is_empty($$update public.savings set description = 'mine' where id = 'a3000000-0000-4000-8000-000000000001' returning id$$, 'savings: cannot update another user''s row');
select is_empty($$delete from public.savings where id = 'a3000000-0000-4000-8000-000000000001' returning id$$, 'savings: cannot delete another user''s row');
select throws_ok(
  $$update public.savings set user_id = 'a0000000-0000-4000-8000-00000000000a' where id = 'b3000000-0000-4000-8000-000000000001'$$,
  '42501', null, 'savings: cannot hand a row to another user');

-- saving_contributions
select is_empty($$select * from public.saving_contributions where user_id = 'a0000000-0000-4000-8000-00000000000a'$$, 'contributions: cannot select another user''s rows');
select results_eq($$select id from public.saving_contributions$$, $$values ('b4000000-0000-4000-8000-000000000001'::uuid)$$, 'contributions: sees only own rows');
select throws_ok(
  $$insert into public.saving_contributions (saving_id, amount) values ('b3000000-0000-4000-8000-000000000001', 10)$$,
  '42501', null, 'contributions: direct insert is rejected even for an own goal');
select throws_ok(
  $$select public.add_saving_contribution('a3000000-0000-4000-8000-000000000001', 10)$$,
  'P0002', 'Saving goal not found', 'contributions: cannot contribute to another user''s goal through the RPC');
select throws_ok(
  $$update public.saving_contributions set amount = 1 where id = 'a4000000-0000-4000-8000-000000000001'$$,
  '42501', null, 'contributions: update is not permitted');
select throws_ok(
  $$delete from public.saving_contributions where id = 'a4000000-0000-4000-8000-000000000001'$$,
  '42501', null, 'contributions: delete is not permitted');

select results_eq(
  $$insert into public.incomes (type, amount) values ('Freelance', 50) returning user_id$$,
  $$values ('b0000000-0000-4000-8000-00000000000b'::uuid)$$,
  'user_id defaults to auth.uid()'
);

reset role;

select results_eq(
  $$select
      (select count(*) from public.incomes where user_id = 'a0000000-0000-4000-8000-00000000000a' and amount = 1000)
    + (select count(*) from public.spendings where user_id = 'a0000000-0000-4000-8000-00000000000a' and amount = 100)
    + (select count(*) from public.savings where user_id = 'a0000000-0000-4000-8000-00000000000a' and description = 'Car')
    + (select count(*) from public.saving_contributions where user_id = 'a0000000-0000-4000-8000-00000000000a' and amount = 100)$$,
  $$values (4::bigint)$$,
  'all of Alice''s rows are unchanged'
);

select * from finish();
rollback;
