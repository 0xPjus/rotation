// Puts the page together in ./dist.
//
//   SUPABASE_URL=https://abcd1234.supabase.co node build.mjs   your own copy
//   node build.mjs --demo                                      the demo, with made-up music
//
// On Vercel, vercel.json runs this for you. There's nothing to install.
import { cpSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';

const demo = process.argv.includes('--demo');
const out = new URL('./dist/', import.meta.url);
const read = path => readFileSync(new URL(path, import.meta.url), 'utf8');

function stop(message) {
  console.error(`\nRotation wasn't built: ${message}\n`);
  process.exit(1);
}

// Your Supabase project, for example https://abcd1234.supabase.co
let backend = 'https://demo.invalid';
if (!demo) {
  backend = (process.env.SUPABASE_URL ?? '').trim().replace(/\/+$/, '');
  if (!backend) stop('set the SUPABASE_URL environment variable to your Supabase project, for example https://abcd1234.supabase.co');
  if (!/^https:\/\/[a-z0-9.-]+$/i.test(backend)) stop(`SUPABASE_URL should look like https://abcd1234.supabase.co, not "${backend}"`);
}
const api = demo ? `${backend}/api` : `${backend}/functions/v1/api`;

// Where the site lives, for the picture shown when someone shares its link. Vercel fills this in.
const host = process.env.SITE_URL || process.env.VERCEL_PROJECT_PRODUCTION_URL || '';
const site = host ? `https://${host.replace(/^https?:\/\//, '').replace(/\/+$/, '')}` : '';

let page = read('index.html');
if (site) page = page.replaceAll('__SITE_URL__', site);
else page = page.replace(/^<meta property="og:(url|image|image:width|image:height)".*\n/gm, '');
page = page.replaceAll('__API_BASE__', api).replaceAll('__API_ORIGIN__', new URL(api).origin);

if (demo) {
  // The demo can live in a subfolder, so its links are relative.
  page = page.replace(/(href|src)="\//g, '$1="./');
  const script = read('demo/demo.js').replaceAll('__API_BASE__', api);
  const marker = '<div id="splash"';
  if (!page.includes(marker)) stop('the demo marker is missing from index.html');
  page = page.replace(marker, () => `<script>\n${script}</script>\n${marker}`);
}
const left = page.match(/__[A-Z_]+__/);
if (left) stop(`${left[0]} is still in the page`);

rmSync(out, { recursive: true, force: true });
mkdirSync(out, { recursive: true });
writeFileSync(new URL('index.html', out), page);
for (const file of ['apple-touch-icon.png', 'icon-192.png', 'icon-512.png', 'icon-maskable-512.png', 'og.png']) {
  cpSync(new URL(`public/${file}`, import.meta.url), new URL(file, out));
}
let manifest = read('public/manifest.webmanifest');
if (demo) {
  manifest = manifest.replaceAll('"/', '"./');
  cpSync(new URL('demo/art', import.meta.url), new URL('art', out), { recursive: true });
}
writeFileSync(new URL('manifest.webmanifest', out), manifest);
console.log(`Built ${demo ? 'the demo' : `Rotation for ${backend}`} in dist/`);
