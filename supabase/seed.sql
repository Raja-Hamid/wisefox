-- Local development seed. Never run against a cloud project.
--
-- Users (password for both: password123):
--   demo@wisefox.test    Demo Fox   ~6 months of incomes and spendings, 3 savings goals
--   second@wisefox.test  Second User  a little data, for checking cross-user isolation
--
-- Only auth.users and auth.identities are written directly for accounts; the
-- handle_new_user() trigger creates the profiles rows. Token columns are '' rather
-- than NULL because GoTrue cannot scan NULL into them.

-- ---------------------------------------------------------------------------
-- Auth users
-- ---------------------------------------------------------------------------
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at, last_sign_in_at,
  confirmation_token, recovery_token, email_change_token_new, email_change,
  email_change_token_current, phone_change, phone_change_token, reauthentication_token
)
values
  (
    '00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-000000000001',
    'authenticated', 'authenticated', 'demo@wisefox.test',
    extensions.crypt('password123', extensions.gen_salt('bf')), now() - interval '6 months',
    '{"provider": "email", "providers": ["email"]}',
    '{"first_name": "Demo", "last_name": "Fox"}',
    now() - interval '6 months', now() - interval '6 months', now(),
    '', '', '', '', '', '', '', ''
  ),
  (
    '00000000-0000-0000-0000-000000000000', '00000000-0000-4000-8000-000000000002',
    'authenticated', 'authenticated', 'second@wisefox.test',
    extensions.crypt('password123', extensions.gen_salt('bf')), now() - interval '2 months',
    '{"provider": "email", "providers": ["email"]}',
    '{"first_name": "Second", "last_name": "User"}',
    now() - interval '2 months', now() - interval '2 months', now(),
    '', '', '', '', '', '', '', ''
  );

insert into auth.identities (
  id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at
)
select
  gen_random_uuid(),
  u.id,
  u.id::text,
  'email',
  jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true, 'phone_verified', false),
  now(),
  u.created_at,
  u.created_at
from auth.users u
where u.email in ('demo@wisefox.test', 'second@wisefox.test');

-- ---------------------------------------------------------------------------
-- Demo user: incomes (about 6 months)
-- ---------------------------------------------------------------------------
-- Salary on the 1st of every month. Every generated row is filtered to <= now(),
-- so nothing seeded is dated in the future.
insert into public.incomes (user_id, type, amount, description, date)
select
  '00000000-0000-4000-8000-000000000001',
  'Salary',
  150000,
  'Monthly salary',
  m + interval '9 hours'
from generate_series(
  date_trunc('month', now()) - interval '5 months',
  date_trunc('month', now()),
  interval '1 month'
) as m
where m + interval '9 hours' <= now();

-- Freelance work mid-month, with varying amounts.
insert into public.incomes (user_id, type, amount, description, date)
select
  '00000000-0000-4000-8000-000000000001',
  'Freelance',
  25000 + (row_number() over (order by m)) * 3500,
  'Freelance project',
  m + interval '14 days 15 hours'
from generate_series(
  date_trunc('month', now()) - interval '5 months',
  date_trunc('month', now()),
  interval '1 month'
) as m
where m + interval '14 days 15 hours' <= now();

-- Small business income every other month.
insert into public.incomes (user_id, type, amount, description, date)
select
  '00000000-0000-4000-8000-000000000001',
  'Business',
  40000,
  'Online store sales',
  m + interval '20 days 18 hours'
from generate_series(
  date_trunc('month', now()) - interval '5 months',
  date_trunc('month', now()) - interval '1 month',
  interval '2 months'
) as m;

-- One-offs.
insert into public.incomes (user_id, type, amount, description, date)
values
  ('00000000-0000-4000-8000-000000000001', 'Pocket Money', 5000, 'Eid gift', now() - interval '95 days'),
  ('00000000-0000-4000-8000-000000000001', 'Other', 12000, 'Sold old phone', now() - interval '40 days'),
  ('00000000-0000-4000-8000-000000000001', 'Pocket Money', 3000, 'Birthday gift', now() - interval '6 days');

-- ---------------------------------------------------------------------------
-- Demo user: spendings (one per day for ~6 months, plus extra groceries)
-- ---------------------------------------------------------------------------
insert into public.spendings (user_id, category, amount, description, date)
select
  '00000000-0000-4000-8000-000000000001',
  (array['Food', 'Transportation', 'Entertainment', 'Shopping', 'Other'])[(d % 5) + 1],
  200 + ((d * 137) % 2800),
  (array['Lunch with friends', 'Ride to work', 'Cinema tickets', 'Clothes', 'Utility bill'])[(d % 5) + 1],
  date_trunc('day', now()) - make_interval(days => d) + interval '13 hours'
from generate_series(0, 179) as d
where date_trunc('day', now()) - make_interval(days => d) + interval '13 hours' <= now();

