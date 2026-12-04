# VIBEITY: deploy + backend status

## Files that go on GitHub / Vercel (upload ALL of these, keep the same folder layout)
```
index.html
manifest.webmanifest
icons/
  apple-touch-icon.png
  favicon-32.png
  icon-192.png
  icon-512.png
  icon-maskable-512.png
  icon-1024.png
.gitignore
supabase/schema.sql      (optional, for your records)
BACKEND_SETUP.md         (optional)
```
Do NOT upload `.env` (it is in `.gitignore`). `index.html` already contains the public Supabase URL and anon key, so the site works without it.

## Deploy steps
1. Unzip `vibeity-site.zip`.
2. GitHub: open your repository -> **Add file -> Upload files** -> drag in everything inside the unzipped folder (including the `icons` and `supabase` folders) -> **Commit changes**.
3. Vercel: **Add New -> Project -> Import** your GitHub repository -> Framework: **Other** -> leave Build Command empty and Output Directory as `./` -> **Deploy**.
4. Copy your live address (for example `https://vibeity.vercel.app`).
5. Supabase dashboard -> project VIBEITY -> **Authentication -> URL Configuration**:
   - **Site URL** = your live address.
   - **Redirect URLs** = add the same address (and your custom domain later).
6. Supabase dashboard -> **Authentication -> Providers -> Email**: for testing you can turn **Confirm email** OFF so sign-up logs in immediately. Turn it back ON before launch.

## What works on the real database now (Phase 2)
- Create account, log in, log out, forgot password
- All 11 sign-up steps saved (relationship/friendship, gender, profession, location, username, bio, photo)
- Profile photo uploaded to Supabase Storage
- Username must be unique (checked live)
- Public / private switch, "I'm here for" and notification choices saved
- "Online" status updates every minute
- Refreshing the page keeps you logged in

## Still in your browser only (next phases)
Posts, reels, likes, comments, saves, shares (Phase 3), swipes/matches/friends (Phase 4), chats (Phase 5), groups (Phase 6). Demo mode shows how all of these will look and never touches the database.

## Test checklist
1. Open the live site, create an account.
2. Finish the 11 steps (add a photo and username).
3. Supabase -> Table Editor -> `profiles`: your row shows name, username, photo_url, onboarded = true.
4. Supabase -> Storage -> `avatars`: a folder with your user id and `avatar.jpg`.
5. Refresh the site: you stay logged in. Log out and log in again: you go straight to the app.

## Added in the chat/groups update
- Database already updated live (see `supabase/migration-06-chat-media-groups.sql`): image comments, chat media + view once, mute/clear/block, group photo, admins, who-can-add-members, group personal settings.
- Chat photos, videos, files and voice notes are stored in the browser (IndexedDB) for now. They move to Supabase Storage in the chat phase.
- Voice calls are a demo screen for now (ringing tone, mute, timer). Real calling needs WebRTC and is planned with the chat phase.
- Legal text lives in `legal/` (Terms, Data Policy, Community Guidelines) and is also built into the app (Settings -> Info and Terms).
- Support email is set in two places in `index.html`: the `SUPPORT_EMAIL` constant (Help sheet) and the legal text. Change it there if you want a different address.

## Phase 3 status: posts, feed, likes, saves, shares and comments are now on the real database
Works for real accounts (demo mode stays separate and never touches the database):
- Posting text, photos and videos: files go to Supabase Storage (`posts` bucket), the post goes in the `posts` table.
- For You feed: loaded from the database; a post you have watched is recorded and does not come back.
- Likes, saves and shares: stored per person, shown to everyone as numbers only (never who).
- Comments, replies, comment photos, comment likes, saves and shares: stored in the database.
- Profile grid and Saved tab: loaded from the database; unsaving removes it from Saved and from the database.
- Private accounts: their posts only reach friends (enforced by the database).

Still to come: Phase 4 (swipes, matches, friend requests and friends in the database), Phase 5 (chats and calls), Phase 6 (groups).
Until Phase 4, real accounts cannot become friends in the database, so a private account's posts stay hidden from other real users.
Test posts you made on a real account before Phase 3 lived only in the browser and are cleared on first sign-in.

## How to test Phase 3 on your live site (two accounts needed)
1. Account A: post a text post and a photo post. In Supabase -> Table Editor -> `posts` you see two rows, and Storage -> `posts` shows a folder with A's id.
2. Account B (another browser or private window): the For You feed shows A's posts. Like, save, comment (try a photo comment) and share one.
3. Supabase -> `post_likes`, `post_saves`, `comments`, `post_shares` each show rows. On A's phone the numbers go up but A cannot see who did it.
4. Watch a few posts, refresh: the watched posts do not return (`post_views` has rows).
5. Make account A private, then check B can no longer see A's posts.

