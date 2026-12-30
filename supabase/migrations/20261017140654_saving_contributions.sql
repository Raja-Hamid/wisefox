-- saving_contributions: an append-only ledger of deposits (amount > 0) and
-- withdrawals (amount < 0) against a savings goal, plus the RPC that writes it.

create table public.saving_contributions (
  id uuid primary key default gen_random_uuid(),
  saving_id uuid not null references public.savings (id) on delete cascade,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  amount numeric(14, 2) not null,
  note text,
  date timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint saving_contributions_amount_non_zero check (amount <> 0)
);

comment on table public.saving_contributions is
  'Deposits (amount > 0) and withdrawals (amount < 0). Written only by add_saving_contribution().';

create index saving_contributions_saving_id_date_idx on public.saving_contributions (saving_id, date desc);
create index saving_contributions_user_id_idx on public.saving_contributions (user_id);

create trigger saving_contributions_set_updated_at
  before update on public.saving_contributions
  for each row execute function public.set_updated_at();

-- Guard: API roles may insert only through add_saving_contribution(), so the
-- ledger and savings.saved_amount cannot drift apart.
create or replace function public.guard_saving_contributions_insert()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_user in ('anon', 'authenticated')
     and coalesce(current_setting('wisefox.saving_contribution', true), '') <> 'on' then
    raise exception 'saving contributions can only be added through add_saving_contribution()'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

revoke execute on function public.guard_saving_contributions_insert() from public, anon, authenticated;

create trigger saving_contributions_guard_insert
  before insert on public.saving_contributions
  for each row execute function public.guard_saving_contributions_insert();

alter table public.saving_contributions enable row level security;

create policy "saving_contributions_select_own"
  on public.saving_contributions
  for select
  to authenticated
  using ((select auth.uid()) = user_id);

-- The contribution must belong to the caller and point at the caller's own goal.
create policy "saving_contributions_insert_own"
  on public.saving_contributions
  for insert
  to authenticated
  with check (
    (select auth.uid()) = user_id
    and exists (
      select 1
      from public.savings s
      where s.id = saving_id
        and s.user_id = (select auth.uid())
    )
  );

-- The ledger is append-only for clients: no update or delete privilege is granted,
-- so the policies below only document the own-row rule. Corrections are made by
-- adding an opposite contribution. Rows go away with their goal (on delete cascade).
create policy "saving_contributions_update_own"
  on public.saving_contributions
  for update
  to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create policy "saving_contributions_delete_own"
  on public.saving_contributions
  for delete
  to authenticated
  using ((select auth.uid()) = user_id);

revoke all on table public.saving_contributions from anon, authenticated;
grant select, insert on table public.saving_contributions to authenticated;

-- ---------------------------------------------------------------------------
-- add_saving_contribution: deposit (p_amount > 0) or withdraw (p_amount < 0).
-- Runs as the caller (security invoker), so RLS still applies. Locks the goal row,
-- validates the new balance, records the contribution and updates saved_amount
-- in one transaction, then returns the updated savings row.
-- ---------------------------------------------------------------------------
create or replace function public.add_saving_contribution(
  p_saving_id uuid,
  p_amount numeric,
  p_date timestamptz default now(),
  p_note text default null
)
returns public.savings
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_amount numeric(14, 2) := round(p_amount, 2);
  v_saving public.savings;
  v_new_balance numeric(14, 2);
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;

  if v_amount is null or v_amount = 0 then
    raise exception 'Contribution amount must not be zero' using errcode = '22023';
  end if;

  select *
    into v_saving
    from public.savings
   where id = p_saving_id
     and user_id = v_uid
   for update;

  if not found then
    raise exception 'Saving goal not found' using errcode = 'P0002';
  end if;

  v_new_balance := v_saving.saved_amount + v_amount;

  if v_new_balance < 0 then
    raise exception 'Withdrawal of % exceeds the saved amount of %', -v_amount, v_saving.saved_amount
      using errcode = '22023';
  end if;

  if v_new_balance > v_saving.total_amount then
    raise exception 'Contribution of % would exceed the target of %', v_amount, v_saving.total_amount
      using errcode = '22023';
  end if;

  perform set_config('wisefox.saving_contribution', 'on', true);

  insert into public.saving_contributions (saving_id, user_id, amount, note, date)
  values (p_saving_id, v_uid, v_amount, nullif(trim(p_note), ''), coalesce(p_date, now()));

  update public.savings
     set saved_amount = v_new_balance
   where id = p_saving_id
  returning * into v_saving;

  perform set_config('wisefox.saving_contribution', '', true);

  return v_saving;
end;
$$;

revoke execute on function public.add_saving_contribution(uuid, numeric, timestamptz, text) from public, anon;
grant execute on function public.add_saving_contribution(uuid, numeric, timestamptz, text) to authenticated;
