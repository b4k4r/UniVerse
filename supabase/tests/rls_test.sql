-- Behavioural tests for row-level security. Run via tests/run.sh.
-- Each assertion raises an exception on failure.
\set ON_ERROR_STOP 1
insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'a@test.pk', '{"full_name":"Ali"}'),
  ('22222222-2222-2222-2222-222222222222', 'b@test.pk', '{"full_name":"Sara"}'),
  ('33333333-3333-3333-3333-333333333333', 'c@test.pk', '{}');
update public.profiles set university_id = 'ucp-bs' where id in ('11111111-1111-1111-1111-111111111111','22222222-2222-2222-2222-222222222222');
update public.profiles set university_id = 'lums'   where id = '33333333-3333-3333-3333-333333333333';

create or replace function pg_temp.login(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claim.sub', uid::text, false);
  perform set_config('request.jwt.claims', json_build_object('sub', uid)::text, false);
  execute 'set role authenticated';
end $$;
create or replace function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if not coalesce(ok, false) then raise exception 'FAIL: %', msg; end if; raise notice 'ok - %', msg; end $$;

-- 1. profile auto-created from auth signup
select pg_temp.check((select name from public.profiles where id='11111111-1111-1111-1111-111111111111') = 'Ali', 'profile created with name');

-- 2. user A writes own rows; B cannot see them
select pg_temp.login('11111111-1111-1111-1111-111111111111');
insert into public.tasks (id, title, type) values ('aaaaaaaa-0000-0000-0000-000000000001', 'A task', 'Quiz');
select pg_temp.check((select count(*) from public.tasks) = 1, 'A sees own task');
select pg_temp.check((select updated_at from public.tasks limit 1) is not null, 'server sets updated_at');
reset role;
select pg_temp.login('22222222-2222-2222-2222-222222222222');
select pg_temp.check((select count(*) from public.tasks) = 0, 'B cannot see A task');
update public.tasks set title = 'hacked';
reset role;
select pg_temp.check((select title from public.tasks) = 'A task', 'B cannot update A task');

-- 3. B cannot insert rows on behalf of A
select pg_temp.login('22222222-2222-2222-2222-222222222222');
do $$ begin
  insert into public.tasks (id, user_id, title, type) values (gen_random_uuid(), '11111111-1111-1111-1111-111111111111', 'x', 'Quiz');
  raise exception 'FAIL: spoofed insert allowed';
exception when insufficient_privilege then raise notice 'ok - spoofed insert rejected';
end $$;

-- 4. students cannot escalate privileged profile columns
do $$ begin
  update public.profiles set is_disabled = false where id = auth.uid();
  raise exception 'FAIL: is_disabled writable';
exception when insufficient_privilege then raise notice 'ok - is_disabled not writable';
end $$;
update public.profiles set semester = 'Semester 3' where id = auth.uid();
reset role;
select pg_temp.check((select semester from public.profiles where id='22222222-2222-2222-2222-222222222222') = 'Semester 3', 'student edits own allowed columns');

-- 5. feed visibility by university
select pg_temp.login('11111111-1111-1111-1111-111111111111');
insert into public.feed_posts (university_id, kind, ref_id, title, file_path)
  values ('ucp-bs', 'notes', 'aaaaaaaa-0000-0000-0000-000000000009', 'Circuits notes', '11111111-1111-1111-1111-111111111111/f1');
do $$ begin
  insert into public.feed_posts (university_id, kind, ref_id, title) values ('lums', 'notes', gen_random_uuid(), 'wrong uni');
  raise exception 'FAIL: posted to other university';
exception when insufficient_privilege then raise notice 'ok - cannot post to another university';
end $$;
reset role;
select pg_temp.login('22222222-2222-2222-2222-222222222222');
select pg_temp.check((select count(*) from public.feed_posts) = 1, 'same-university student sees post');
reset role;
select pg_temp.login('33333333-3333-3333-3333-333333333333');
select pg_temp.check((select count(*) from public.feed_posts) = 0, 'other-university student cannot see post');
reset role;

-- 6. blocked author hidden
select pg_temp.login('22222222-2222-2222-2222-222222222222');
insert into public.blocks (blocked_id) values ('11111111-1111-1111-1111-111111111111');
select pg_temp.check((select count(*) from public.feed_posts) = 0, 'blocked author hidden from feed');
reset role;

-- 7. storage: own folder only, shared file readable by same university, quota enforced
insert into storage.objects (bucket_id, name, metadata) values
  ('user-files', '11111111-1111-1111-1111-111111111111/f1', '{"size": 1000}'),
  ('user-files', '11111111-1111-1111-1111-111111111111/f2', '{"size": 1000}');
select pg_temp.login('22222222-2222-2222-2222-222222222222');
select pg_temp.check((select count(*) from storage.objects) = 0, 'blocked user cannot read shared file');
reset role;
delete from public.blocks;
select pg_temp.login('22222222-2222-2222-2222-222222222222');
select pg_temp.check((select count(*) from storage.objects) = 1, 'same uni reads only the shared file');
do $$ begin
  insert into storage.objects (bucket_id, name, metadata) values ('user-files', '11111111-1111-1111-1111-111111111111/evil', '{}');
  raise exception 'FAIL: wrote into another user folder';
exception when insufficient_privilege then raise notice 'ok - cannot write to another user folder';
end $$;
reset role;
select pg_temp.login('33333333-3333-3333-3333-333333333333');
select pg_temp.check((select count(*) from storage.objects) = 0, 'other uni cannot read file');
reset role;
insert into storage.objects (bucket_id, name, metadata) values ('user-files', '33333333-3333-3333-3333-333333333333/big', '{"size": 30000000}');
select pg_temp.login('33333333-3333-3333-3333-333333333333');
do $$ begin
  insert into storage.objects (bucket_id, name, metadata) values ('user-files', '33333333-3333-3333-3333-333333333333/more', '{}');
  raise exception 'FAIL: quota not enforced';
exception when insufficient_privilege then raise notice 'ok - quota enforced';
end $$;
reset role;

-- 8. disabled account cannot write
update public.profiles set is_disabled = true where id = '22222222-2222-2222-2222-222222222222';
select pg_temp.login('22222222-2222-2222-2222-222222222222');
do $$ begin
  insert into public.tasks (id, title, type) values (gen_random_uuid(), 'x', 'Quiz');
  raise exception 'FAIL: disabled user wrote';
exception when insufficient_privilege then raise notice 'ok - disabled user cannot write';
end $$;
reset role;

-- 9. admin via app_metadata role
select set_config('request.jwt.claims', '{"app_metadata":{"role":"admin"}}', false);
set role authenticated;
select pg_temp.check((select count(*) from public.profiles where email like '%@test.pk') = 3, 'admin reads all profiles');
reset role;
select 'ALL RLS TESTS PASSED';
