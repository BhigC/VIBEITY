-- Applied to project obzmukyyfxxtqufabjjz (record of what was run). Safe to re-run.
-- Push notifications that pop up with the phone's sound, even on the lock screen.
-- The private keys live in public.push_config (no policies: only the server can read it). They are NOT in this file.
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
-- functions: register_push(), unregister_push(), push_send(), notify_push() trigger on notifications, send_test_push()
-- (full definitions are in schema.sql, section 11)
