-- Your settings. Run this once in the Supabase SQL editor, after `supabase db push`.
-- Change the three values first. Running it again just updates them.

insert into public.app_settings (key, value) values
  -- Client ID of your app in the Spotify Developer Dashboard
  ('spotify_client_id', 'YOUR_SPOTIFY_CLIENT_ID'),
  -- Sites allowed to start a login, comma-separated, no slash at the end
  ('app_origins', 'https://YOUR-SITE.vercel.app'),
  -- Your backend's address, used by the timer that saves plays every 20 minutes
  ('api_url', 'https://YOUR_PROJECT_REF.supabase.co/functions/v1/api')
on conflict (key) do update set value = excluded.value;
