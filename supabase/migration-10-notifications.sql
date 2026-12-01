-- Applied to project obzmukyyfxxtqufabjjz (record of what was run). Safe to re-run.
-- Likes, comments and replies on your posts create a notification for you.
-- Likes stay anonymous (a count only). Comments and replies show the commenter's name.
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
