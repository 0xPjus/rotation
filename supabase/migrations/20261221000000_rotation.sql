-- Rotation: the whole database.
--
-- Every table has row level security on and no policies, and the anon and authenticated
-- roles have no access. Only the api edge function (secret key) reads or writes anything,
-- through the app_* functions below.

create extension if not exists pg_net;
create extension if not exists pg_cron;

-- ---------- People, logins and friends ----------

create table public.profiles (
  id uuid primary key default gen_random_uuid(),
  spotify_id text not null unique,
  display_name text not null,
  avatar_url text,
  spotify_url text,
  invite_code text not null unique default substr(replace(gen_random_uuid()::text, '-', ''), 1, 12),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.spotify_tokens (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  refresh_token text not null,
  access_token text,
  expires_at timestamptz,
  scope text,
  revoked_at timestamptz,
  updated_at timestamptz not null default now()
);

create table public.sessions (
  token_hash text primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  last_used_at timestamptz not null default now()
);
create index sessions_user_id_idx on public.sessions (user_id);

create table public.friendships (
  user_id uuid not null references public.profiles (id) on delete cascade,
  friend_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, friend_id),
  constraint friendships_not_self check (user_id <> friend_id)
);
create index friendships_friend_id_idx on public.friendships (friend_id);

create table public.stats_cache (
  user_id uuid not null references public.profiles (id) on delete cascade,
  kind text not null,
  data jsonb not null,
  fetched_at timestamptz not null default now(),
  primary key (user_id, kind)
);

create table public.app_settings (
  key text primary key,
  value text not null
);

-- A login that has started but not finished yet.
create table public.auth_requests (
  state text primary key,
  verifier text not null,
  return_to text not null,
  nonce_hash text not null,
  created_at timestamptz not null default now()
);

create table public.login_tickets (
  ticket_hash text primary key,
  user_id uuid not null references public.profiles (id) on delete cascade,
  nonce_hash text not null,
  created_at timestamptz not null default now()
);
create index login_tickets_user_id_idx on public.login_tickets (user_id);

-- ---------- Listening history ----------

create table public.tracks (
  id text primary key,
  data jsonb not null,
  updated_at timestamptz not null default now()
);

create table public.plays (
  user_id uuid not null references public.profiles (id) on delete cascade,
  played_at timestamptz not null,
  track_id text not null references public.tracks (id),
  duration_ms integer not null,
  primary key (user_id, played_at)
);
create index plays_track_id_idx on public.plays (track_id);

alter table public.profiles enable row level security;
alter table public.spotify_tokens enable row level security;
alter table public.sessions enable row level security;
alter table public.friendships enable row level security;
alter table public.stats_cache enable row level security;
alter table public.app_settings enable row level security;
alter table public.auth_requests enable row level security;
alter table public.login_tickets enable row level security;
alter table public.tracks enable row level security;
alter table public.plays enable row level security;

revoke all on table public.profiles, public.spotify_tokens, public.sessions, public.friendships,
  public.stats_cache, public.app_settings, public.auth_requests, public.login_tickets,
  public.tracks, public.plays from anon, authenticated;

-- ---------- Accounts, sessions, friends and cached stats ----------
-- The edge function calls these through /rest/v1/rpc.

create function public.app_profile_json(p public.profiles)
returns jsonb language sql immutable set search_path = '' as $$
  select jsonb_build_object('id', p.id, 'name', p.display_name, 'avatar', p.avatar_url, 'url', p.spotify_url)
$$;

create function public.app_me(p_user uuid)
returns jsonb language sql stable set search_path = '' as $$
  select public.app_profile_json(p) || jsonb_build_object(
    'invite_code', p.invite_code,
    'friends', coalesce((
      select jsonb_agg(public.app_profile_json(f) || jsonb_build_object('since', fr.created_at) order by fr.created_at)
      from public.friendships fr
      join public.profiles f on f.id = fr.friend_id
      where fr.user_id = p.id
    ), '[]'::jsonb)
  )
  from public.profiles p
  where p.id = p_user
$$;