## Latest update (full-screen reels, post screen, crop/trim, search, private groups)
- Database already updated live (see `supabase/migration-08-cover-trim-private-groups.sql`): profile cover, video trim points, public/private groups with join requests.
- Email sending: see `BREVO_SMTP_STEPS.md`.
- Group chat messages and group member lists are still stored in the browser. They move to the database in the groups phase.
- Videos are trimmed without re-encoding: the full video is uploaded and playback uses the part you chose.

## Fix-list update (passwords, no demo, responsive, speed, background posting, covers, delete, notifications)
- UPLOAD THE NEW `assets/` FOLDER together with `index.html`. The big images now load from there (the page went from 2.1 MB to 0.4 MB and the images are cached by the phone).
- Database: `supabase/migration-09-post-cover.sql` is already applied (video cover picture).
- Demo mode and demo data are removed. Anything left on a phone from earlier tests is wiped on the next open.
- Posts upload in the background: the post screen closes at once, a banner shows progress, and the new post appears at the top of Reels when finished.
- You can delete any of your posts on your profile (trash icon on each post) or from the delete button on your own reel. Photos, videos and covers are removed from storage too.
- Message notifications are on unless turned off in Settings -> Notifications. They fire the moment a message arrives (banner inside the app plus a phone/browser notification). Real users can only message each other after Phase 4 (friends) and Phase 5 (chats on the database). Notifications while the app is fully closed need web push, which is part of Phase 5.

## supabase/schema.sql is now the complete, current schema
It works on a brand-new project AND can be re-run on an existing one (the old copy failed with "cannot drop columns from view"). You do NOT need to run it on the VIBEITY project you already have: everything is already in place.

## Update: reset-password page, likes + comments notifications, home screen
- Password reset: the link in the email now opens a "Create a new password" page (it used to log you straight in). The page shows only the two new-password boxes. If the link has expired the app says so and offers a new one. In Supabase -> Authentication -> URL Configuration, your live address must be in Site URL and Redirect URLs.
- Notifications: a bell appears at the top. Likes (anonymous count) and comments/replies (with the commenter's name) on your posts are listed there, with an unread badge, and pop up as a banner while the app is open. Switch them off in Settings -> Notifications -> Likes and comments. Database part already applied: `supabase/migration-10-notifications.sql`.
- Alerts while the app is fully CLOSED need web push (comes with Phase 5).
- Add to home screen: Settings -> Notifications -> "Add VIBEITY to my home screen" shows the steps for your phone.

## Update: searchable state/city, hold for 2x, double-tap tabs, invite friends
- "Where are you from?" (sign-up and Edit profile) has a search list: all 36 states + FCT with 559 major cities and towns. Pick the state first, or search a city and its state fills in. Not in the list? Type it and tap "Use ...". "Outside Nigeria" is offered for people abroad.
- Touch and hold a video in Reels to play it at 2x; let go to return to normal. Tapping still pauses and plays.
- Double-tap Reels, Discover, Messages, Explore or Profile in the bottom bar to refresh that page and jump to the top (Reels loads fresh reels).
- Contacts: iPhone/Safari does not allow websites to read contacts (Apple's rule). The app now explains this and offers Share / Copy invite link.

## Update: push notifications with sound on the lock screen, and every screen size
- NEW FILE `sw.js` (must sit next to index.html): the service worker that shows notifications when the app is closed or the phone is locked.
- Database + cloud function are ALREADY deployed on your VIBEITY project (migration 11 and the function `send-push`). Nothing to run. Private keys are stored only in your database table `push_config` (nobody can read it from the app).
- Turn it on: open VIBEITY -> Settings -> Notifications -> "Turn on". On iPhone this ONLY works from the Home Screen app (iOS 16.4 or newer): Safari -> Share -> Add to Home Screen -> open from the new icon -> Settings -> Notifications -> Turn on -> Allow.
- The sound is your phone's own notification sound. It follows your phone's volume, the silent switch and Focus / Do Not Disturb. A website cannot override that.
- Today pushes are sent for likes, comments and replies. Messages will get push the same way when chats move to the database (Phase 5).
- Layout: the app now keeps clear of the iPhone notch / Dynamic Island, the home bar, the side notch in landscape and the keyboard. Chats open full-screen on phones.
