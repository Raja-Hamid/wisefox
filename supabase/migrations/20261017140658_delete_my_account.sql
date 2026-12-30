-- delete_my_account(): the signed-in user deletes their own auth user. Every
-- public table cascades from auth.users.
--
-- Nothing links storage.objects to auth.users, and the avatars bucket is
-- public, so files left behind would stay readable after the account is gone.
-- SQL must not delete storage.objects rows (that orphans the underlying files),
-- so the function refuses to run while the caller still has files under
-- avatars/<uid>/. The app removes that folder through the Storage API first,
-- then calls this RPC. A direct RPC call can therefore never leave an avatar
-- behind.

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Not authenticated' using errcode = '42501';
  end if;

  if exists (
    select 1
    from storage.objects o
    where o.bucket_id = 'avatars'
      and (storage.foldername(o.name))[1] = v_uid::text
  ) then
    raise exception 'Delete your avatar files before deleting the account'
      using errcode = '55000',
            hint = 'Remove avatars/<uid>/ through the Storage API, then retry.';
  end if;

  delete from auth.users where id = v_uid;
end;
$$;

revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
