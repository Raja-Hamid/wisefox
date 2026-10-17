-- avatars bucket: users write only inside their own <user id>/ folder.
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

insert into auth.users (id, email)
values
  ('a0000000-0000-4000-8000-00000000000a', 'alice@test.local'),
  ('b0000000-0000-4000-8000-00000000000b', 'bob@test.local');

-- Act as Alice.
set local role authenticated;
set local request.jwt.claims to '{"sub": "a0000000-0000-4000-8000-00000000000a", "role": "authenticated"}';

select lives_ok(
  $$insert into storage.objects (bucket_id, name) values ('avatars', 'a0000000-0000-4000-8000-00000000000a/avatar.jpg')$$,
  'a user can upload into their own folder'
);

select results_eq(
  $$select name from storage.objects where bucket_id = 'avatars'$$,
  $$values ('a0000000-0000-4000-8000-00000000000a/avatar.jpg'::text)$$,
  'a user can see their own avatar object'
);

reset role;

-- Act as Bob.
set local role authenticated;
set local request.jwt.claims to '{"sub": "b0000000-0000-4000-8000-00000000000b", "role": "authenticated"}';

select throws_ok(
  $$insert into storage.objects (bucket_id, name) values ('avatars', 'a0000000-0000-4000-8000-00000000000a/evil.png')$$,
  '42501', null,
  'a user cannot upload into another user''s folder'
);

select throws_ok(
  $$insert into storage.objects (bucket_id, name) values ('avatars', 'avatar.jpg')$$,
  '42501', null,
  'a user cannot upload to the bucket root'
);

select is_empty(
  $$select id from storage.objects where name like 'a0000000-0000-4000-8000-00000000000a/%'$$,
  'a user cannot list another user''s folder'
);

select is_empty(
  $$update storage.objects set name = 'b0000000-0000-4000-8000-00000000000b/stolen.jpg' where name = 'a0000000-0000-4000-8000-00000000000a/avatar.jpg' returning id$$,
  'a user cannot modify another user''s avatar'
);

select lives_ok(
  $$insert into storage.objects (bucket_id, name) values ('avatars', 'b0000000-0000-4000-8000-00000000000b/avatar.png')$$,
  'the second user can upload into their own folder'
);

select throws_ok(
  $$update storage.objects set name = 'a0000000-0000-4000-8000-00000000000a/avatar.png' where name = 'b0000000-0000-4000-8000-00000000000b/avatar.png'$$,
  '42501', null,
  'a user cannot move a file into another user''s folder'
);

reset role;

set local role anon;
set local request.jwt.claims to '{"role": "anon"}';

select throws_ok(
  $$insert into storage.objects (bucket_id, name) values ('avatars', 'a0000000-0000-4000-8000-00000000000a/anon.jpg')$$,
  '42501', null,
  'anon cannot upload avatars'
);

reset role;

select * from finish();
rollback;
