-- UniVerse — initial schema (Supabase Free tier).
-- Offline-first sync: every user-owned row has a client-generated uuid id,
-- server-maintained updated_at (pull cursor) and soft delete via deleted_at.

-- ───────────────────────── helpers ─────────────────────────
create or replace function public.set_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;

create or replace function public.is_admin() returns boolean
language sql stable as $$
  select coalesce(auth.jwt() -> 'app_metadata' ->> 'role', '') = 'admin'
$$;

-- ───────────────────────── reference data ─────────────────────────
-- Closed list of universities (acts as the "enum"). Users can read, only
-- admins/migrations can change it. The app ships a mirror for offline use.
create table public.universities (
  id          text primary key,           -- stable slug, e.g. 'ucp-bs'
  name        text not null,
  short_name  text not null,
  city        text not null default 'Lahore',
  active      boolean not null default true,
  sort_order  int not null default 0
);

insert into public.universities (id, name, short_name, sort_order) values
  ('ucp',      'University of Central Punjab',                         'UCP',            1),
  ('ucp-bs',   'University of Central Punjab — BS Campus',             'UCP BS Campus',  2),
  ('pu',       'University of the Punjab',                             'PU',             10),
  ('uet',      'University of Engineering and Technology, Lahore',     'UET',            10),
  ('lums',     'Lahore University of Management Sciences',             'LUMS',           10),
  ('gcu',      'Government College University, Lahore',                'GCU',            10),
  ('fast',     'FAST-NUCES, Lahore Campus',                            'FAST',           10),
  ('comsats',  'COMSATS University Islamabad, Lahore Campus',          'COMSATS',        10),
  ('umt',      'University of Management and Technology',              'UMT',            10),
  ('itu',      'Information Technology University',                    'ITU',            10),
  ('uol',      'The University of Lahore',                             'UOL',            10),
  ('superior', 'Superior University',                                  'Superior',       10),
  ('fccu',     'Forman Christian College (A Chartered University)',    'FCCU',           10),
  ('lse',      'Lahore School of Economics',                           'LSE',            10),
  ('bnu',      'Beaconhouse National University',                      'BNU',            10),
  ('lcwu',     'Lahore College for Women University',                  'LCWU',           10),
  ('kinnaird', 'Kinnaird College for Women University',                'Kinnaird',       10),
  ('ue',       'University of Education, Lahore',                      'UE',             10),
  ('uvas',     'University of Veterinary and Animal Sciences',         'UVAS',           10),
  ('kemu',     'King Edward Medical University',                       'KEMU',           10),
  ('uhs',      'University of Health Sciences',                        'UHS',            10),
  ('fjmu',     'Fatima Jinnah Medical University',                     'FJMU',           10),
  ('uchs',     'University of Child Health Sciences',                  'UCHS',           10),
  ('nca',      'National College of Arts',                             'NCA',            10),
  ('vu',       'Virtual University of Pakistan',                       'VU',             10),
  ('lgu',      'Lahore Garrison University',                           'LGU',            10),
  ('minhaj',   'Minhaj University Lahore',                             'MUL',            10),
  ('usa',      'University of South Asia',                             'USA',            10),
  ('hajvery',  'Hajvery University',                                   'HU',             10),
  ('leads',    'Lahore Leads University',                              'Leads',          10),
  ('uhe',      'University of Home Economics, Lahore',                 'UHE',            10),
  ('ptut',     'Punjab Tianjin University of Technology',              'PTUT',           10),
  ('bahria',   'Bahria University, Lahore Campus',                     'Bahria',         10),
  ('riphah',   'Riphah International University, Lahore Campus',       'Riphah',         10),
  ('numl',     'National University of Modern Languages, Lahore Campus','NUML',          10),
  ('qarshi',   'Qarshi University',                                    'Qarshi',         10),
  ('giu',      'Green International University',                       'GIU',            10);

alter table public.universities enable row level security;
create policy "universities readable" on public.universities for select using (true);
create policy "universities admin" on public.universities for all using (public.is_admin()) with check (public.is_admin());

-- Runtime knobs, editable by admin without an app release.
create table public.app_config (
  key   text primary key,
  value jsonb not null
);
insert into public.app_config values
  ('user_quota_bytes',  '26214400'),      -- 25 MB per student (free tier has 1 GB total)
  ('max_file_bytes',    '12582912'),      -- 12 MB per file
  ('feed_file_ttl_days','120');
alter table public.app_config enable row level security;
create policy "config readable" on public.app_config for select using (true);
create policy "config admin" on public.app_config for all using (public.is_admin()) with check (public.is_admin());

