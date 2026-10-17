-- Schema shape: tables, RLS, policies, functions, privileges, indexes, bucket.
begin;
create extension if not exists pgtap with schema extensions;
select plan(28);

select has_table('public', 'profiles', 'profiles exists');
select has_table('public', 'incomes', 'incomes exists');
select has_table('public', 'spendings', 'spendings exists');
select has_table('public', 'savings', 'savings exists');
select has_table('public', 'saving_contributions', 'saving_contributions exists');

select is(
  (select count(*)::int
     from pg_class
    where relnamespace = 'public'::regnamespace
      and relname in ('profiles', 'incomes', 'spendings', 'savings', 'saving_contributions')
      and relrowsecurity),
  5,
  'RLS is enabled on all five tables'
);

select policies_are('public', 'profiles', array['profiles_select_own', 'profiles_update_own'], 'profiles has only select/update own-row policies');
select policies_are('public', 'incomes', array['incomes_select_own', 'incomes_insert_own', 'incomes_update_own', 'incomes_delete_own'], 'incomes has four own-row policies');
select policies_are('public', 'spendings', array['spendings_select_own', 'spendings_insert_own', 'spendings_update_own', 'spendings_delete_own'], 'spendings has four own-row policies');
select policies_are('public', 'savings', array['savings_select_own', 'savings_insert_own', 'savings_update_own', 'savings_delete_own'], 'savings has four own-row policies');
select policies_are('public', 'saving_contributions', array['saving_contributions_select_own', 'saving_contributions_insert_own', 'saving_contributions_update_own', 'saving_contributions_delete_own'], 'saving_contributions has four own-row policies');

select has_function('public', 'add_saving_contribution', array['uuid', 'numeric', 'timestamp with time zone', 'text'], 'add_saving_contribution exists');
select has_function('public', 'delete_my_account', array[]::text[], 'delete_my_account exists');
select has_function('public', 'handle_new_user', array[]::text[], 'handle_new_user exists');

select ok(not has_function_privilege('anon', 'public.delete_my_account()', 'execute'), 'anon cannot execute delete_my_account');
select ok(has_function_privilege('authenticated', 'public.delete_my_account()', 'execute'), 'authenticated can execute delete_my_account');
select ok(not has_function_privilege('anon', 'public.add_saving_contribution(uuid, numeric, timestamptz, text)', 'execute'), 'anon cannot execute add_saving_contribution');
select ok(not has_function_privilege('authenticated', 'public.handle_new_user()', 'execute'), 'authenticated cannot execute handle_new_user');

select is(
  (select count(*)::int
     from unnest(array['public.profiles', 'public.incomes', 'public.spendings', 'public.savings', 'public.saving_contributions']) as t(name)
    where has_table_privilege('anon', t.name, 'select, insert, update, delete')),
  0,
  'anon has no privileges on any app table'
);
select ok(not has_column_privilege('authenticated', 'public.profiles', 'email', 'update'), 'authenticated cannot update profiles.email');
select ok(
  not has_table_privilege('authenticated', 'public.saving_contributions', 'update, delete'),
  'saving_contributions is append-only for authenticated'
);

select has_trigger('auth', 'users', 'on_auth_user_created', 'signup trigger is attached to auth.users');

select results_eq(
  $$select public, file_size_limit, allowed_mime_types from storage.buckets where id = 'avatars'$$,
  $$values (true, 2097152::bigint, array['image/jpeg', 'image/png', 'image/webp']::text[])$$,
  'avatars bucket is public, 2 MB, jpeg/png/webp'
);

select has_index('public', 'incomes', 'incomes_user_id_date_idx', 'incomes (user_id, date desc) index');
select has_index('public', 'spendings', 'spendings_user_id_date_idx', 'spendings (user_id, date desc) index');
select has_index('public', 'savings', 'savings_user_id_deadline_idx', 'savings (user_id, deadline) index');
select has_index('public', 'saving_contributions', 'saving_contributions_saving_id_date_idx', 'saving_contributions (saving_id, date desc) index');
select has_index('public', 'saving_contributions', 'saving_contributions_user_id_idx', 'saving_contributions (user_id) index');

select * from finish();
rollback;