create function public.app_session_user(p_hash text)
returns uuid language plpgsql set search_path = '' as $$
declare
  v_user uuid;
  v_last timestamptz;
begin
  select user_id, last_used_at into v_user, v_last from public.sessions where token_hash = p_hash;
  if v_user is null then
    return null;
  end if;
  if v_last < now() - interval '180 days' then
    delete from public.sessions where token_hash = p_hash;
    return null;
  end if;
  if v_last < now() - interval '1 hour' then
    update public.sessions set last_used_at = now() where token_hash = p_hash;
  end if;
  return v_user;
end;
$$;

create function public.app_logout(p_hash text)
returns void language sql set search_path = '' as $$
  delete from public.sessions where token_hash = p_hash;
$$;

create function public.app_view(p_viewer uuid, p_target uuid)
returns jsonb language sql stable set search_path = '' as $$
  select public.app_profile_json(p)
  from public.profiles p
  where p.id = p_target
    and (p_target = p_viewer or exists (
      select 1 from public.friendships f where f.user_id = p_viewer and f.friend_id = p_target))
$$;

create function public.app_viewable(p_viewer uuid, p_targets uuid[])
returns uuid[] language sql stable set search_path = '' as $$
  select coalesce(array_agg(distinct t), '{}')
  from unnest(p_targets) as t
  where t = p_viewer or exists (
    select 1 from public.friendships f where f.user_id = p_viewer and f.friend_id = t)
$$;

create function public.app_invite_preview(p_code text)
returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object('name', p.display_name, 'avatar', p.avatar_url)
  from public.profiles p
  where p.invite_code = p_code
$$;

create function public.app_accept_invite(p_user uuid, p_code text)
returns jsonb language plpgsql set search_path = '' as $$
declare
  v_friend public.profiles;
begin
  select * into v_friend from public.profiles where invite_code = p_code;
  if not found then
    return jsonb_build_object('error', 'invalid_invite');
  end if;
  if v_friend.id = p_user then
    return jsonb_build_object('error', 'own_invite');
  end if;
  insert into public.friendships (user_id, friend_id)
  values (p_user, v_friend.id), (v_friend.id, p_user)
  on conflict do nothing;
  return jsonb_build_object('friend', public.app_profile_json(v_friend));
end;
$$;

create function public.app_remove_friend(p_user uuid, p_friend uuid)
returns void language sql set search_path = '' as $$
  delete from public.friendships
  where (user_id = p_user and friend_id = p_friend)
     or (user_id = p_friend and friend_id = p_user);
$$;

create function public.app_delete_account(p_user uuid)
returns void language sql set search_path = '' as $$
  delete from public.profiles where id = p_user;
$$;

create function public.app_token_get(p_user uuid)
returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'refresh_token', refresh_token,
    'access_token', access_token,
    'expires_at', expires_at,
    'revoked', revoked_at is not null)
  from public.spotify_tokens
  where user_id = p_user
$$;

create function public.app_token_save(p_user uuid, p_access text, p_expires timestamptz, p_refresh text)
returns void language sql set search_path = '' as $$
  update public.spotify_tokens
  set access_token = p_access,
      expires_at = p_expires,
      refresh_token = coalesce(p_refresh, refresh_token),
      revoked_at = null,
      updated_at = now()
  where user_id = p_user;
$$;

create function public.app_token_revoke(p_user uuid)
returns void language sql set search_path = '' as $$
  update public.spotify_tokens
  set revoked_at = now(), access_token = null, updated_at = now()
  where user_id = p_user;
$$;

create function public.app_cache_get(p_users uuid[], p_kind text, p_max_age_s integer)
returns jsonb language sql stable set search_path = '' as $$
  select coalesce(jsonb_object_agg(user_id::text, jsonb_build_object('data', data, 'fetched_at', fetched_at)), '{}'::jsonb)
  from public.stats_cache
  where user_id = any (p_users)
    and kind = p_kind
    and fetched_at > now() - make_interval(secs => p_max_age_s)
$$;

