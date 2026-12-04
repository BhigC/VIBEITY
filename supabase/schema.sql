-- =====================================================================
-- VIBEITY database: complete, up-to-date schema (Supabase / PostgreSQL)
-- Safe on a NEW project and safe to RE-RUN on an existing one.
-- Run in: Supabase dashboard -> SQL Editor -> New query -> paste all -> Run.
-- NEVER put your service_role key in index.html. Only the anon/publishable key.
-- =====================================================================

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------
-- 1. TABLES (final columns)
-- ---------------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text, username text, gender text,
  intent text check (intent in ('relationship','friendship')),
  profession text, state text, city text,
  bio text check (char_length(bio) <= 300),
  photo_url text, cover_url text,
  privacy text not null default 'public' check (privacy in ('public','private')),
  verified boolean not null default false,
  onboarded boolean not null default false,
  prefs jsonb not null default '{"matches":true,"messages":true,"likes":true}',
  last_seen_at timestamptz,
  created_at timestamptz not null default now(),
  constraint username_format check (username is null or username ~ '^[a-z0-9._]{3,30}$')
);
create unique index if not exists profiles_username_key on public.profiles (lower(username));

create table if not exists public.friendships (
  user_a uuid not null references public.profiles(id) on delete cascade,
  user_b uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_a, user_b), check (user_a < user_b)
);
create index if not exists friendships_b_idx on public.friendships (user_b);

create table if not exists public.swipes (
  from_user uuid not null references public.profiles(id) on delete cascade,
  to_user uuid not null references public.profiles(id) on delete cascade,
  action text not null check (action in ('like','super','pass')),
  created_at timestamptz not null default now(),
  primary key (from_user, to_user), check (from_user <> to_user)
);
create index if not exists swipes_to_idx on public.swipes (to_user, action);

create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  body text check (char_length(body) <= 1500),
  media_url text,
  media_type text check (media_type in ('image','video')),
  cover_url text, trim_start numeric, trim_end numeric,
  shared_from uuid references public.profiles(id) on delete set null,
  shared_post uuid references public.posts(id) on delete set null,
  created_at timestamptz not null default now(),
  constraint post_has_content check (body is not null or media_url is not null)
);
create index if not exists posts_user_idx on public.posts (user_id, created_at desc);
create index if not exists posts_created_idx on public.posts (created_at desc);

create table if not exists public.post_likes (post_id uuid not null references public.posts(id) on delete cascade, user_id uuid not null references public.profiles(id) on delete cascade, created_at timestamptz not null default now(), primary key (post_id, user_id));
create table if not exists public.post_saves (post_id uuid not null references public.posts(id) on delete cascade, user_id uuid not null references public.profiles(id) on delete cascade, created_at timestamptz not null default now(), primary key (post_id, user_id));
create table if not exists public.post_shares (post_id uuid not null references public.posts(id) on delete cascade, user_id uuid not null references public.profiles(id) on delete cascade, created_at timestamptz not null default now(), primary key (post_id, user_id));
create table if not exists public.post_views (post_id uuid not null references public.posts(id) on delete cascade, user_id uuid not null references public.profiles(id) on delete cascade, viewed_at timestamptz not null default now(), primary key (post_id, user_id));

create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  parent_id uuid references public.comments(id) on delete cascade,
  body text, media_url text,
  created_at timestamptz not null default now()
);
create index if not exists comments_post_idx on public.comments (post_id, created_at desc);
create table if not exists public.comment_likes (comment_id uuid not null references public.comments(id) on delete cascade, user_id uuid not null references public.profiles(id) on delete cascade, created_at timestamptz not null default now(), primary key (comment_id, user_id));
create table if not exists public.comment_saves (comment_id uuid not null references public.comments(id) on delete cascade, user_id uuid not null references public.profiles(id) on delete cascade, created_at timestamptz not null default now(), primary key (comment_id, user_id));
create table if not exists public.comment_shares (comment_id uuid not null references public.comments(id) on delete cascade, user_id uuid not null references public.profiles(id) on delete cascade, created_at timestamptz not null default now(), primary key (comment_id, user_id));

create table if not exists public.conversations (id uuid primary key default gen_random_uuid(), created_at timestamptz not null default now());
create table if not exists public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  last_read_at timestamptz not null default now(),
  pinned boolean not null default false, muted boolean not null default false, cleared_at timestamptz,
  primary key (conversation_id, user_id)
);
create index if not exists conv_members_user_idx on public.conversation_members (user_id);
create table if not exists public.messages (
  id bigint generated always as identity primary key,
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  body text, kind text not null default 'text',
  media_url text, file_name text, file_size bigint, duration_s integer,
  view_once boolean not null default false,
  shared_post_id uuid references public.posts(id) on delete set null,
  created_at timestamptz not null default now()
);
create index if not exists messages_conv_idx on public.messages (conversation_id, created_at);
create table if not exists public.message_opens (
  message_id bigint not null references public.messages(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  opened_at timestamptz not null default now(), primary key (message_id, user_id)
);
create table if not exists public.blocks (
  blocker uuid not null references public.profiles(id) on delete cascade,
  blocked uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(), primary key (blocker, blocked), check (blocker <> blocked)
);

create table if not exists public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 3 and 40),
  description text check (char_length(description) <= 140),
  emoji text not null default '👥', photo_url text,
  is_private boolean not null default false,
  add_policy text not null default 'everyone', edit_policy text not null default 'admins', send_policy text not null default 'everyone',
  created_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);
