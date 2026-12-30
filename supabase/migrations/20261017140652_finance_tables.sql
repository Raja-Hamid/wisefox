-- incomes, spendings and savings.
-- Enum columns store the display strings written by the Dart *Mapper.toSupabase()
-- extensions in lib/features/dashboard/domain/entities/. Keep the checks in sync with them.

-- ---------------------------------------------------------------------------
-- incomes
-- ---------------------------------------------------------------------------
create table public.incomes (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  type text not null,
  amount numeric(14, 2) not null,
  description text,
  date timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint incomes_type_check check (type in ('Salary', 'Business', 'Freelance', 'Pocket Money', 'Other')),
  constraint incomes_amount_positive check (amount > 0)
);

-- Also serves as the user_id foreign-key index.
create index incomes_user_id_date_idx on public.incomes (user_id, date desc);

create trigger incomes_set_updated_at
  before update on public.incomes
  for each row execute function public.set_updated_at();

alter table public.incomes enable row level security;

create policy "incomes_select_own"
  on public.incomes
  for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "incomes_insert_own"
  on public.incomes
  for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "incomes_update_own"
  on public.incomes
  for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "incomes_delete_own"
  on public.incomes
  for delete
  to authenticated
  using ((select auth.uid()) = user_id);

revoke all on table public.incomes from anon, authenticated;
grant select, insert, update, delete on table public.incomes to authenticated;

-- ---------------------------------------------------------------------------
-- spendings
-- ---------------------------------------------------------------------------
create table public.spendings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  category text not null,
  amount numeric(14, 2) not null,
  description text,
  date timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint spendings_category_check check (category in ('Food', 'Transportation', 'Entertainment', 'Shopping', 'Other')),
  constraint spendings_amount_positive check (amount > 0)
);

-- Also serves as the user_id foreign-key index.
create index spendings_user_id_date_idx on public.spendings (user_id, date desc);

create trigger spendings_set_updated_at
  before update on public.spendings
  for each row execute function public.set_updated_at();

alter table public.spendings enable row level security;

create policy "spendings_select_own"
  on public.spendings
  for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "spendings_insert_own"
  on public.spendings
  for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "spendings_update_own"
  on public.spendings
  for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "spendings_delete_own"
  on public.spendings
  for delete
  to authenticated
  using ((select auth.uid()) = user_id);

revoke all on table public.spendings from anon, authenticated;
grant select, insert, update, delete on table public.spendings to authenticated;

-- ---------------------------------------------------------------------------
-- savings
-- ---------------------------------------------------------------------------
create table public.savings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  category text not null,
  description text not null,
  total_amount numeric(14, 2) not null,
  saved_amount numeric(14, 2) not null default 0,
  deadline date not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint savings_category_check check (category in ('Vehicle', 'Property', 'Education', 'Electronic Gadget', 'Other')),
  constraint savings_total_amount_positive check (total_amount > 0),
  constraint savings_saved_amount_non_negative check (saved_amount >= 0),
  constraint savings_saved_amount_within_total check (saved_amount <= total_amount)
);

comment on column public.savings.saved_amount is
  'Opening balance on insert; afterwards changed only by add_saving_contribution().';

-- Also serves as the user_id foreign-key index.
create index savings_user_id_deadline_idx on public.savings (user_id, deadline);

create trigger savings_set_updated_at
  before update on public.savings
  for each row execute function public.set_updated_at();

-- Guard: after insert, API roles may change saved_amount only inside
-- add_saving_contribution(), which sets the transaction-local flag
-- wisefox.saving_contribution = 'on'. Clients cannot set that flag: the Data API
-- runs no arbitrary SQL and set_config() is not exposed. Privileged roles
-- (postgres, service_role) are not restricted, so the seed and admin tools work.
create or replace function public.guard_savings_saved_amount()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.saved_amount is distinct from old.saved_amount
     and current_user in ('anon', 'authenticated')
     and coalesce(current_setting('wisefox.saving_contribution', true), '') <> 'on' then
    raise exception 'saved_amount can only be changed through add_saving_contribution()'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke execute on function public.guard_savings_saved_amount() from public, anon, authenticated;

create trigger savings_guard_saved_amount
  before update on public.savings
  for each row execute function public.guard_savings_saved_amount();

alter table public.savings enable row level security;

create policy "savings_select_own"
  on public.savings
  for select
  to authenticated
  using ((select auth.uid()) = user_id);

create policy "savings_insert_own"
  on public.savings
  for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

create policy "savings_update_own"
  on public.savings
  for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "savings_delete_own"
  on public.savings
  for delete
  to authenticated
  using ((select auth.uid()) = user_id);

revoke all on table public.savings from anon, authenticated;
grant select, insert, update, delete on table public.savings to authenticated;