create function public.app_cache_put(p_user uuid, p_kind text, p_data jsonb)
returns timestamptz language sql set search_path = '' as $$
  insert into public.stats_cache (user_id, kind, data, fetched_at)
  values (p_user, p_kind, p_data, now())
  on conflict (user_id, kind) do update
    set data = excluded.data, fetched_at = excluded.fetched_at
  returning fetched_at;
$$;

create function public.app_get_settings()
returns jsonb language sql stable set search_path = '' as $$
  select coalesce(jsonb_object_agg(key, value), '{}'::jsonb) from public.app_settings
$$;

-- ---------- Logging in ----------
-- Spotify redirects to the backend, which hands the browser a one-time ticket. The ticket
-- only works together with the random nonce the browser kept when it started the login.

create function public.app_upsert_user(
  p_spotify_id text, p_name text, p_avatar text, p_url text,
  p_refresh text, p_access text, p_expires timestamptz, p_scope text
) returns uuid language plpgsql set search_path = '' as $$
declare
  v_id uuid;
begin
  insert into public.profiles (spotify_id, display_name, avatar_url, spotify_url)
  values (p_spotify_id, p_name, p_avatar, p_url)
  on conflict (spotify_id) do update
    set display_name = excluded.display_name,
        avatar_url = excluded.avatar_url,
        spotify_url = excluded.spotify_url,
        updated_at = now()
  returning id into v_id;

  insert into public.spotify_tokens (user_id, refresh_token, access_token, expires_at, scope)
  values (v_id, p_refresh, p_access, p_expires, p_scope)
  on conflict (user_id) do update
    set refresh_token = excluded.refresh_token,
        access_token = excluded.access_token,
        expires_at = excluded.expires_at,
        scope = excluded.scope,
        revoked_at = null,
        updated_at = now();

  return v_id;
end;
$$;

create function public.app_auth_start(p_state text, p_verifier text, p_return_to text, p_nonce_hash text)
returns void language plpgsql set search_path = '' as $$
begin
  delete from public.auth_requests where created_at < now() - interval '15 minutes';
  insert into public.auth_requests (state, verifier, return_to, nonce_hash)
  values (p_state, p_verifier, p_return_to, p_nonce_hash);
end;
$$;

create function public.app_auth_take(p_state text)
returns jsonb language plpgsql set search_path = '' as $$
declare
  v_row public.auth_requests;
begin
  delete from public.auth_requests
  where state = p_state and created_at > now() - interval '15 minutes'
  returning * into v_row;
  if v_row.state is null then
    return null;
  end if;
  return jsonb_build_object('verifier', v_row.verifier, 'return_to', v_row.return_to, 'nonce_hash', v_row.nonce_hash);
end;
$$;

create function public.app_ticket_create(p_ticket_hash text, p_user uuid, p_nonce_hash text)
returns void language plpgsql set search_path = '' as $$
begin
  delete from public.login_tickets where created_at < now() - interval '10 minutes';
  insert into public.login_tickets (ticket_hash, user_id, nonce_hash)
  values (p_ticket_hash, p_user, p_nonce_hash);
end;
$$;

create function public.app_ticket_redeem(p_ticket_hash text, p_nonce_hash text, p_session_hash text)
returns jsonb language plpgsql set search_path = '' as $$
declare
  v_user uuid;
begin
  delete from public.login_tickets
  where ticket_hash = p_ticket_hash
    and nonce_hash = p_nonce_hash
    and created_at > now() - interval '3 minutes'
  returning user_id into v_user;
  if v_user is null then
    return null;
  end if;
  insert into public.sessions (token_hash, user_id) values (p_session_hash, v_user);
  return public.app_me(v_user);
end;
$$;

-- ---------- Listening time ----------
-- Every play Rotation sees is stored, so listening time, play counts and streaks build up
-- over time. Spotify itself only shares the last 50 plays.

-- p_items: [{ "at": "<played_at>", "track": <slimmed track> }, ...]
create function public.app_store_plays(p_user uuid, p_items jsonb)
returns integer language plpgsql set search_path = '' as $$
declare
  v_count integer;
