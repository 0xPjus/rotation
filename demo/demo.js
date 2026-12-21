// The demo: made-up artists, songs and friends, so anyone can look around without an account.
// `node build.mjs --demo` puts this in front of the page's own script. It answers the page's
// requests itself, so nothing here talks to Spotify or to a backend.
(() => {
  'use strict';
  const DAY = 864e5;
  const API = '__API_BASE__';
  const art = name => `art/${name}.webp`;

  /* ---------- The catalog ---------- */
  // slug, artist, genres, album, release date, songs (name and length in seconds)
  const CATALOG = [
    ['casa-marea', 'Casa Marea', ['latin indie', 'dream pop'], 'Litoral', '2026-05-22', [['Low Tide', 214], ['Sal', 187], ['Faro', 231], ['Barcas', 203], ['Marejada', 248]]],
    ['velvet-static', 'Velvet Static', ['synthwave', 'electropop'], 'Night Fruit', '2026-09-11', [['Neon Orchard', 241], ['Pink Noise', 198], ['Glass Motel', 226], ['After the Arcade', 263]]],
    ['mono-lago', 'Mono Lago', ['lo-fi', 'chillhop'], 'Fourth Floor', '2025-11-07', [['Slow Elevator', 187], ['Hallway Light', 154], ['Rooftop Tea', 171], ['Spare Key', 162]]],
    ['marble-fox', 'Marble Fox', ['nu disco', 'house'], 'Mirror Room', '2026-02-13', [['Slow Disco Planet', 258], ['Red Stairs', 233], ['Mirror Room', 281]]],
    ['lupe-norte', 'Lupe Norte', ['latin pop', 'urbano'], 'Brújula', '2026-07-03', [['Dos Relojes', 192], ['Calle Once', 176], ['Imán', 201], ['Norte', 185]]],
    ['the-soft-hours', 'The Soft Hours', ['neo soul', 'r&b'], 'Velour', '2025-04-25', [['Sunday Shoes', 218], ['Honey Static', 207], ['Stay for Rain', 244]]],
    ['kilometro-9', 'Kilómetro 9', ['spanish indie', 'post-punk'], 'Gasolinera', '2021-06-11', [['Carretera Vieja', 195], ['Neón Roto', 183], ['Gasolinera', 229]]],
    ['paper-comets', 'Paper Comets', ['indie rock', 'power pop'], 'Origami Sky', '2024-03-15', [['Fold Twice', 199], ['Tail of Ice', 236], ['Small Engines', 212], ['Kite Weather', 188]]],
    ['hana-kolibri', 'Hana Kolibri', ['city pop', 'electropop'], 'Parasol Drive', '2024-06-21', [['Parasol Drive', 246], ['Taxi Moon', 221], ['Soda Clouds', 209]]],
    ['kid-semaforo', 'Kid Semáforo', ['latin hip hop', 'urbano'], 'Verde Ámbar Rojo', '2026-10-16', [['Verde', 168], ['Ámbar', 174], ['No Cruces', 159]]],
    ['odd-weather', 'Odd Weather', ['art pop', 'indie rock'], 'Partly', '2024-09-27', [['Umbrella Club', 205], ['Pressure Drop', 227], ['Cloud Tax', 193]]],
    ['night-ferry-radio', 'Night Ferry Radio', ['downtempo', 'trip hop'], 'Last Crossing', '2022-02-18', [['Deck Three', 274], ['Midnight Cargo', 291], ['Fog Horns', 252]]],
    ['club-ventana', 'Club Ventana', ['latin house', 'house'], 'Ventana', '2025-08-08', [['Persiana', 312], ['Patio', 287], ['Doble Vidrio', 301]]],
    ['low-season', 'Low Season', ['surf rock', 'indie rock'], 'Empty Pool', '2023-07-14', [['Empty Pool', 176], ['Lifeguard', 191], ['Vending Machine', 164]]],
    ['tusk-and-fern', 'Tusk & Fern', ['indie folk', 'folk'], 'Underbrush', '2023-10-06', [['Moss Telephone', 219], ['River Names', 247], ['Lantern Season', 202]]],
    ['sunday-signal', 'Sunday Signal', ['soul', 'funk'], 'Good Reception', '2022-05-20', [['Good Reception', 224], ['Antenna Love', 211]]],
    ['pixel-abuela', 'Pixel Abuela', ['chiptune', 'electronica'], 'Insert Coin', '2025-12-05', [['Insert Coin', 143], ['Bonus Stage', 158]]],
    ['static-gardeners', 'Static Gardeners', ['ambient', 'electronica'], 'Greenhouse', '2021-03-19', [['Seedling', 318], ['Glass Roof', 342]]],
    ['dust-atlas', 'Dust Atlas', ['desert rock', 'psych rock'], 'Cartographer', '2019-10-04', [['Cartographer', 356], ['Salt Map', 298]]],
    ['tramuntana-club', 'Tramuntana Club', ['indie folk', 'spanish indie'], 'Viento del Norte', '2020-11-20', [['Viento del Norte', 238], ['Tejados', 214]]],
    ['glass-elephants', 'Glass Elephants', ['shoegaze', 'dream pop'], 'Quiet Parade', '2018-09-14', [['Quiet Parade', 267], ['Porcelain March', 254]]],
    ['north-pier-trio', 'North Pier Trio', ['jazz', 'nu jazz'], 'Blue Kiosk', '2017-04-07', [['Blue Kiosk', 336], ['Four Umbrellas', 289]]],
  ];
  const artists = CATALOG.map(([slug, name, genres]) => {
    const url = art('artist-' + slug);
    return { id: slug, name, url: null, genres, sm: url, md: url, lg: url };
  });
  const tracks = CATALOG.flatMap(([slug, name, , album, date, songs]) => songs.map(([title, seconds], i) => {
    const url = art('album-' + slug);
    return {
      id: `${slug}-${i + 1}`, name: title, url: null, ms: seconds * 1000, explicit: false,
      artists: [{ id: slug, name }],
      album: { id: 'album-' + slug, name: album, url: null, type: 'album', date, artists: [name], sm: url, md: url, lg: url },
    };
  }));
  const trackById = new Map(tracks.map(t => [t.id, t]));

  /* ---------- People, with who they listen to most ---------- */
  const PEOPLE = {
    alex: { name: 'Alex', seed: 11, perDay: 23, night: 0.9, likes: ['casa-marea', 'velvet-static', 'mono-lago', 'marble-fox', 'lupe-norte', 'the-soft-hours', 'kilometro-9', 'paper-comets', 'hana-kolibri', 'kid-semaforo'] },
    noa: { name: 'Noa', seed: 23, perDay: 27, night: 1.3, likes: ['velvet-static', 'marble-fox', 'hana-kolibri', 'casa-marea', 'club-ventana', 'glass-elephants', 'pixel-abuela', 'the-soft-hours'] },
    mika: { name: 'Mika', seed: 37, perDay: 17, night: 0.7, likes: ['tusk-and-fern', 'casa-marea', 'mono-lago', 'tramuntana-club', 'paper-comets', 'static-gardeners', 'north-pier-trio'] },
    sam: { name: 'Sam', seed: 41, perDay: 13, night: 0.8, likes: ['paper-comets', 'low-season', 'odd-weather', 'dust-atlas', 'kilometro-9', 'velvet-static', 'sunday-signal'] },
    june: { name: 'June', seed: 59, perDay: 20, night: 1, likes: ['lupe-norte', 'kid-semaforo', 'the-soft-hours', 'casa-marea', 'sunday-signal', 'club-ventana', 'marble-fox'] },
  };
  const ME = 'alex';
  const FRIENDS = ['noa', 'mika', 'sam', 'june'];
  const profile = id => ({ id, name: PEOPLE[id].name, avatar: art('person-' + id), url: null });

  // The same "random" numbers for the same seed, so the demo looks alike on every visit.
  function random(seed) {
    let s = seed;
    return () => {
      s = (s + 0x6D2B79F5) | 0;
      let t = Math.imul(s ^ (s >>> 15), 1 | s);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  // How much someone likes each song. Favorites change a little from period to period.
  function taste(person, shift) {
    const r = random(PEOPLE[person].seed * 97 + shift);
    const likes = PEOPLE[person].likes;
    const weights = new Map();
    artists.forEach(a => {
      const rank = likes.indexOf(a.id);
      const base = rank >= 0 ? 30 / (rank + 1.6) + 2.5 : 0.7 + r() * 1.2;
      const drift = rank === 0 && shift === 0 ? 1.15 : 0.72 + r() * 0.62;
      weights.set(a.id, base * drift);
    });
    return tracks.map((t, i) => {
      const first = tracks.findIndex(x => x.artists[0].id === t.artists[0].id);
      return { track: t, w: weights.get(t.artists[0].id) * (1.35 / (1 + (i - first) * 0.95)) * (0.8 + r() * 0.45) };
    });
  }
  function topLists(person, shift) {
    const list = taste(person, shift);
    const byArtist = new Map();
    list.forEach(({ track, w }) => byArtist.set(track.artists[0].id, (byArtist.get(track.artists[0].id) || 0) + w));
    return {
      artists: [...artists].sort((a, b) => byArtist.get(b.id) - byArtist.get(a.id)).slice(0, 15),
      tracks: [...list].sort((a, b) => b.w - a.w).slice(0, 40).map(x => x.track),
    };
  }

  /* ---------- Plays for the last 14 weeks ---------- */
  // How likely a play is at each hour of the day.
  const HOURS = [2.2, 1, 0.5, 0.2, 0.1, 0.2, 0.7, 2.4, 3.6, 3, 2.4, 2.3, 2.8, 2.6, 2.3, 2.5, 3.4, 4.6, 5, 4.7, 4.9, 5.4, 5, 3.7];
  const localDay = ms => { const d = new Date(ms); return Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()); };
  const dayString = utc => new Date(utc).toISOString().slice(0, 10);
  const playsCache = new Map();
  function plays(person) {
    if (playsCache.has(person)) return playsCache.get(person);
    const { seed, perDay, night } = PEOPLE[person];
    const r = random(seed);
    const list = taste(person, 0);
    const total = list.reduce((s, x) => s + x.w, 0);
    const pick = () => { let n = r() * total; for (const x of list) { n -= x.w; if (n <= 0) return x.track; } return list[0].track; };
    const now = Date.now();
    const start = new Date(); start.setHours(0, 0, 0, 0);
    const hours = HOURS.map((v, h) => (h >= 20 || h < 2 ? v * night : v));
    const hoursTotal = hours.reduce((a, b) => a + b, 0);
    const out = [];
    for (let back = 97; back >= 0; back--) {
      const day = new Date(start); day.setDate(day.getDate() - back);
      const weekend = [0, 6].includes(day.getDay()) ? 1.3 : 1;
      const season = 0.82 + 0.3 * Math.sin((97 - back) / 13 + seed) + (97 - back) / 420;
      let left = Math.round(perDay * weekend * season * (0.6 + r() * 0.8));
      if (r() < 0.06) left = 0; // a day off
      while (left > 0) {
        // A sitting: a few songs in a row, starting at a likely hour.
        let n = r() * hoursTotal, h = 0;
        while (h < 23 && (n -= hours[h]) > 0) h++;
        let at = day.getTime() + h * 36e5 + r() * 36e5;
        for (let k = Math.min(left, 2 + Math.floor(r() * 7)); k > 0; k--) {
          const track = pick();
          const ms = r() < 0.12 ? track.ms * (0.2 + r() * 0.5) : track.ms;
          at += ms;
          if (at < now - 3e5) out.push({ at, ms, track });
          left--;
        }
      }
    }
    out.sort((a, b) => a.at - b.at);
    playsCache.set(person, out);
    return out;
  }
  const sum = list => Math.round(list.reduce((s, p) => s + p.ms, 0));
  function ranked(list, keyOf, make, byPlays) {
    const m = new Map();
    list.forEach(p => { const k = keyOf(p); const e = m.get(k) || { plays: 0, ms: 0 }; e.plays++; e.ms += Math.round(p.ms); m.set(k, e); });
    return [...m.entries()].sort((a, b) => (byPlays ? b[1].plays - a[1].plays || b[1].ms - a[1].ms : b[1].ms - a[1].ms))
      .map(([k, e]) => ({ ...make(k), ...e }));
  }
  const nameOf = id => artists.find(a => a.id === id).name;

  function history(person) {
    const all = plays(person);
    const today = localDay(Date.now());
    const within = days => all.filter(p => localDay(p.at) > today - days * DAY);
    const week = within(7);
    const days = Array.from({ length: 14 }, (_, i) => { const d = today - (13 - i) * DAY; return { d: dayString(d), ms: sum(all.filter(p => localDay(p.at) === d)) }; });
    const month = within(28);
    const hours = Array(24).fill(0);
    month.forEach(p => { hours[new Date(p.at).getHours()]++; });
    const active = new Set(all.map(p => localDay(p.at)));
    let streak = 0;
    for (let d = active.has(today) ? today : today - DAY; active.has(d); d -= DAY) streak++;
    return {
      tz: 'demo', since: new Date(all[0].at).toISOString(), total_plays: all.length, total_ms: sum(all),
      today_ms: days[13].ms, week_ms: sum(week), week_plays: week.length,
      prev_week_ms: sum(within(14)) - sum(week), streak, days, hours, hours_plays: month.length,
      top_tracks: ranked(week, p => p.track.id, id => ({ track: trackById.get(id) }), true).slice(0, 20),
      top_artists: ranked(week, p => p.track.artists[0].id, id => ({ id, name: nameOf(id) })).slice(0, 20),
    };
  }
  function weeks(person) {
    const all = plays(person);
    const today = localDay(Date.now());
    const mondayOf = d => d - ((new Date(d).getUTCDay() + 6) % 7) * DAY;
    const first = localDay(all[0].at);
    const used = {};
    const list = [];
    for (let w = mondayOf(today); w >= mondayOf(first); w -= 7 * DAY) {
      const mine = all.filter(p => localDay(p.at) >= w && localDay(p.at) < w + 7 * DAY);
      const top = ranked(mine, p => p.track.id, id => ({ id }), true).slice(0, 5);
      top.forEach(t => { used[t.id] = trackById.get(t.id); });
      list.push({
        w: dayString(w), ms: sum(mine), plays: mine.length, active: new Set(mine.map(p => localDay(p.at))).size,
        days: Array.from({ length: 7 }, (_, i) => sum(mine.filter(p => localDay(p.at) === w + i * DAY))),
        tracks: top, artists: ranked(mine, p => p.track.artists[0].id, id => ({ id, name: nameOf(id) })).slice(0, 5),
      });
    }
    return { tz: 'demo', today: dayString(today), since: new Date(all[0].at).toISOString(), first_day: dayString(first), weeks: list, tracks: used };
  }

  /* ---------- Answers to the page's requests ---------- */
  const now = { alex: 'casa-marea-1', noa: 'velvet-static-1', june: 'kid-semaforo-1' };
  const friendsNow = new Set(FRIENDS);
  function answer(method, path, query) {
    if (path === '/config') return { ready: true, origin_ok: true };
    if (path === '/auth/start') return { url: location.pathname };
    if (path === '/me') return { ...profile(ME), invite_code: 'demo', friends: FRIENDS.filter(f => friendsNow.has(f)).map(f => ({ ...profile(f), since: '2026-09-14T12:00:00Z' })) };
    if (path === '/leaderboard') {
      return [ME, ...FRIENDS.filter(f => friendsNow.has(f))].map(id => { const h = history(id); return { id, ms: h.week_ms, plays: h.week_plays }; }).sort((a, b) => b.ms - a.ms);
    }
    if (path === '/now') {
      return Object.fromEntries((query.get('users') || 'me').split(',').map(id => (id === 'me' ? ME : id))
        .map(id => [id, now[id] ? { playing: true, ...trackById.get(now[id]) } : null]));
    }
    if (path === '/friends' && method === 'DELETE') { friendsNow.delete(query.get('id')); return { ok: true }; }
    if (path === '/stats') {
      const id = !query.get('user') || query.get('user') === 'me' ? ME : query.get('user');
      return {
        user: profile(id),
        top: { short_term: topLists(id, 0), medium_term: topLists(id, 1), long_term: topLists(id, 2) },
        recent: plays(id).slice(-50).reverse().map(p => ({ at: new Date(p.at).toISOString(), ...p.track })),
        history: history(id), weeks: weeks(id), fetched_at: new Date().toISOString(), stale: false, error: null,
      };
    }
    return { ok: true };
  }
  const realFetch = window.fetch.bind(window);
  window.fetch = async (input, options = {}) => {
    const url = String(input && input.url ? input.url : input);
    if (!url.startsWith(API)) return realFetch(input, options);
    const u = new URL(url);
    const data = answer(options.method || 'GET', u.pathname.replace(/^\/api/, ''), u.searchParams);
    return new Response(JSON.stringify(data), { status: 200, headers: { 'Content-Type': 'application/json' } });
  };
  try { localStorage.setItem('rotation.session', JSON.stringify('demo')); } catch {}

  /* ---------- A small label, so nobody takes this for real data ---------- */
  document.addEventListener('DOMContentLoaded', () => {
    const note = document.createElement('div');
    note.id = 'demo-note';
    note.innerHTML = '<style>#demo-note{position:fixed;z-index:5;left:50%;bottom:calc(14px + env(safe-area-inset-bottom));transform:translateX(-50%);display:flex;gap:10px;align-items:center;white-space:nowrap;padding:9px 16px;border-radius:99px;background:rgba(28,28,33,.86);-webkit-backdrop-filter:blur(14px);backdrop-filter:blur(14px);border:1px solid rgba(255,255,255,.12);font-size:13px;color:#cfcfd6;box-shadow:0 8px 30px rgba(0,0,0,.35)}#demo-note a{color:#22dd6a;font-weight:600;text-decoration:none}body.locked #demo-note{display:none}</style><span>Demo with made-up music</span><a href="https://github.com/0xPjus/rotation">Get Rotation</a>';
    document.body.appendChild(note);
  });
})();
