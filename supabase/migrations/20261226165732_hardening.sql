-- Hardening after Supabase advisor review (security + performance lints).
--  * pinned search_path on helper functions
--  * helpers not callable over the REST API unless the app needs them
--  * auth.uid()/auth.jwt() wrapped in (select …) so RLS evaluates them once
--    per statement instead of once per row
--  * one permissive policy per role/action (admin policies merged in)
--  * covering indexes for foreign keys
-- Behaviour is unchanged; supabase/tests/rls_test.sql covers it.

-- ───────────── functions ─────────────
create or replace function public.set_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;

create or replace function public.is_admin() returns boolean
language sql stable set search_path = '' as $$
  select coalesce((select auth.jwt()) -> 'app_metadata' ->> 'role', '') = 'admin'
$$;

-- Trigger functions: never callable directly.
revoke execute on function public.set_updated_at()  from public, anon, authenticated;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.feed_author()     from public, anon, authenticated;
-- RLS helpers: signed-in users only.
revoke execute on function public.is_active()      from public, anon;
revoke execute on function public.my_university()  from public, anon;
revoke execute on function public.is_admin()       from public, anon;
grant  execute on function public.is_active(), public.my_university(), public.is_admin() to authenticated;

-- ───────────── reference data ─────────────
drop policy "universities admin" on public.universities;
create policy "universities admin insert" on public.universities for insert to authenticated with check ((select public.is_admin()));
create policy "universities admin update" on public.universities for update to authenticated using ((select public.is_admin()));
create policy "universities admin delete" on public.universities for delete to authenticated using ((select public.is_admin()));

drop policy "config admin" on public.app_config;
create policy "config admin insert" on public.app_config for insert to authenticated with check ((select public.is_admin()));
create policy "config admin update" on public.app_config for update to authenticated using ((select public.is_admin()));
create policy "config admin delete" on public.app_config for delete to authenticated using ((select public.is_admin()));

-- ───────────── profiles ─────────────
drop policy "own profile read" on public.profiles;
drop policy "own profile update" on public.profiles;
drop policy "admin profile update" on public.profiles;
create policy "profile read" on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select public.is_admin()));
create policy "profile update" on public.profiles for update to authenticated
  using (id = (select auth.uid()) or (select public.is_admin()))
  with check (id = (select auth.uid()) or (select public.is_admin()));
create index profiles_university_idx on public.profiles (university_id);

-- ───────────── personal tables ─────────────
do $$
declare t text;
begin
  foreach t in array array['subjects','classes','tasks','files','doubts','notes','marks','expenses','budgets',
                           'events','study_groups','lost_items','friends','bucket_items','memories',
                           'focus_sessions','polls','suggestions'] loop
    execute format('drop policy "own rows read" on public.%I', t);
    execute format('drop policy "own rows insert" on public.%I', t);
    execute format('drop policy "own rows update" on public.%I', t);
    execute format('create policy "own rows insert" on public.%I for insert to authenticated
                    with check (user_id = (select auth.uid()) and (select public.is_active()))', t);
    execute format('create policy "own rows update" on public.%I for update to authenticated
                    using (user_id = (select auth.uid()))
                    with check (user_id = (select auth.uid()) and (select public.is_active()))', t);
    if t <> 'suggestions' then
      execute format('create policy "own rows read" on public.%I for select to authenticated
                      using (user_id = (select auth.uid()))', t);
    end if;
  end loop;
end $$;

-- suggestions: owner or admin can read; admin can also triage (update status).
drop policy "admin suggestions" on public.suggestions;
drop policy "own rows update" on public.suggestions;
create policy "own rows read" on public.suggestions for select to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));
create policy "own rows update" on public.suggestions for update to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()))
  with check ((user_id = (select auth.uid()) and (select public.is_active())) or (select public.is_admin()));

-- ───────────── feed ─────────────
drop policy "feed read" on public.feed_posts;
drop policy "feed insert" on public.feed_posts;
drop policy "feed update own" on public.feed_posts;
drop policy "feed admin" on public.feed_posts;
create policy "feed read" on public.feed_posts for select to authenticated using (
  (select public.is_admin()) or user_id = (select auth.uid()) or (
    university_id = (select public.my_university()) and not hidden and deleted_at is null
    and not exists (select 1 from public.blocks b
                    where b.blocker_id = (select auth.uid()) and b.blocked_id = feed_posts.user_id)));
create policy "feed insert" on public.feed_posts for insert to authenticated with check (
  user_id = (select auth.uid()) and (select public.is_active())
  and university_id = (select public.my_university()) and hidden = false);
create policy "feed update" on public.feed_posts for update to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()))
  with check ((user_id = (select auth.uid()) and university_id = (select public.my_university()) and hidden = false)
              or (select public.is_admin()));

drop policy "own blocks" on public.blocks;
create policy "own blocks" on public.blocks for all to authenticated
  using (blocker_id = (select auth.uid())) with check (blocker_id = (select auth.uid()));
create index blocks_blocked_idx on public.blocks (blocked_id);

drop policy "report insert" on public.reports;
drop policy "report admin" on public.reports;
create policy "report insert" on public.reports for insert to authenticated
  with check ((reporter_id = (select auth.uid()) and (select public.is_active())) or (select public.is_admin()));
create policy "report admin read" on public.reports for select to authenticated using ((select public.is_admin()));
create policy "report admin update" on public.reports for update to authenticated using ((select public.is_admin()));
create policy "report admin delete" on public.reports for delete to authenticated using ((select public.is_admin()));
create index reports_reporter_idx on public.reports (reporter_id);

drop policy "own tokens" on public.device_tokens;
create policy "own tokens" on public.device_tokens for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create index device_tokens_user_idx on public.device_tokens (user_id);

-- ───────────── storage ─────────────
drop policy "own files read" on storage.objects;
drop policy "own files insert" on storage.objects;
drop policy "own files delete" on storage.objects;
create policy "own files read" on storage.objects for select to authenticated using (
  bucket_id = 'user-files' and (
    (storage.foldername(name))[1] = (select auth.uid())::text
    or exists (select 1 from public.feed_posts fp
               where fp.file_path = storage.objects.name and not fp.hidden and fp.deleted_at is null
                 and fp.university_id = (select public.my_university()))));
create policy "own files insert" on storage.objects for insert to authenticated with check (
  bucket_id = 'user-files' and (storage.foldername(name))[1] = (select auth.uid())::text
  and (select public.is_active())
  and public.user_storage_bytes((select auth.uid()))
      < (select (value)::text::bigint from public.app_config where key = 'user_quota_bytes'));
create policy "own files delete" on storage.objects for delete to authenticated using (
  bucket_id = 'user-files' and (storage.foldername(name))[1] = (select auth.uid())::text);