begin
  insert into public.tracks (id, data, updated_at)
  select distinct on (i->'track'->>'id') i->'track'->>'id', i->'track', now()
  from jsonb_array_elements(p_items) i
  where coalesce(i->'track'->>'id', '') <> ''
  on conflict (id) do update set data = excluded.data, updated_at = now();

  insert into public.plays (user_id, played_at, track_id, duration_ms)
  select p_user, (i->>'at')::timestamptz, i->'track'->>'id', coalesce((i->'track'->>'ms')::integer, 0)
  from jsonb_array_elements(p_items) i
  where coalesce(i->'track'->>'id', '') <> '' and i->>'at' is not null
  on conflict do nothing;

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

create function public.app_collect_targets()
returns uuid[] language sql stable set search_path = '' as $$
  select coalesce(array_agg(user_id), '{}') from public.spotify_tokens where revoked_at is null
$$;

-- Estimated listening time per play. Spotify timestamps a play when it ends, so a play
-- lasted at most the time since the previous play ended, and at most the song's length.
create function public.app_plays_est(p_users uuid[], p_from timestamptz)
returns table (user_id uuid, played_at timestamptz, track_id text, ms bigint)
language sql stable set search_path = '' as $$
  select x.user_id, x.played_at, x.track_id, x.ms
  from (
    select pl.user_id, pl.played_at, pl.track_id,
      least(
        pl.duration_ms::bigint,
        coalesce((extract(epoch from pl.played_at - lag(pl.played_at) over w) * 1000)::bigint, pl.duration_ms::bigint)
      ) as ms
    from public.plays pl
    where pl.user_id = any (p_users)
      and pl.played_at >= p_from - interval '1 day'
    window w as (partition by pl.user_id order by pl.played_at)
  ) x
  where x.played_at >= p_from
$$;

create function public.app_history(p_user uuid, p_tz text)
returns jsonb language plpgsql stable set search_path = '' as $$
declare
  v_tz text := coalesce((select name from pg_catalog.pg_timezone_names where name = p_tz limit 1), 'UTC');
  v_today date := (now() at time zone v_tz)::date;
  v_week timestamptz := ((v_today - 6)::timestamp) at time zone v_tz;
  v_prev timestamptz := ((v_today - 13)::timestamp) at time zone v_tz;
  v_month timestamptz := ((v_today - 27)::timestamp) at time zone v_tz;
  v_out jsonb;
begin
  with e as (
    select x.played_at, x.track_id, x.ms,
           (x.played_at at time zone v_tz)::date as d,
           extract(hour from x.played_at at time zone v_tz)::int as h
    from public.app_plays_est(array[p_user], '-infinity'::timestamptz) x
  ),
  days as (
    select g.d, coalesce(sum(e.ms), 0)::bigint as ms
    from (select (v_today - i) as d from generate_series(0, 13) i) g
    left join e on e.d = g.d
    group by g.d
  ),
  islands as (
    select max(t.d) as last_d, count(*) as len
    from (
      select s.d, s.d - (row_number() over (order by s.d))::int as grp
      from (select distinct e.d from e) s
    ) t
    group by t.grp
  ),
  hours as (
    select hh, count(e.h) as n
    from generate_series(0, 23) hh
    left join e on e.h = hh and e.played_at >= v_month
    group by hh
  ),
  tt as (
    select e.track_id, count(*) as plays, sum(e.ms)::bigint as ms
    from e
    where e.played_at >= v_week
    group by e.track_id
    order by count(*) desc, sum(e.ms) desc
    limit 20
  ),
  ta as (
    select a->>'id' as id, a->>'name' as name, count(*) as plays, sum(e.ms)::bigint as ms
    from e
    join public.tracks t on t.id = e.track_id
    cross join lateral jsonb_array_elements(t.data->'artists') a
    where e.played_at >= v_week
    group by 1, 2
    order by sum(e.ms) desc, count(*) desc
    limit 20
  )
  select jsonb_build_object(
    'tz', v_tz,
    'since', (select min(e.played_at) from e),
    'total_plays', (select count(*) from e),
    'total_ms', (select coalesce(sum(e.ms), 0) from e),
    'today_ms', (select coalesce(sum(e.ms), 0) from e where e.d = v_today),
    'week_ms', (select coalesce(sum(e.ms), 0) from e where e.played_at >= v_week),
    'week_plays', (select count(*) from e where e.played_at >= v_week),
    'prev_week_ms', (select coalesce(sum(e.ms), 0) from e where e.played_at >= v_prev and e.played_at < v_week),
    'streak', coalesce((select i.len from islands i where i.last_d >= v_today - 1 order by i.last_d desc limit 1), 0),
    'days', (select jsonb_agg(jsonb_build_object('d', days.d, 'ms', days.ms) order by days.d) from days),
    'hours', (select jsonb_agg(hours.n order by hours.hh) from hours),
    'hours_plays', (select count(*) from e where e.played_at >= v_month),
    'top_tracks', coalesce((
      select jsonb_agg(jsonb_build_object('track', t.data, 'plays', tt.plays, 'ms', tt.ms) order by tt.plays desc, tt.ms desc)
      from tt join public.tracks t on t.id = tt.track_id
    ), '[]'::jsonb),
    'top_artists', coalesce((
      select jsonb_agg(jsonb_build_object('id', ta.id, 'name', ta.name, 'plays', ta.plays, 'ms', ta.ms) order by ta.ms desc, ta.plays desc)
      from ta
    ), '[]'::jsonb)
  ) into v_out;
  return v_out;
