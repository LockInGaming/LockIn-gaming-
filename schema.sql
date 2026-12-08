-- LockIn Gaming starter schema for Supabase PostgreSQL.
-- Apply only after creating a Supabase project and reviewing this schema.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  gamer_tag text unique check (char_length(gamer_tag) between 2 and 24),
  display_name text,
  bio text check (char_length(coalesce(bio,'')) <= 280),
  avatar_url text,
  favorite_games text[] not null default '{}',
  platform text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.follows (
  follower_id uuid not null references public.profiles(id) on delete cascade,
  followed_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, followed_id),
  check (follower_id <> followed_id)
);

create table if not exists public.squad_posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  game text not null,
  platform text,
  region text,
  play_style text,
  message text not null check (char_length(message) between 5 and 500),
  status text not null default 'open' check (status in ('open','closed')),
  created_at timestamptz not null default now()
);

create table if not exists public.community_posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz not null default now()
);

create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now()
);
create table if not exists public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  primary key (conversation_id, user_id)
);
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz not null default now()
);

-- Subscription rows are intentionally not writable by ordinary members.
-- A trusted server/webhook must verify payment-provider events before changing status.
create table if not exists public.subscriptions (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  provider text not null default 'stripe',
  provider_customer_id text unique,
  provider_subscription_id text unique,
  status text not null default 'inactive' check (status in ('inactive','trialing','active','past_due','canceled','unpaid')),
  current_period_end timestamptz,
  updated_at timestamptz not null default now()
);

create table if not exists public.user_roles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'member' check (role in ('member','admin'))
);

alter table public.profiles enable row level security;
alter table public.follows enable row level security;
alter table public.squad_posts enable row level security;
alter table public.community_posts enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.subscriptions enable row level security;
alter table public.user_roles enable row level security;

-- Public profile discovery; only the owner can create/update their profile.
create policy "Profiles are viewable by everyone" on public.profiles for select using (true);
create policy "Users create their own profile" on public.profiles for insert to authenticated with check (auth.uid() = id);
create policy "Users update their own profile" on public.profiles for update to authenticated using (auth.uid() = id) with check (auth.uid() = id);

create policy "Follow relationships are viewable" on public.follows for select using (true);
create policy "Users follow from their own account" on public.follows for insert to authenticated with check (auth.uid() = follower_id);
create policy "Users remove their own follows" on public.follows for delete to authenticated using (auth.uid() = follower_id);

create policy "Squad posts are viewable" on public.squad_posts for select using (true);
create policy "Users create squad posts" on public.squad_posts for insert to authenticated with check (auth.uid() = user_id);
create policy "Owners update squad posts" on public.squad_posts for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "Owners delete squad posts" on public.squad_posts for delete to authenticated using (auth.uid() = user_id);

create policy "Community posts are viewable" on public.community_posts for select using (true);
create policy "Users create community posts" on public.community_posts for insert to authenticated with check (auth.uid() = user_id);
create policy "Owners delete community posts" on public.community_posts for delete to authenticated using (auth.uid() = user_id);

create policy "Members see their conversations" on public.conversations for select to authenticated using (
  exists (select 1 from public.conversation_members cm where cm.conversation_id = id and cm.user_id = auth.uid())
);
create policy "Members see conversation membership" on public.conversation_members for select to authenticated using (
  exists (select 1 from public.conversation_members cm where cm.conversation_id = conversation_id and cm.user_id = auth.uid())
);
create policy "Members see messages in their conversations" on public.messages for select to authenticated using (
  exists (select 1 from public.conversation_members cm where cm.conversation_id = messages.conversation_id and cm.user_id = auth.uid())
);
create policy "Members send messages in their conversations" on public.messages for insert to authenticated with check (
  auth.uid() = sender_id and exists (select 1 from public.conversation_members cm where cm.conversation_id = messages.conversation_id and cm.user_id = auth.uid())
);

create policy "Users view their own subscription" on public.subscriptions for select to authenticated using (auth.uid() = user_id);
-- No client insert/update/delete policy for subscriptions: server only.
create policy "Users view their own role" on public.user_roles for select to authenticated using (auth.uid() = user_id);
-- Role assignment must be performed by a trusted administrator/server, never the browser.

-- Profile creation after signup. Avoid copying untrusted metadata into privileged fields.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, gamer_tag, display_name)
  values (new.id,
    nullif(left(coalesce(new.raw_user_meta_data ->> 'gamer_tag',''),24),''),
    nullif(left(coalesce(new.raw_user_meta_data ->> 'display_name',''),60),''));
  insert into public.user_roles (user_id, role) values (new.id, 'member');
  insert into public.subscriptions (user_id, status) values (new.id, 'inactive');
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();