-- ───────────────────────── profiles ─────────────────────────
create table public.profiles (
  id             uuid primary key references auth.users(id) on delete cascade,
  name           text not null default 'Student',
  email          text,
  semester       text not null default '',
  degree         text not null default '',
  university_id  text references public.universities(id),
  phone          text,
  birthday       date,
  avatar_path    text,
  currency       text not null default 'PKR',
  prefs          jsonb not null default '{}',
  is_disabled    boolean not null default false,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  last_seen      timestamptz not null default now()
);
create trigger profiles_updated before update on public.profiles
  for each row execute function public.set_updated_at();

create or replace function public.is_active() returns boolean
language sql stable security definer set search_path = public as $$
  select exists(select 1 from profiles where id = auth.uid() and not is_disabled)
$$;

create or replace function public.my_university() returns text
language sql stable security definer set search_path = public as $$
  select university_id from profiles where id = auth.uid()
$$;

-- Create a profile on first sign-in.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, name, email)
  values (new.id,
          coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', 'Student'),
          new.email)
  on conflict (id) do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

alter table public.profiles enable row level security;
create policy "own profile read" on public.profiles for select using (id = auth.uid() or public.is_admin());
create policy "own profile update" on public.profiles for update using (id = auth.uid()) with check (id = auth.uid());
create policy "admin profile update" on public.profiles for update using (public.is_admin());
-- Students may only change these columns (not is_disabled / storage_used / email).
revoke update on public.profiles from authenticated;
grant update (name, semester, degree, university_id, phone, birthday, avatar_path, currency, prefs, last_seen)
  on public.profiles to authenticated;

