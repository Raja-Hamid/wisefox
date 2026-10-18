-- Opening deposit: a goal created by a client with saved_amount > 0 also gets
-- an 'Opening deposit' row in saving_contributions, in the same transaction, so
-- a goal's history always adds up to its saved amount.
--
-- Only API roles (anon, authenticated) are covered, the same split as the
-- saved_amount and contribution guards: privileged roles (postgres,
-- service_role: the seed, admin tools, pgTAP fixtures) write their own ledger.

create or replace function public.record_opening_deposit()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.saved_amount > 0 and current_user in ('anon', 'authenticated') then
    -- The flag lets the insert past guard_saving_contributions_insert(); it is
    -- transaction-local and cleared right after, as in add_saving_contribution().
    perform set_config('wisefox.saving_contribution', 'on', true);

    insert into public.saving_contributions (saving_id, user_id, amount, note, date)
    values (new.id, new.user_id, new.saved_amount, 'Opening deposit', coalesce(new.created_at, now()));

    perform set_config('wisefox.saving_contribution', '', true);
  end if;
  return new;
end;
$$;

revoke execute on function public.record_opening_deposit() from public, anon, authenticated;

create trigger savings_record_opening_deposit
  after insert on public.savings
  for each row execute function public.record_opening_deposit();
