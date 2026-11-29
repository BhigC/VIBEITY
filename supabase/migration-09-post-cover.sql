-- Applied to project obzmukyyfxxtqufabjjz (record of what was run). Safe to re-run.
alter table public.posts add column if not exists cover_url text;   -- cover picture for video posts
-- view feed_posts was re-created with cover_url added at the end (same columns as before otherwise).
