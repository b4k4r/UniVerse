-- Storage usage: callers only ever learn their own total.
create or replace function public.user_storage_bytes(uid uuid default auth.uid()) returns bigint
language sql stable security definer set search_path = '' as $$
  select coalesce(sum((o.metadata ->> 'size')::bigint), 0) from storage.objects o
  where o.bucket_id = 'user-files' and uid = (select auth.uid())
    and (storage.foldername(o.name))[1] = uid::text
$$;