insert into public.spendings (user_id, category, amount, description, date)
select
  '00000000-0000-4000-8000-000000000001',
  'Food',
  3500 + ((d * 53) % 1500),
  'Weekly groceries',
  date_trunc('day', now()) - make_interval(days => d) + interval '19 hours'
from generate_series(1, 179, 7) as d;

-- ---------------------------------------------------------------------------
-- Demo user: savings goals and contributions
-- ---------------------------------------------------------------------------
-- saved_amount is set from the contributions below. The seed runs as postgres,
-- which the saved_amount guard does not restrict.
insert into public.savings (id, user_id, category, description, total_amount, saved_amount, deadline, created_at)
values
  ('00000000-0000-4000-9000-000000000001', '00000000-0000-4000-8000-000000000001',
   'Vehicle', 'New motorbike', 250000, 0, (now() + interval '8 months')::date, now() - interval '5 months'),
  ('00000000-0000-4000-9000-000000000002', '00000000-0000-4000-8000-000000000001',
   'Electronic Gadget', 'MacBook Air', 300000, 0, (now() + interval '4 months')::date, now() - interval '4 months'),
  ('00000000-0000-4000-9000-000000000003', '00000000-0000-4000-8000-000000000001',
   'Education', 'Flutter course', 60000, 0, (now() + interval '2 months')::date, now() - interval '2 months');

insert into public.saving_contributions (saving_id, user_id, amount, note, date)
values
  ('00000000-0000-4000-9000-000000000001', '00000000-0000-4000-8000-000000000001', 40000, 'Opening deposit', now() - interval '5 months'),
  ('00000000-0000-4000-9000-000000000001', '00000000-0000-4000-8000-000000000001', 30000, null, now() - interval '4 months'),
  ('00000000-0000-4000-9000-000000000001', '00000000-0000-4000-8000-000000000001', 25000, null, now() - interval '3 months'),
  ('00000000-0000-4000-9000-000000000001', '00000000-0000-4000-8000-000000000001', -10000, 'Car repair', now() - interval '2 months'),
  ('00000000-0000-4000-9000-000000000001', '00000000-0000-4000-8000-000000000001', 20000, null, now() - interval '1 month'),
  ('00000000-0000-4000-9000-000000000002', '00000000-0000-4000-8000-000000000001', 50000, 'Opening deposit', now() - interval '4 months'),
  ('00000000-0000-4000-9000-000000000002', '00000000-0000-4000-8000-000000000001', 50000, null, now() - interval '2 months'),
  ('00000000-0000-4000-9000-000000000002', '00000000-0000-4000-8000-000000000001', 60000, 'Bonus', now() - interval '10 days'),
  ('00000000-0000-4000-9000-000000000003', '00000000-0000-4000-8000-000000000001', 15000, 'Opening deposit', now() - interval '2 months'),
  ('00000000-0000-4000-9000-000000000003', '00000000-0000-4000-8000-000000000001', 15000, null, now() - interval '3 weeks');

update public.savings s
   set saved_amount = c.total
  from (
    select saving_id, sum(amount) as total
    from public.saving_contributions
    group by saving_id
  ) as c
 where c.saving_id = s.id;

-- ---------------------------------------------------------------------------
-- Second user: a little data of every kind
-- ---------------------------------------------------------------------------
insert into public.incomes (user_id, type, amount, description, date)
select
  '00000000-0000-4000-8000-000000000002',
  'Salary',
  90000,
  'Monthly salary',
  m + interval '10 hours'
from generate_series(
  date_trunc('month', now()) - interval '1 month',
  date_trunc('month', now()),
  interval '1 month'
) as m
where m + interval '10 hours' <= now();

insert into public.spendings (user_id, category, amount, description, date)
select
  '00000000-0000-4000-8000-000000000002',
  (array['Food', 'Shopping', 'Transportation'])[(d % 3) + 1],
  500 + ((d * 211) % 4000),
  (array['Dinner', 'Shoes', 'Fuel'])[(d % 3) + 1],
  date_trunc('day', now()) - make_interval(days => d) + interval '20 hours'
from generate_series(0, 55, 4) as d
where date_trunc('day', now()) - make_interval(days => d) + interval '20 hours' <= now();

insert into public.savings (id, user_id, category, description, total_amount, saved_amount, deadline, created_at)
values
  ('00000000-0000-4000-9000-000000000004', '00000000-0000-4000-8000-000000000002',
   'Property', 'Apartment down payment', 1500000, 0, (now() + interval '2 years')::date, now() - interval '1 month');

insert into public.saving_contributions (saving_id, user_id, amount, note, date)
values
  ('00000000-0000-4000-9000-000000000004', '00000000-0000-4000-8000-000000000002', 100000, 'Opening deposit', now() - interval '1 month');

update public.savings
   set saved_amount = 100000
 where id = '00000000-0000-4000-9000-000000000004';
