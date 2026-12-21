<div align="center">

<img src="docs/icon.webp" width="112" alt="Rotation's icon">

<h1>Rotation</h1>

<p><b>Your Spotify stats, and your friends' too.</b><br>
What you play most, how long you listen, and how well your taste matches.</p>

<p>
<a href="https://0xpjus.github.io/rotation/"><img src="docs/demo.webp" width="273" alt="Try the live demo"></a>
<a href="#host-your-own"><img src="docs/host.webp" width="246" alt="Host your own"></a>
</p>

<p>
<img src="docs/vibecoded.webp" height="34" alt="Vibecoded with Claude">
<img src="docs/free.webp" height="34" alt="Free and open source">
<img src="docs/web.webp" height="34" alt="Works on phones and computers">
</p>

<img src="docs/hero.webp" width="100%" alt="Rotation on three phones: a friend's page with a taste match, listening time, and top tracks, artists and albums">

</div>

> [!NOTE]
> **Rotation is 100% vibecoded with Claude.** I come up with the ideas, try things out and say what should change. Claude, Anthropic's AI, writes all of the code. I'm telling you up front so you know what you're running, and all of the code is here if you want to look.

## What it shows

- Your top artists, tracks, albums and genres over 4 weeks, 6 months and 12 months
- Your listening time today and in the last 7 days, your streak, and the hours you listen the most
- Every week since you joined, in a graph you can tap
- What you played last, and what your friends are playing right now
- A ranking with your friends, and a taste match with the artists, tracks and genres you share

It's a website that you can add to your phone's home screen, and then it opens like an app.

<img src="docs/desktop.webp" width="100%" alt="Rotation in a computer's browser: a graph of listening time week by week">

**[Try the live demo](https://0xpjus.github.io/rotation/)** without logging in. The music and the people in it are made up.

## Host your own

Spotify only lets a small app like this one have [5 accounts](https://developer.spotify.com/documentation/web-api/concepts/quota-modes), so there's no big public Rotation. You make a copy for you and up to 4 friends. It fits in the free plans of Supabase and Vercel.

You need a Spotify account **with Premium** (Spotify asks for it from whoever makes the app), a [Supabase](https://supabase.com) account, a [Vercel](https://vercel.com) account and the [Supabase CLI](https://supabase.com/docs/guides/local-development/cli/getting-started). It takes a while the first time, and you'll use a terminal in step 4.

**1. Make a Supabase project.** Save the database password. Its address looks like `https://abcd1234.supabase.co`, and the `abcd1234` part is the project ref you'll use below.

**2. Make a Spotify app** in the [Spotify dashboard](https://developer.spotify.com/dashboard):

- Redirect URI: `https://YOUR_PROJECT_REF.supabase.co/functions/v1/api/callback`
- API: Web API
- Copy the Client ID. Rotation doesn't need the client secret.

**3. Put the site online.** This button makes your own copy of the code and asks for `SUPABASE_URL`, the address from step 1.

[![Deploy with Vercel](https://vercel.com/button)](https://vercel.com/new/clone?repository-url=https%3A%2F%2Fgithub.com%2F0xPjus%2Frotation&project-name=rotation&repository-name=rotation&env=SUPABASE_URL&envDescription=The%20address%20of%20your%20Supabase%20project%2C%20like%20https%3A%2F%2Fabcd1234.supabase.co&envLink=https%3A%2F%2Fgithub.com%2F0xPjus%2Frotation%23host-your-own)

**4. Set up the backend.** Download your copy of the code, open a terminal in its folder and run:

```sh
supabase login
supabase link --project-ref YOUR_PROJECT_REF
supabase db push
supabase functions deploy api
```

**5. Fill in your settings.** Open [`supabase/setup.sql`](supabase/setup.sql), change the three values (the Spotify Client ID, your site's address and your project ref), then run it in Supabase's SQL editor.

**6. Open your site** and press **Connect with Spotify**.

### Add a friend

1. In the Spotify dashboard, open your app, go to **User Management** and add their name and the email of their Spotify account.
2. In Rotation, open **Invite friends** and send them the link.
3. They connect their Spotify, and you're friends.

## How it works

- `index.html` is the whole website. `build.mjs` puts your Supabase address in it.
- `supabase/functions/api` is the backend. It logs people in with Spotify, asks Spotify for their stats and keeps a copy for a while.
- `supabase/migrations` is the database. Only the backend can read or change it.
- Spotify doesn't say how long you listen, so Rotation counts it: every 20 minutes it saves the last songs everyone played. That's why listening time starts the day you join, and why it's an estimate.
- `demo/` has the made-up music of the live demo. See it on your computer with `node build.mjs --demo`.

## Privacy

Everything is saved in your own Supabase project: names, pictures, the access to each Spotify account, stats and plays. People see their own stats and the ones of their friends. Deleting an account in Rotation deletes everything about that person. There's no tracking, and I can't see anything from your copy.

Rotation asks Spotify only to read top items, recent plays and what's playing. It can't play music or change a library.

Found a bug or have an idea? [Open an issue](https://github.com/0xPjus/rotation/issues).

[MIT License](LICENSE). Rotation uses Spotify's Web API, and isn't made by or affiliated with Spotify or Anthropic.

More apps like this: [Isla](https://github.com/0xPjus/isla), [Volt](https://github.com/0xPjus/volt) and [Refill](https://github.com/0xPjus/refill).