end;
$$;

-- Listening time over the last 7 days for you and your friends.
create function public.app_leaderboard(p_viewer uuid, p_tz text)
returns jsonb language plpgsql stable set search_path = '' as $$
declare
  v_tz text := coalesce((select name from pg_catalog.pg_timezone_names where name = p_tz limit 1), 'UTC');
  v_week timestamptz := ((((now() at time zone v_tz)::date) - 6)::timestamp) at time zone v_tz;
  v_people uuid[];
begin
  select array_agg(s.id) into v_people
  from (
    select p_viewer as id
    union
    select f.friend_id from public.friendships f where f.user_id = p_viewer
  ) s;
  return coalesce((
    select jsonb_agg(jsonb_build_object('id', p.id, 'ms', coalesce(x.ms, 0), 'plays', coalesce(x.plays, 0))
                     order by coalesce(x.ms, 0) desc, p.id)
    from unnest(v_people) as p(id)
    left join (
      select e.user_id, sum(e.ms)::bigint as ms, count(*) as plays
      from public.app_plays_est(v_people, v_week) e
      group by e.user_id
    ) x on x.user_id = p.id
  ), '[]'::jsonb);
end;
$$;

-- Listening time for every Monday-to-Sunday week since Rotation started logging someone's
-- plays, newest first, with each week's daily split and top songs and artists. Weeks with
-- no plays are included, so the line graph has no gaps.
create function public.app_weeks(p_user uuid, p_tz text)
returns jsonb language plpgsql stable set search_path = '' as $$
declare
  v_tz text := coalesce((select name from pg_catalog.pg_timezone_names where name = p_tz limit 1), 'UTC');
  v_today date := (now() at time zone v_tz)::date;
  v_this date := v_today - (extract(isodow from v_today)::int - 1);
  v_since timestamptz;
  v_first_day date;
  v_first date;
  v_out jsonb;
