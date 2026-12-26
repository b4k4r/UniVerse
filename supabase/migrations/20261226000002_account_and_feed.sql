-- Account self-deletion and feed author names.

-- Students delete their own account (Play Store requirement). The app first
-- removes the student's files through the Storage API (direct deletes from
-- storage.objects are not allowed), then calls this. Cascades remove all rows.
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = public, auth as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  delete from auth.users where id = auth.uid();
end $$;
revoke execute on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- Author name is taken from the profile, never from the client.
create or replace function public.feed_author() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  new.author_name := coalesce((select name from profiles where id = new.user_id), '');
  return new;
end $$;
create trigger feed_posts_author before insert on public.feed_posts
  for each row execute function public.feed_author();
