-- Watchly Supabase Schema for Cross-Device Watch History Sync
-- Run this in your Supabase project's SQL Editor, then add:
--   SUPABASE_URL=https://<your-project-ref>.supabase.co
--   SUPABASE_ANON_KEY=<your-anon-key>
-- to your local .env file.

create table if not exists public.watch_history (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  tmdb_id integer not null,
  is_movie boolean not null default true,
  title text not null,
  poster_path text,
  backdrop_path text,
  vote_average double precision not null default 0,
  release_date text not null default '',
  season integer not null default 1,
  episode integer not null default 1,
  position_seconds integer not null default 0,
  duration_seconds integer not null default 0,
  server text,
  prev_season integer,
  prev_episode integer,
  prev_position_seconds integer not null default 0,
  prev_duration_seconds integer not null default 0,
  last_watched timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint watch_history_user_media_unique unique (user_id, tmdb_id, is_movie)
);

-- Added for resume-from-position; safe to re-run on an existing table.
alter table public.watch_history
  add column if not exists position_seconds integer not null default 0,
  add column if not exists duration_seconds integer not null default 0;

-- Added for per-title server and keeping the previous episode's position;
-- safe to re-run on an existing table.
alter table public.watch_history
  add column if not exists server text,
  add column if not exists prev_season integer,
  add column if not exists prev_episode integer,
  add column if not exists prev_position_seconds integer not null default 0,
  add column if not exists prev_duration_seconds integer not null default 0;

create index if not exists watch_history_user_last_watched_idx
  on public.watch_history (user_id, last_watched desc);

alter table public.watch_history enable row level security;

-- Table-level SQL privileges are required alongside RLS policies in Supabase.
grant usage on schema public to authenticated;
revoke all on table public.watch_history from anon;
grant select, insert, update, delete on table public.watch_history to authenticated;

do $$
declare
  seq_name text := pg_get_serial_sequence('public.watch_history', 'id');
begin
  if seq_name is not null then
    execute format('grant usage, select on sequence %s to authenticated', seq_name);
  end if;
end $$;

drop policy if exists "Users can view their own watch history" on public.watch_history;
create policy "Users can view their own watch history"
  on public.watch_history
  for select
  to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Users can insert their own watch history" on public.watch_history;
create policy "Users can insert their own watch history"
  on public.watch_history
  for insert
  to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Users can update their own watch history" on public.watch_history;
create policy "Users can update their own watch history"
  on public.watch_history
  for update
  to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users can delete their own watch history" on public.watch_history;
create policy "Users can delete their own watch history"
  on public.watch_history
  for delete
  to authenticated
  using (auth.uid() = user_id);

-- ---------------------------------------------------------------------------
-- My List (saved titles) sync
-- ---------------------------------------------------------------------------

create table if not exists public.my_list (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  tmdb_id integer not null,
  is_movie boolean not null default true,
  title text not null,
  overview text not null default '',
  poster_path text,
  backdrop_path text,
  vote_average double precision not null default 0,
  release_date text not null default '',
  added_at timestamptz not null default now(),
  constraint my_list_user_media_unique unique (user_id, tmdb_id, is_movie)
);

create index if not exists my_list_user_added_idx
  on public.my_list (user_id, added_at desc);

alter table public.my_list enable row level security;

revoke all on table public.my_list from anon;
grant select, insert, update, delete on table public.my_list to authenticated;

do $$
declare
  seq_name text := pg_get_serial_sequence('public.my_list', 'id');
begin
  if seq_name is not null then
    execute format('grant usage, select on sequence %s to authenticated', seq_name);
  end if;
end $$;

drop policy if exists "Users can view their own list" on public.my_list;
create policy "Users can view their own list"
  on public.my_list for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists "Users can insert into their own list" on public.my_list;
create policy "Users can insert into their own list"
  on public.my_list for insert to authenticated
  with check (auth.uid() = user_id);

drop policy if exists "Users can update their own list" on public.my_list;
create policy "Users can update their own list"
  on public.my_list for update to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users can delete from their own list" on public.my_list;
create policy "Users can delete from their own list"
  on public.my_list for delete to authenticated
  using (auth.uid() = user_id);