create table if not exists public.group_members (
  group_id uuid not null references public.groups(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  joined_at timestamptz not null default now(),
  role text not null default 'member', muted boolean not null default false, pinned boolean not null default false,
  cleared_at timestamptz, ringtone text not null default 'classic', theme text not null default 'default',
  last_read_at timestamptz not null default now(),
  primary key (group_id, user_id)
);
create index if not exists group_members_user_idx on public.group_members (user_id);
create table if not exists public.group_messages (
  id bigint generated always as identity primary key,
  group_id uuid not null references public.groups(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  body text, kind text not null default 'text',
  media_url text, file_name text, file_size bigint, duration_s integer,
  view_once boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists group_messages_idx on public.group_messages (group_id, created_at);
create table if not exists public.group_join_requests (
  group_id uuid not null references public.groups(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(), primary key (group_id, user_id)
);

-- ---------------------------------------------------------------------
-- 2. UPGRADE SECTION: brings an OLDER database up to the same final shape (does nothing on a new one)
-- ---------------------------------------------------------------------
alter table public.profiles add column if not exists cover_url text;
alter table public.posts add column if not exists cover_url text;
alter table public.posts add column if not exists trim_start numeric;
alter table public.posts add column if not exists trim_end numeric;
alter table public.comments add column if not exists media_url text;
alter table public.conversation_members add column if not exists muted boolean not null default false;
alter table public.conversation_members add column if not exists cleared_at timestamptz;
alter table public.messages add column if not exists kind text not null default 'text';
alter table public.messages add column if not exists media_url text;
alter table public.messages add column if not exists file_name text;
alter table public.messages add column if not exists file_size bigint;
alter table public.messages add column if not exists duration_s integer;
alter table public.messages add column if not exists view_once boolean not null default false;
alter table public.groups add column if not exists photo_url text;
alter table public.groups add column if not exists is_private boolean not null default false;
alter table public.groups add column if not exists add_policy text not null default 'everyone';
alter table public.groups add column if not exists edit_policy text not null default 'admins';
alter table public.groups add column if not exists send_policy text not null default 'everyone';
alter table public.group_members add column if not exists role text not null default 'member';
alter table public.group_members add column if not exists muted boolean not null default false;
alter table public.group_members add column if not exists pinned boolean not null default false;
alter table public.group_members add column if not exists cleared_at timestamptz;
alter table public.group_members add column if not exists ringtone text not null default 'classic';
alter table public.group_members add column if not exists theme text not null default 'default';
alter table public.group_members add column if not exists last_read_at timestamptz not null default now();
alter table public.group_messages add column if not exists kind text not null default 'text';
alter table public.group_messages add column if not exists media_url text;
alter table public.group_messages add column if not exists file_name text;
alter table public.group_messages add column if not exists file_size bigint;
alter table public.group_messages add column if not exists duration_s integer;
alter table public.group_messages add column if not exists view_once boolean not null default false;
alter table public.comments alter column body drop not null;
alter table public.messages alter column body drop not null;
alter table public.group_messages alter column body drop not null;

-- checks (dropped and re-added so the final rules always apply)
alter table public.posts drop constraint if exists posts_trim_check;
alter table public.posts add constraint posts_trim_check check (trim_start is null or (trim_end is not null and trim_start >= 0 and trim_end > trim_start));
alter table public.comments drop constraint if exists comments_body_check;
alter table public.comments add constraint comments_body_check check (body is null or char_length(body) between 1 and 500);
alter table public.comments drop constraint if exists comment_has_content;
alter table public.comments add constraint comment_has_content check (body is not null or media_url is not null);
alter table public.messages drop constraint if exists messages_kind_check;
alter table public.messages add constraint messages_kind_check check (kind in ('text','image','video','file','voice','system'));
alter table public.messages drop constraint if exists messages_body_check;
alter table public.messages add constraint messages_body_check check (body is null or char_length(body) <= 1000);
alter table public.messages drop constraint if exists message_has_content;
alter table public.messages add constraint message_has_content check (body is not null or media_url is not null);
alter table public.groups drop constraint if exists groups_add_policy_check;
alter table public.groups add constraint groups_add_policy_check check (add_policy in ('everyone','admins'));
alter table public.groups drop constraint if exists groups_edit_policy_check;
alter table public.groups add constraint groups_edit_policy_check check (edit_policy in ('everyone','admins'));
alter table public.groups drop constraint if exists groups_send_policy_check;
alter table public.groups add constraint groups_send_policy_check check (send_policy in ('everyone','admins'));
alter table public.group_members drop constraint if exists group_members_role_check;
alter table public.group_members add constraint group_members_role_check check (role in ('member','admin'));
alter table public.group_messages drop constraint if exists group_messages_kind_check;
alter table public.group_messages add constraint group_messages_kind_check check (kind in ('text','image','video','file','voice','system'));
alter table public.group_messages drop constraint if exists group_messages_body_check;
alter table public.group_messages add constraint group_messages_body_check check (body is null or char_length(body) <= 500);
alter table public.group_messages drop constraint if exists group_message_has_content;
alter table public.group_messages add constraint group_message_has_content check (body is not null or media_url is not null);

-- ---------------------------------------------------------------------
-- 3. HELPER FUNCTIONS
-- ---------------------------------------------------------------------
create or replace function public.are_friends(a uuid, b uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select auth.uid() in (a, b)
     and exists (select 1 from public.friendships f where f.user_a = least(a, b) and f.user_b = greatest(a, b));
$$;
create or replace function public.can_view_profile(target uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select target = auth.uid()
      or exists (select 1 from public.profiles p where p.id = target and p.privacy = 'public')
      or public.are_friends(auth.uid(), target);
$$;
create or replace function public.is_conversation_member(cid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.conversation_members m where m.conversation_id = cid and m.user_id = auth.uid());
$$;
create or replace function public.is_group_member(gid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.group_members m where m.group_id = gid and m.user_id = auth.uid());
$$;
create or replace function public.is_group_admin(gid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.group_members m where m.group_id = gid and m.user_id = auth.uid() and m.role = 'admin');
$$;
create or replace function public.can_edit_group(gid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.group_members m join public.groups g on g.id = m.group_id
                 where m.group_id = gid and m.user_id = auth.uid() and (m.role = 'admin' or g.edit_policy = 'everyone'));
$$;
create or replace function public.can_send_group_messages(gid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.group_members m join public.groups g on g.id = m.group_id
                 where m.group_id = gid and m.user_id = auth.uid() and (m.role = 'admin' or g.send_policy = 'everyone'));
$$;
create or replace function public.can_add_group_members(gid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.group_members m join public.groups g on g.id = m.group_id
                 where m.group_id = gid and m.user_id = auth.uid() and (g.add_policy = 'everyone' or m.role = 'admin'));
$$;
create or replace function public.friend_count(uid uuid)
returns integer language sql stable security definer set search_path = public as $$
  select count(*)::int from public.friendships f where uid in (f.user_a, f.user_b);
$$;
create or replace function public.username_available(p_username text)
returns boolean language sql stable security definer set search_path = public as $$
  select not exists (select 1 from public.profiles p where lower(p.username) = lower(p_username)
                     and p.id <> coalesce(auth.uid(), '00000000-0000-0000-0000-000000000000'::uuid));
$$;

-- ---------------------------------------------------------------------
-- 4. TRIGGERS
-- ---------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, name)
  values (new.id, coalesce(new.raw_user_meta_data->>'name', split_part(new.email, '@', 1)))
  on conflict (id) do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();

create or replace function public.protect_profile_columns()
returns trigger language plpgsql set search_path = public as $$
begin
  if current_user in ('authenticated', 'anon') then new.verified := old.verified; new.id := old.id; end if;
  return new;
end $$;
drop trigger if exists protect_profile on public.profiles;
create trigger protect_profile before update on public.profiles for each row execute function public.protect_profile_columns();

create or replace function public.handle_swipe()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.action in ('like', 'super') and exists (
       select 1 from public.swipes s where s.from_user = new.to_user and s.to_user = new.from_user and s.action in ('like', 'super')) then
    insert into public.friendships (user_a, user_b)
    values (least(new.from_user, new.to_user), greatest(new.from_user, new.to_user)) on conflict do nothing;
  end if;
  return new;
end $$;
drop trigger if exists on_swipe on public.swipes;
create trigger on_swipe after insert or update on public.swipes for each row execute function public.handle_swipe();

create or replace function public.handle_new_group()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.group_members (group_id, user_id, role) values (new.id, new.created_by, 'admin') on conflict do nothing;
  return new;
end $$;
drop trigger if exists on_group_created on public.groups;
create trigger on_group_created after insert on public.groups for each row execute function public.handle_new_group();

create or replace function public.protect_group_columns()
returns trigger language plpgsql set search_path = public as $$
begin
  if current_user in ('authenticated', 'anon') and not public.is_group_admin(old.id) then
    new.add_policy := old.add_policy; new.edit_policy := old.edit_policy; new.send_policy := old.send_policy; new.is_private := old.is_private;
  end if;
  new.created_by := old.created_by;
  return new;
end $$;
drop trigger if exists protect_group on public.groups;
create trigger protect_group before update on public.groups for each row execute function public.protect_group_columns();

create or replace function public.protect_member_role()
returns trigger language plpgsql set search_path = public as $$
begin
  if new.role is distinct from old.role and current_user in ('authenticated', 'anon') then
    if not public.is_group_admin(old.group_id)
       or exists (select 1 from public.groups g where g.id = old.group_id and g.created_by = old.user_id) then
      new.role := old.role;
    end if;
  end if;
  new.group_id := old.group_id; new.user_id := old.user_id;
  return new;
end $$;
drop trigger if exists protect_member on public.group_members;
create trigger protect_member before update on public.group_members for each row execute function public.protect_member_role();

-- ---------------------------------------------------------------------
-- 5. VIEWS + APP FUNCTIONS (old copies are removed first, so this never fails with "cannot drop columns from view")
-- ---------------------------------------------------------------------
drop function if exists public.get_discover(integer);
drop function if exists public.get_feed(integer);
drop view if exists public.groups_with_counts;
drop view if exists public.my_friends;
drop view if exists public.incoming_likes;
drop view if exists public.comments_with_counts;
drop view if exists public.feed_posts;
drop view if exists public.public_profiles;

create view public.public_profiles as
select p.id, p.name, p.username, p.photo_url, p.verified, p.intent, p.privacy,
       case when public.can_view_profile(p.id) then p.profession end as profession,
       case when public.can_view_profile(p.id) then p.state end as state,
       case when public.can_view_profile(p.id) then p.city end as city,
       case when public.can_view_profile(p.id) then p.bio end as bio,
       (p.last_seen_at is not null and p.last_seen_at > now() - interval '2 minutes') as online,
       p.created_at,
       case when public.can_view_profile(p.id) then p.cover_url end as cover_url
from public.profiles p
where p.onboarded or p.id = auth.uid();

create view public.feed_posts as
select p.id, p.user_id, p.body, p.media_url, p.media_type, p.shared_from, p.shared_post, p.created_at,
       (select count(*) from public.post_likes  x where x.post_id = p.id)::int as likes_count,
       (select count(*) from public.post_saves  x where x.post_id = p.id)::int as saves_count,
       (select count(*) from public.post_shares x where x.post_id = p.id)::int as shares_count,
       (select count(*) from public.comments    x where x.post_id = p.id)::int as comments_count,
       exists (select 1 from public.post_likes  x where x.post_id = p.id and x.user_id = auth.uid()) as liked_by_me,
       exists (select 1 from public.post_saves  x where x.post_id = p.id and x.user_id = auth.uid()) as saved_by_me,
       exists (select 1 from public.post_shares x where x.post_id = p.id and x.user_id = auth.uid()) as shared_by_me,
       exists (select 1 from public.comments    x where x.post_id = p.id and x.user_id = auth.uid()) as commented_by_me,
       p.trim_start, p.trim_end, p.cover_url
from public.posts p
where public.can_view_profile(p.user_id);

create view public.comments_with_counts as
select c.id, c.post_id, c.user_id, c.parent_id, c.body, c.created_at,
       (select count(*) from public.comment_likes x where x.comment_id = c.id)::int as likes_count,
       exists (select 1 from public.comment_likes x where x.comment_id = c.id and x.user_id = auth.uid()) as liked_by_me,
       exists (select 1 from public.comment_saves x where x.comment_id = c.id and x.user_id = auth.uid()) as saved_by_me,
       c.media_url
from public.comments c
where exists (select 1 from public.posts p where p.id = c.post_id and public.can_view_profile(p.user_id));

create view public.incoming_likes as
select s.from_user as user_id, (s.action = 'super') as super, s.created_at
from public.swipes s
where s.to_user = auth.uid() and s.action in ('like', 'super')
  and not public.are_friends(auth.uid(), s.from_user)
  and not exists (select 1 from public.swipes mine where mine.from_user = auth.uid() and mine.to_user = s.from_user);

create view public.my_friends as
select case when f.user_a = auth.uid() then f.user_b else f.user_a end as friend_id, f.created_at
from public.friendships f where auth.uid() in (f.user_a, f.user_b);

create view public.groups_with_counts as
select g.id, g.name, g.description, g.emoji, g.created_by, g.created_at,
       (select count(*) from public.group_members m where m.group_id = g.id)::int as member_count,
       exists (select 1 from public.group_members m where m.group_id = g.id and m.user_id = auth.uid()) as joined,
       g.photo_url, g.is_private
from public.groups g;

create function public.get_discover(p_limit integer default 20)
returns setof public.public_profiles language sql stable security definer set search_path = public as $$
  select pp.* from public.public_profiles pp
  where pp.id <> auth.uid() and not public.are_friends(auth.uid(), pp.id)
    and not exists (select 1 from public.swipes s where s.from_user = auth.uid() and s.to_user = pp.id)
  order by exists (select 1 from public.swipes s2 where s2.from_user = pp.id and s2.to_user = auth.uid() and s2.action in ('like', 'super')) desc, random()
  limit greatest(1, least(p_limit, 50));
$$;
create function public.get_feed(p_limit integer default 20)
returns setof public.feed_posts language sql stable security definer set search_path = public as $$
  select f.* from public.feed_posts f
  where not exists (select 1 from public.post_views v where v.post_id = f.id and v.user_id = auth.uid())
  order by random() limit greatest(1, least(p_limit, 50));
$$;
create or replace function public.reset_seen()
returns void language sql security definer set search_path = public as $$
  delete from public.post_views where user_id = auth.uid();
$$;
create or replace function public.start_chat(other uuid)
returns uuid language plpgsql security definer set search_path = public as $$
declare me uuid := auth.uid(); cid uuid;
begin
  if me is null then raise exception 'not signed in'; end if;
  if not (public.are_friends(me, other) or exists (
        select 1 from public.group_members a join public.group_members b on a.group_id = b.group_id where a.user_id = me and b.user_id = other)) then
    raise exception 'you can only message friends or people in your groups';
  end if;
  if exists (select 1 from public.blocks where (blocker = other and blocked = me) or (blocker = me and blocked = other)) then
    raise exception 'this chat is not available';
  end if;
  select a.conversation_id into cid from public.conversation_members a
  join public.conversation_members b on b.conversation_id = a.conversation_id
  where a.user_id = me and b.user_id = other limit 1;
  if cid is null then
    insert into public.conversations default values returning id into cid;
    insert into public.conversation_members (conversation_id, user_id) values (cid, me), (cid, other);
  end if;
  return cid;
end $$;
create or replace function public.review_join_request(p_group uuid, p_user uuid, p_accept boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_group_admin(p_group) then raise exception 'only admins can review requests'; end if;
  if p_accept then insert into public.group_members (group_id, user_id) values (p_group, p_user) on conflict do nothing; end if;
  delete from public.group_join_requests where group_id = p_group and user_id = p_user;
end $$;

-- ---------------------------------------------------------------------
-- 6. ROW LEVEL SECURITY (who can read / write what)
-- ---------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.friendships enable row level security;
alter table public.swipes enable row level security;
alter table public.posts enable row level security;
alter table public.post_likes enable row level security;
alter table public.post_saves enable row level security;
alter table public.post_shares enable row level security;
alter table public.post_views enable row level security;
alter table public.comments enable row level security;
alter table public.comment_likes enable row level security;
alter table public.comment_saves enable row level security;
alter table public.comment_shares enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.message_opens enable row level security;
alter table public.blocks enable row level security;
alter table public.groups enable row level security;
alter table public.group_members enable row level security;
alter table public.group_messages enable row level security;
alter table public.group_join_requests enable row level security;

drop policy if exists "profiles_select_own" on public.profiles;
create policy "profiles_select_own" on public.profiles for select to authenticated using (id = auth.uid());
drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own" on public.profiles for insert to authenticated with check (id = auth.uid());
drop policy if exists "profiles_update_own" on public.profiles;
create policy "profiles_update_own" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists "friendships_select" on public.friendships;
create policy "friendships_select" on public.friendships for select to authenticated using (auth.uid() in (user_a, user_b));
drop policy if exists "friendships_delete" on public.friendships;
create policy "friendships_delete" on public.friendships for delete to authenticated using (auth.uid() in (user_a, user_b));

drop policy if exists "swipes_select" on public.swipes;
create policy "swipes_select" on public.swipes for select to authenticated using (from_user = auth.uid() or (to_user = auth.uid() and action in ('like', 'super')));
drop policy if exists "swipes_insert" on public.swipes;
create policy "swipes_insert" on public.swipes for insert to authenticated with check (from_user = auth.uid());
drop policy if exists "swipes_update" on public.swipes;
create policy "swipes_update" on public.swipes for update to authenticated using (from_user = auth.uid()) with check (from_user = auth.uid());
drop policy if exists "swipes_delete" on public.swipes;
create policy "swipes_delete" on public.swipes for delete to authenticated using (from_user = auth.uid());

drop policy if exists "posts_select" on public.posts;
create policy "posts_select" on public.posts for select to authenticated using (public.can_view_profile(user_id));
drop policy if exists "posts_insert" on public.posts;
create policy "posts_insert" on public.posts for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "posts_update" on public.posts;
create policy "posts_update" on public.posts for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists "posts_delete" on public.posts;
create policy "posts_delete" on public.posts for delete to authenticated using (user_id = auth.uid());

do $$
declare t text;
begin
  foreach t in array array['post_likes','post_saves','post_shares','post_views'] loop
    execute format('drop policy if exists "%1$s_select" on public.%1$s', t);
    execute format('create policy "%1$s_select" on public.%1$s for select to authenticated using (user_id = auth.uid())', t);
    execute format('drop policy if exists "%1$s_insert" on public.%1$s', t);
    execute format('create policy "%1$s_insert" on public.%1$s for insert to authenticated with check (user_id = auth.uid() and exists (select 1 from public.posts p where p.id = post_id))', t);
    execute format('drop policy if exists "%1$s_delete" on public.%1$s', t);
    execute format('create policy "%1$s_delete" on public.%1$s for delete to authenticated using (user_id = auth.uid())', t);
  end loop;
  foreach t in array array['comment_likes','comment_saves','comment_shares'] loop
    execute format('drop policy if exists "%1$s_select" on public.%1$s', t);
    execute format('create policy "%1$s_select" on public.%1$s for select to authenticated using (user_id = auth.uid())', t);
    execute format('drop policy if exists "%1$s_insert" on public.%1$s', t);
    execute format('create policy "%1$s_insert" on public.%1$s for insert to authenticated with check (user_id = auth.uid() and exists (select 1 from public.comments c where c.id = comment_id))', t);
    execute format('drop policy if exists "%1$s_delete" on public.%1$s', t);
    execute format('create policy "%1$s_delete" on public.%1$s for delete to authenticated using (user_id = auth.uid())', t);
  end loop;
end $$;

drop policy if exists "comments_select" on public.comments;
create policy "comments_select" on public.comments for select to authenticated using (exists (select 1 from public.posts p where p.id = post_id));
drop policy if exists "comments_insert" on public.comments;
create policy "comments_insert" on public.comments for insert to authenticated with check (user_id = auth.uid() and exists (select 1 from public.posts p where p.id = post_id));
drop policy if exists "comments_delete" on public.comments;
create policy "comments_delete" on public.comments for delete to authenticated using (user_id = auth.uid() or exists (select 1 from public.posts p where p.id = post_id and p.user_id = auth.uid()));

drop policy if exists "conversations_select" on public.conversations;
create policy "conversations_select" on public.conversations for select to authenticated using (public.is_conversation_member(id));
drop policy if exists "conv_members_select" on public.conversation_members;
create policy "conv_members_select" on public.conversation_members for select to authenticated using (public.is_conversation_member(conversation_id));
drop policy if exists "conv_members_update_own" on public.conversation_members;
create policy "conv_members_update_own" on public.conversation_members for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists "messages_select" on public.messages;
create policy "messages_select" on public.messages for select to authenticated using (public.is_conversation_member(conversation_id));
drop policy if exists "messages_insert" on public.messages;
create policy "messages_insert" on public.messages for insert to authenticated with check (sender_id = auth.uid() and public.is_conversation_member(conversation_id));
drop policy if exists "message_opens_select" on public.message_opens;
create policy "message_opens_select" on public.message_opens for select to authenticated using (user_id = auth.uid() or exists (select 1 from public.messages m where m.id = message_id and m.sender_id = auth.uid()));
drop policy if exists "message_opens_insert" on public.message_opens;
create policy "message_opens_insert" on public.message_opens for insert to authenticated with check (user_id = auth.uid() and exists (select 1 from public.messages m where m.id = message_id));
drop policy if exists "blocks_select" on public.blocks;
create policy "blocks_select" on public.blocks for select to authenticated using (blocker = auth.uid());
drop policy if exists "blocks_insert" on public.blocks;
create policy "blocks_insert" on public.blocks for insert to authenticated with check (blocker = auth.uid());
drop policy if exists "blocks_delete" on public.blocks;
create policy "blocks_delete" on public.blocks for delete to authenticated using (blocker = auth.uid());

drop policy if exists "groups_select" on public.groups;
create policy "groups_select" on public.groups for select to authenticated using (true);
drop policy if exists "groups_insert" on public.groups;
create policy "groups_insert" on public.groups for insert to authenticated with check (created_by = auth.uid());
drop policy if exists "groups_update" on public.groups;
create policy "groups_update" on public.groups for update to authenticated using (public.can_edit_group(id)) with check (public.can_edit_group(id));
drop policy if exists "groups_delete" on public.groups;
create policy "groups_delete" on public.groups for delete to authenticated using (created_by = auth.uid());
drop policy if exists "group_members_select" on public.group_members;
create policy "group_members_select" on public.group_members for select to authenticated using (user_id = auth.uid() or public.is_group_member(group_id));
drop policy if exists "group_members_join" on public.group_members;
create policy "group_members_join" on public.group_members for insert to authenticated
  with check ((user_id = auth.uid() and exists (select 1 from public.groups g where g.id = group_id and not g.is_private)) or public.can_add_group_members(group_id));
drop policy if exists "group_members_update_own" on public.group_members;
create policy "group_members_update_own" on public.group_members for update to authenticated
  using (user_id = auth.uid() or public.is_group_admin(group_id)) with check (user_id = auth.uid() or public.is_group_admin(group_id));
drop policy if exists "group_members_leave" on public.group_members;
create policy "group_members_leave" on public.group_members for delete to authenticated using (user_id = auth.uid() or public.is_group_admin(group_id));
drop policy if exists "group_messages_select" on public.group_messages;
create policy "group_messages_select" on public.group_messages for select to authenticated using (public.is_group_member(group_id));
drop policy if exists "group_messages_insert" on public.group_messages;
create policy "group_messages_insert" on public.group_messages for insert to authenticated with check (sender_id = auth.uid() and public.can_send_group_messages(group_id));
drop policy if exists "gjr_select" on public.group_join_requests;
create policy "gjr_select" on public.group_join_requests for select to authenticated using (user_id = auth.uid() or public.is_group_admin(group_id));
drop policy if exists "gjr_insert" on public.group_join_requests;
create policy "gjr_insert" on public.group_join_requests for insert to authenticated
  with check (user_id = auth.uid() and exists (select 1 from public.groups g where g.id = group_id and g.is_private) and not public.is_group_member(group_id));
drop policy if exists "gjr_delete" on public.group_join_requests;
create policy "gjr_delete" on public.group_join_requests for delete to authenticated using (user_id = auth.uid() or public.is_group_admin(group_id));

-- ---------------------------------------------------------------------
-- 7. WHO MAY CALL WHAT
-- ---------------------------------------------------------------------
revoke all on public.public_profiles, public.feed_posts, public.comments_with_counts, public.incoming_likes, public.my_friends, public.groups_with_counts from anon;
grant select on public.public_profiles, public.feed_posts, public.comments_with_counts, public.incoming_likes, public.my_friends, public.groups_with_counts to authenticated;
revoke execute on function public.handle_new_group(), public.handle_new_user(), public.handle_swipe(), public.protect_profile_columns(), public.protect_group_columns(), public.protect_member_role() from public, anon, authenticated;
revoke execute on function public.are_friends(uuid, uuid), public.can_view_profile(uuid), public.is_conversation_member(uuid), public.is_group_member(uuid), public.is_group_admin(uuid), public.can_edit_group(uuid), public.can_send_group_messages(uuid), public.can_add_group_members(uuid) from public, anon;
grant execute on function public.are_friends(uuid, uuid), public.can_view_profile(uuid), public.is_conversation_member(uuid), public.is_group_member(uuid), public.is_group_admin(uuid), public.can_edit_group(uuid), public.can_send_group_messages(uuid), public.can_add_group_members(uuid) to authenticated;
revoke execute on function public.get_discover(integer), public.get_feed(integer), public.reset_seen(), public.start_chat(uuid), public.friend_count(uuid), public.username_available(text), public.review_join_request(uuid, uuid, boolean) from anon, public;
grant execute on function public.get_discover(integer), public.get_feed(integer), public.reset_seen(), public.start_chat(uuid), public.friend_count(uuid), public.username_available(text), public.review_join_request(uuid, uuid, boolean) to authenticated;

-- ---------------------------------------------------------------------
-- 8. FILE STORAGE
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public) values ('avatars', 'avatars', true) on conflict (id) do nothing;
insert into storage.buckets (id, name, public, file_size_limit) values ('posts', 'posts', true, 52428800) on conflict (id) do nothing;
do $$
declare b text;
begin
  foreach b in array array['avatars','posts'] loop
    execute format('drop policy if exists "%1$s_read" on storage.objects', b);
    execute format('create policy "%1$s_read" on storage.objects for select using (bucket_id = %2$L)', b, b);
    execute format('drop policy if exists "%1$s_write_own" on storage.objects', b);
    execute format('create policy "%1$s_write_own" on storage.objects for insert to authenticated with check (bucket_id = %2$L and (storage.foldername(name))[1] = auth.uid()::text)', b, b);
    execute format('drop policy if exists "%1$s_update_own" on storage.objects', b);
    execute format('create policy "%1$s_update_own" on storage.objects for update to authenticated using (bucket_id = %2$L and (storage.foldername(name))[1] = auth.uid()::text)', b, b);
    execute format('drop policy if exists "%1$s_delete_own" on storage.objects', b);
    execute format('create policy "%1$s_delete_own" on storage.objects for delete to authenticated using (bucket_id = %2$L and (storage.foldername(name))[1] = auth.uid()::text)', b, b);
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- 9. REALTIME (new chat messages appear instantly)
-- ---------------------------------------------------------------------
do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'messages') then
    alter publication supabase_realtime add table public.messages;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'group_messages') then
    alter publication supabase_realtime add table public.group_messages;
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 10. NOTIFICATIONS (likes are anonymous counts; comments and replies show the commenter's name)
-- ---------------------------------------------------------------------
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  type text not null check (type in ('like','comment','reply')),
  post_id uuid references public.posts(id) on delete cascade,
  comment_id uuid references public.comments(id) on delete cascade,
  actor_name text, snippet text, count integer not null default 1,
  created_at timestamptz not null default now(), read_at timestamptz
);
create index if not exists notifications_user_idx on public.notifications (user_id, created_at desc);
alter table public.notifications enable row level security;
drop policy if exists "notifications_select" on public.notifications;
create policy "notifications_select" on public.notifications for select to authenticated using (user_id = auth.uid());
drop policy if exists "notifications_update" on public.notifications;
create policy "notifications_update" on public.notifications for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists "notifications_delete" on public.notifications;
create policy "notifications_delete" on public.notifications for delete to authenticated using (user_id = auth.uid());

create or replace function public.notify_like()
returns trigger language plpgsql security definer set search_path = public as $$
declare owner uuid; snip text; existing uuid;
begin
  select user_id, left(coalesce(body, ''), 60) into owner, snip from public.posts where id = new.post_id;
  if owner is null or owner = new.user_id then return new; end if;
  select id into existing from public.notifications where user_id = owner and type = 'like' and post_id = new.post_id and read_at is null limit 1;
  if existing is not null then update public.notifications set count = count + 1, created_at = now() where id = existing;
  else insert into public.notifications (user_id, type, post_id, snippet) values (owner, 'like', new.post_id, snip); end if;
  return new;
end $$;
drop trigger if exists on_like_notify on public.post_likes;
create trigger on_like_notify after insert on public.post_likes for each row execute function public.notify_like();

create or replace function public.notify_comment()
returns trigger language plpgsql security definer set search_path = public as $$
declare owner uuid; aname text; snip text; parent_author uuid;
begin
  select user_id into owner from public.posts where id = new.post_id;
  select coalesce(nullif(name, ''), username, 'Someone') into aname from public.profiles where id = new.user_id;
  snip := left(coalesce(new.body, 'sent a photo'), 80);
  if new.parent_id is not null then
    select user_id into parent_author from public.comments where id = new.parent_id;
    if parent_author is not null and parent_author <> new.user_id then
      insert into public.notifications (user_id, type, post_id, comment_id, actor_name, snippet) values (parent_author, 'reply', new.post_id, new.id, aname, snip);
    end if;
  end if;
  if owner is not null and owner <> new.user_id and owner is distinct from parent_author then
    insert into public.notifications (user_id, type, post_id, comment_id, actor_name, snippet) values (owner, 'comment', new.post_id, new.id, aname, snip);
  end if;
  return new;
end $$;
drop trigger if exists on_comment_notify on public.comments;
create trigger on_comment_notify after insert on public.comments for each row execute function public.notify_comment();
revoke execute on function public.notify_like(), public.notify_comment() from public, anon, authenticated;
do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'notifications') then
    alter publication supabase_realtime add table public.notifications;
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 11. PUSH NOTIFICATIONS (pop-up + sound, even on the lock screen)
-- The cloud function "send-push" (supabase/functions/send-push/index.ts) must be deployed, and the private keys
-- inserted into public.push_config (keys: vapid_public, vapid_private, subject, secret, function_url). They are NOT stored in this file.
-- ---------------------------------------------------------------------
create extension if not exists pg_net with schema extensions;
create table if not exists public.push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  endpoint text not null unique, p256dh text not null, auth text not null, user_agent text,
  created_at timestamptz not null default now());
create index if not exists push_subscriptions_user_idx on public.push_subscriptions (user_id);
alter table public.push_subscriptions enable row level security;
drop policy if exists "push_subs_select" on public.push_subscriptions;
create policy "push_subs_select" on public.push_subscriptions for select to authenticated using (user_id = auth.uid());
drop policy if exists "push_subs_delete" on public.push_subscriptions;
create policy "push_subs_delete" on public.push_subscriptions for delete to authenticated using (user_id = auth.uid());
create table if not exists public.push_config (key text primary key, value text not null);
alter table public.push_config enable row level security;
revoke all on public.push_config from anon, authenticated;

create or replace function public.register_push(p_endpoint text, p_p256dh text, p_auth text, p_ua text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  insert into public.push_subscriptions (user_id, endpoint, p256dh, auth, user_agent)
  values (auth.uid(), p_endpoint, p_p256dh, p_auth, left(p_ua, 300))
  on conflict (endpoint) do update set user_id = auth.uid(), p256dh = excluded.p256dh, auth = excluded.auth, user_agent = excluded.user_agent, created_at = now();
end $$;
create or replace function public.unregister_push(p_endpoint text)
returns void language sql security definer set search_path = public as $$
  delete from public.push_subscriptions where endpoint = p_endpoint and user_id = auth.uid();
$$;
create or replace function public.push_send(p_user uuid, p_title text, p_body text, p_url text, p_tag text)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare secret text; base text;
begin
  select value into secret from public.push_config where key = 'secret';
  select value into base from public.push_config where key = 'function_url';
  if secret is null or base is null then return; end if;
  if not exists (select 1 from public.push_subscriptions where user_id = p_user) then return; end if;
  perform net.http_post(url := base, headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', secret),
    body := jsonb_build_object('user_id', p_user, 'title', p_title, 'body', p_body, 'url', p_url, 'tag', p_tag));
end $$;
create or replace function public.notify_push()
returns trigger language plpgsql security definer set search_path = public as $$
declare prefs jsonb; t text; b text;
begin
  select p.prefs into prefs from public.profiles p where p.id = new.user_id;
  if coalesce(prefs->>'likes', 'true') = 'false' then return new; end if;
  if new.type = 'like' then t := 'New like'; b := 'Your post got a new like' || case when coalesce(new.snippet, '') <> '' then ' · “' || new.snippet || '”' else '' end;
  elsif new.type = 'reply' then t := coalesce(new.actor_name, 'Someone') || ' replied to you'; b := coalesce(new.snippet, '');
  else t := coalesce(new.actor_name, 'Someone') || ' commented on your post'; b := coalesce(new.snippet, ''); end if;
  perform public.push_send(new.user_id, t, b, '/?n=' || new.id::text || '&p=' || coalesce(new.post_id::text, ''), 'vb-n-' || new.id::text);
  return new;
exception when others then
  return new;
end $$;
drop trigger if exists on_notification_push on public.notifications;
create trigger on_notification_push after insert on public.notifications for each row execute function public.notify_push();
create or replace function public.send_test_push()
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  perform public.push_send(auth.uid(), 'VIBEITY', 'Notifications are working on this phone. 🎉', '/', 'vb-test');
end $$;
revoke execute on function public.push_send(uuid, text, text, text, text), public.notify_push() from public, anon, authenticated;
revoke execute on function public.register_push(text, text, text, text), public.unregister_push(text), public.send_test_push() from public, anon;
grant execute on function public.register_push(text, text, text, text), public.unregister_push(text), public.send_test_push() to authenticated;
-- done.