-- ───────────────────────── personal (synced) tables ─────────────────────────
-- Common columns: id, user_id, created_at, updated_at, deleted_at.
create table public.subjects (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null, teacher text not null default '', color text not null default 'lav',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.classes (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  subject_id uuid, weekday smallint not null check (weekday between 1 and 7),
  start_time time not null, end_time time not null, room text not null default '',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz,
  check (end_time > start_time));

create table public.tasks (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null, type text not null check (type in ('Class','Assignment','Quiz','Exam','Preparation')),
  subject_id uuid, due_date date, details text not null default '', done boolean not null default false,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.files (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  path text not null,                     -- '<user_id>/<file_id>' in bucket user-files
  name text not null, mime text not null, size bigint not null, kind text not null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.doubts (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null, subject_id uuid, answer text not null default '', done boolean not null default false,
  asked_on date not null default current_date, file_id uuid,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.notes (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null, subject_id uuid, details text not null default '', file_id uuid,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.marks (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  subject_id uuid not null, title text not null, type text not null default 'Quiz',
  earned numeric not null check (earned >= 0), total numeric not null check (total > 0),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.expenses (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null, category text not null, amount numeric not null check (amount > 0), spent_on date not null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.budgets (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  month text not null check (month ~ '^\d{4}-\d{2}$'), amount numeric not null check (amount >= 0),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz,
  unique (user_id, month));

create table public.events (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null, event_date date not null, location text not null default '', details text not null default '',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.study_groups (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null, subject_id uuid, members text not null default '', meet_date date, details text not null default '',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.lost_items (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null, status text not null check (status in ('Lost','Found','Recovered')),
  location text not null default '', details text not null default '', contact text not null default '',
  item_date date not null default current_date, file_id uuid,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.friends (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null, details text not null default '',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.bucket_items (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null, details text not null default '', done boolean not null default false,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.memories (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null, memory_date date not null default current_date, caption text not null default '', file_id uuid,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.focus_sessions (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  session_date date not null, minutes int not null check (minutes between 1 and 600),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.polls (
  id uuid primary key, user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null, options_text text not null, votes jsonb not null default '{}',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

create table public.suggestions (
  id uuid primary key, user_id uuid default auth.uid() references auth.users(id) on delete set null,
  category text not null, message text not null check (char_length(message) <= 3000),
  status text not null default 'New',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz);

-- Apply updated_at trigger, sync index and owner-only RLS to every personal table.
do $$
declare t text;
begin
  foreach t in array array['subjects','classes','tasks','files','doubts','notes','marks','expenses','budgets',
                           'events','study_groups','lost_items','friends','bucket_items','memories',
                           'focus_sessions','polls','suggestions'] loop
    execute format('create trigger %1$s_updated before insert or update on public.%1$I
                    for each row execute function public.set_updated_at()', t);
    execute format('create index %1$s_sync_idx on public.%1$I (user_id, updated_at)', t);
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy "own rows read" on public.%I for select using (user_id = auth.uid())', t);
    execute format('create policy "own rows insert" on public.%I for insert with check (user_id = auth.uid() and public.is_active())', t);
    execute format('create policy "own rows update" on public.%I for update using (user_id = auth.uid()) with check (user_id = auth.uid() and public.is_active())', t);
    -- No hard deletes from clients: soft delete via deleted_at keeps sync consistent.
  end loop;
end $$;

create policy "admin suggestions" on public.suggestions for all using (public.is_admin()) with check (public.is_admin());

-- ───────────────────────── campus feed ─────────────────────────
-- blocks/reports are not used by the current app (feature parity with the web
-- version); kept so moderation can be added for Play Store UGC policy later.
create table public.feed_posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  author_name text not null default '',
  university_id text not null references public.universities(id),
  kind text not null check (kind in ('notes','events','lost','classes')),
  ref_id uuid not null,
  title text not null check (char_length(title) <= 200),
  summary text not null default '' check (char_length(summary) <= 2000),
  file_path text,
  hidden boolean not null default false,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(), deleted_at timestamptz,
  unique (user_id, kind, ref_id));
create trigger feed_posts_updated before insert or update on public.feed_posts
  for each row execute function public.set_updated_at();
create index feed_uni_idx on public.feed_posts (university_id, created_at desc) where not hidden and deleted_at is null;

create table public.blocks (
  blocker_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  blocked_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id));

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.feed_posts(id) on delete cascade,
  reporter_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  reason text not null check (char_length(reason) <= 1000),
  resolved boolean not null default false,
  created_at timestamptz not null default now(),
  unique (post_id, reporter_id));

alter table public.feed_posts enable row level security;
create policy "feed read" on public.feed_posts for select using (
  public.is_admin() or user_id = auth.uid() or (
    university_id = public.my_university() and not hidden and deleted_at is null
    and not exists (select 1 from public.blocks b where b.blocker_id = auth.uid() and b.blocked_id = feed_posts.user_id)));
create policy "feed insert" on public.feed_posts for insert with check (
  user_id = auth.uid() and public.is_active() and university_id = public.my_university() and hidden = false);
create policy "feed update own" on public.feed_posts for update using (user_id = auth.uid())
  with check (user_id = auth.uid() and university_id = public.my_university() and hidden = false);
create policy "feed admin" on public.feed_posts for update using (public.is_admin());

alter table public.blocks enable row level security;
create policy "own blocks" on public.blocks for all using (blocker_id = auth.uid()) with check (blocker_id = auth.uid());

alter table public.reports enable row level security;
create policy "report insert" on public.reports for insert with check (reporter_id = auth.uid() and public.is_active());
create policy "report admin" on public.reports for all using (public.is_admin());

-- ───────────────────────── push tokens ─────────────────────────
create table public.device_tokens (
  token text primary key,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  platform text not null default 'android',
  updated_at timestamptz not null default now());
alter table public.device_tokens enable row level security;
create policy "own tokens" on public.device_tokens for all using (user_id = auth.uid()) with check (user_id = auth.uid());

-- ───────────────────────── storage ─────────────────────────
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('user-files', 'user-files', false, 12582912,
        array['application/pdf','text/plain','image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

-- Bytes a user currently stores (no trigger on storage.objects: that table is
-- owned by the storage service and may not accept custom triggers).
create or replace function public.user_storage_bytes(uid uuid default auth.uid()) returns bigint
language sql stable security definer set search_path = public, storage as $$
  select coalesce(sum((o.metadata ->> 'size')::bigint), 0) from storage.objects o
  where o.bucket_id = 'user-files' and (storage.foldername(o.name))[1] = uid::text
$$;
revoke execute on function public.user_storage_bytes(uuid) from public, anon;
grant execute on function public.user_storage_bytes(uuid) to authenticated;

create policy "own files read" on storage.objects for select using (
  bucket_id = 'user-files' and (
    (storage.foldername(name))[1] = auth.uid()::text
    or exists (select 1 from public.feed_posts fp
               where fp.file_path = storage.objects.name and not fp.hidden and fp.deleted_at is null
                 and fp.university_id = public.my_university())));

create policy "own files insert" on storage.objects for insert with check (
  bucket_id = 'user-files' and (storage.foldername(name))[1] = auth.uid()::text and public.is_active()
  and public.user_storage_bytes(auth.uid())
      < (select (value)::text::bigint from public.app_config where key = 'user_quota_bytes'));

create policy "own files delete" on storage.objects for delete using (
  bucket_id = 'user-files' and (storage.foldername(name))[1] = auth.uid()::text);