begin
  select min(pl.played_at) into v_since from public.plays pl where pl.user_id = p_user;
  if v_since is null then
    return jsonb_build_object('tz', v_tz, 'today', v_today, 'since', null, 'first_day', null,
                              'weeks', '[]'::jsonb, 'tracks', '{}'::jsonb);
  end if;
  v_first_day := (v_since at time zone v_tz)::date;
  -- Monday of the first week, keeping at most 156 weeks (3 years).
  v_first := greatest(v_first_day - (extract(isodow from v_first_day)::int - 1), v_this - 7 * 155);

  with e as (
    select x.track_id, x.ms, (x.played_at at time zone v_tz)::date as d
    from public.app_plays_est(array[p_user], (v_first::timestamp at time zone v_tz)) x
  ),
  ew as (
    select e.track_id, e.ms, e.d, e.d - (extract(isodow from e.d)::int - 1) as w
    from e
  ),
  wk as (
    select v_first + 7 * i as w from generate_series(0, (v_this - v_first) / 7) i
  ),
  tot as (
    select ew.w, sum(ew.ms)::bigint as ms, count(*)::int as plays, count(distinct ew.d)::int as active
    from ew
    group by ew.w
  ),
  dd as (
    select ew.w, ew.d - ew.w as i, sum(ew.ms)::bigint as ms
    from ew
    group by ew.w, ew.d
  ),
  tt as (
    select s.w, s.track_id, s.plays, s.ms
    from (
      select ew.w, ew.track_id, count(*)::int as plays, sum(ew.ms)::bigint as ms,
             row_number() over (partition by ew.w order by count(*) desc, sum(ew.ms) desc, ew.track_id) as rn
      from ew
      group by ew.w, ew.track_id
    ) s
    where s.rn <= 5
  ),
  ta as (
    select s.w, s.id, s.name, s.plays, s.ms
    from (
      select ew.w, a->>'id' as id, max(a->>'name') as name, count(*)::int as plays, sum(ew.ms)::bigint as ms,
             row_number() over (partition by ew.w order by sum(ew.ms) desc, count(*) desc, a->>'id') as rn
      from ew
      join public.tracks t on t.id = ew.track_id
      cross join lateral jsonb_array_elements(t.data->'artists') a
      where coalesce(a->>'id', '') <> ''
      group by ew.w, a->>'id'
    ) s
    where s.rn <= 5
  )
  select jsonb_build_object(
    'tz', v_tz,
    'today', v_today,
    'since', v_since,
    'first_day', v_first_day,
    'weeks', (
      select jsonb_agg(jsonb_build_object(
        'w', wk.w,
        'ms', coalesce(tot.ms, 0),
        'plays', coalesce(tot.plays, 0),
        'active', coalesce(tot.active, 0),
        'days', (
          select jsonb_agg(coalesce(dd.ms, 0) order by g.i)
          from generate_series(0, 6) g(i)
          left join dd on dd.w = wk.w and dd.i = g.i
        ),
        'tracks', coalesce((
          select jsonb_agg(jsonb_build_object('id', tt.track_id, 'plays', tt.plays, 'ms', tt.ms)
                           order by tt.plays desc, tt.ms desc, tt.track_id)
          from tt where tt.w = wk.w
        ), '[]'::jsonb),
        'artists', coalesce((
          select jsonb_agg(jsonb_build_object('id', ta.id, 'name', ta.name, 'plays', ta.plays, 'ms', ta.ms)
                           order by ta.ms desc, ta.plays desc, ta.id)
          from ta where ta.w = wk.w
        ), '[]'::jsonb)
      ) order by wk.w desc)
      from wk
      left join tot on tot.w = wk.w
    ),
    -- Song details once each, shared by every week that lists them.
    'tracks', coalesce((
      select jsonb_object_agg(t.id, t.data)
      from public.tracks t
      where t.id in (select tt.track_id from tt)
    ), '{}'::jsonb)
  ) into v_out;
  return v_out;
end;
$$;

-- ---------- Access ----------
-- Nobody but the backend (service role) may call these.

do $$
declare
  f regprocedure;
begin
  for f in
    select p.oid::regprocedure
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname like 'app\_%'
  loop
    execute format('revoke all on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
end;
$$;

-- ---------- The timer ----------
-- Every 20 minutes, ask the backend to save everyone's recent plays. The backend's address
-- comes from the api_url setting (see supabase/setup.sql), so this waits until it's there.

insert into public.app_settings (key, value)
values ('cron_secret', replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', ''));

select cron.schedule(
  'rotation-collect-plays',
  '*/20 * * * *',
  $cron$
  select net.http_post(
    url := rtrim(s.value, '/') || '/cron/collect',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-cron-secret', (select value from public.app_settings where key = 'cron_secret')
    ),
    body := '{}'::jsonb,
    timeout_milliseconds := 60000
  )
  from public.app_settings s
  where s.key = 'api_url';
  $cron$
);

notify pgrst, 'reload schema';
