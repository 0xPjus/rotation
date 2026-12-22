<p align="center">
<img src="docs/hero.webp" width="100%" alt="What's on rotation? A phone shows June's page in Rotation, with June's top artist in big letters. Every few seconds the picture changes to another person's page and another colour, like a new record.">
</p>

<p align="center">
<a href="https://0xpjus.github.io/rotation/"><img src="docs/demo.webp" width="300" alt="Try the live demo"></a>&nbsp;
<a href="#host-your-own"><img src="docs/host.webp" width="230" alt="Host your own"></a>
</p>

<h3 align="center">100% vibecoded with Claude</h3>

<p align="center">Free and open source, for phones and computers.</p>

**Rotation is your Spotify stats, and your friends' too:** what you play most, how long you listen, and how well your taste matches.

I come up with the ideas, try things out and say what should change. Claude, Anthropic's AI, writes all of the code. I'm telling you up front so you know what you're running, and all of the code is here if you want to look.

<p align="center">
<img src="docs/again.webp" width="49%" alt="Low Tide. Again. The list of past weeks on a phone, where the most played song is Low Tide almost every time.">
<img src="docs/time.webp" width="49%" alt="6h 42m in 7 days. The listening time on a phone, with today, the streak, the number of plays and a bar for each day.">
</p>

You get your top artists, tracks, albums and genres over 4 weeks, 6 months and 12 months, and what you played last. You also get your listening time today and in the last 7 days, and your streak.

<p align="center">
<img src="docs/match.webp" width="49%" alt="You're 76% Noa. The taste match with a friend on a phone, with the artists that you both listen to.">
<img src="docs/rank.webp" width="49%" alt="Mika's winning. The ranking of friends by listening time on a phone: Mika is first and you are second.">
</p>

Your friends are in it too. There's a ranking, a taste match with the artists, tracks and genres you share, and you can see what they're playing right now.

<p align="center">
<img src="docs/desktop.webp" width="100%" alt="Extended version. Rotation in a computer's browser, with the covers of the top tracks in rows of five.">
</p>

It's a website, so it works on your computer. Add it to your phone's home screen and it opens like an app.

<p align="center">
<img src="docs/october.webp" width="49%" alt="October was loud. The graph of listening time week by week on a phone, with the best week in October.">
<img src="docs/clock.webp" width="49%" alt="You peak at 6 PM. The listening clock, drawn like a record, with the longest bar at 6 PM.">
</p>

Every week since you joined is in a graph you can tap, and the clock shows the hours you listen the most.

**[Try the live demo](https://0xpjus.github.io/rotation/)** without logging in. The music and the people in it, and in these pictures, are made up.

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

## Privacy

Everything is saved in your own Supabase project. There's no tracking, and I can't see anything from your copy.

<details>
<summary><b>What it saves and what it asks Spotify for</b></summary>
<br>

Your Supabase project keeps names, pictures, the access to each Spotify account, stats and plays. People see their own stats and the ones of their friends. Deleting an account in Rotation deletes everything about that person.

Rotation asks Spotify only to read top items, recent plays and what's playing. It can't play music or change a library.

</details>

<details>
<summary><b>How it works</b></summary>
<br>

- `index.html` is the whole website. `build.mjs` puts your Supabase address in it.
- `supabase/functions/api` is the backend. It logs people in with Spotify, asks Spotify for their stats and keeps a copy for a while.
- `supabase/migrations` is the database. Only the backend can read or change it.
- Spotify doesn't say how long you listen, so Rotation counts it: every 20 minutes it saves the last songs everyone played. That's why listening time starts the day you join, and why it's an estimate.
- `demo/` has the made-up music of the live demo. See it on your computer with `node build.mjs --demo`.

</details>

<br>

<p align="center">
<img src="docs/icon.webp" width="72" alt="Rotation's icon, an open white ring with a green dot in the middle">
</p>

<p align="center">
Found a bug or have an idea? <a href="https://github.com/0xPjus/rotation/issues">Open an issue</a>.<br>
More apps like this: <a href="https://github.com/0xPjus/isla">Isla</a>, <a href="https://github.com/0xPjus/volt">Volt</a> and <a href="https://github.com/0xPjus/refill">Refill</a>.
</p>

<p align="center">
<a href="LICENSE">MIT License</a>. Rotation uses Spotify's Web API, and isn't made by or affiliated with Spotify or Anthropic.
</p>
