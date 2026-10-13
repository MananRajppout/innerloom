-- Morning and arrival records. Analytics carry an event name only.

create table public.reflections (
  id text primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  type text not null,
  reflection_date date not null,
  user_text text not null default '',
  response text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.analytics_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users (id) on delete cascade,
  event text not null,
  occurred_at timestamptz not null default now(),
  app_version text not null
);

alter table public.reflections enable row level security;
alter table public.analytics_events enable row level security;

create policy reflections_owner on public.reflections
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy analytics_owner_read on public.analytics_events
  for select using (auth.uid() = user_id);

create policy analytics_owner_insert on public.analytics_events
  for insert with check (auth.uid() = user_id);
