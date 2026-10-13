-- Join Innerloom. Auth identities stay in Supabase Auth.
-- The client never uses the service role.

create table public.profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  preferred_name text not null default '',
  time_zone text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.settings (
  user_id uuid primary key references auth.users (id) on delete cascade,
  history_enabled boolean not null default true,
  history_ai_enabled boolean not null default false,
  memory_enabled boolean not null default false,
  revision integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.consent_events (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  purpose text not null,
  policy_version text not null,
  decision text not null,
  effective_at timestamptz not null default now()
);

create table public.memories (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  text text not null,
  state text not null,
  confirmed_at timestamptz,
  supersedes_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.settings enable row level security;
alter table public.consent_events enable row level security;
alter table public.memories enable row level security;

create policy profiles_owner on public.profiles
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy settings_owner on public.settings
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

create policy consent_owner_read on public.consent_events
  for select using (auth.uid() = user_id);

create policy consent_owner_insert on public.consent_events
  for insert with check (auth.uid() = user_id);

create policy memories_owner on public.memories
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
