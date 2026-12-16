// PT15-16: makes the end sequence's jingles and the front page's sound with
// godot/tools/make_jingles.gd, encodes them with encode_ogg.mjs and writes them into
// godot/art/audio/music/ (shipped) and godot/art/audio/music/candidates/ (alternates,
// not shipped). Then measure them with jingle_features.mjs.
//   node autobuild/make_jingles.mjs [--only=jingle_lose,front_page_b]
// PT17-4: --only=jingle_winners,jingle_winners_gfunk_a,jingle_winners_gfunk_b,jingle_winners_gfunk_c
// remakes only the winners' stinger and its candidates (the rest stay byte-identical).
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

// The menu track's loud-part RMS (jingle_features.mjs, 2026-12-15): the jingles match it.
const MUSIC_RMS_DB = -26.3;
// The front page's effect peaks here (a little under -3 dBFS: Vorbis adds ~0.1 dB).
const EFFECT_PEAK_DB = -3.2;
const MUSIC = 'godot/art/audio/music';
const JOBS = [
  ['jingle_lose', 'lose', '', MUSIC_RMS_DB],
  // PT17-4: the winners' jingle is the G-funk stinger (a); the PT15-16 kazoo is a candidate.
  ['jingle_winners', 'gfunk', 'a', MUSIC_RMS_DB],
  ['front_page', 'page', '', EFFECT_PEAK_DB],
  // PT17-5: the family photo's shutter (the front page's two clicks and spring, no press).
  ['photo_shutter', 'page', 'shutter', EFFECT_PEAK_DB],
  // PT17-6: the newspaper spinning in, and the "RICH!" rubber stamp landing on it.
  ['page_whoosh', 'page', 'whoosh', EFFECT_PEAK_DB],
  ['page_stamp', 'page', 'stamp', EFFECT_PEAK_DB],
  ['candidates/jingle_lose_b', 'lose', 'b', MUSIC_RMS_DB],
  ['candidates/jingle_lose_c', 'lose', 'c', MUSIC_RMS_DB],
  ['candidates/jingle_winners_b', 'win', 'b', MUSIC_RMS_DB],
  ['candidates/jingle_winners_c', 'win', 'c', MUSIC_RMS_DB],
  ['candidates/front_page_b', 'page', 'b', EFFECT_PEAK_DB],
  ['candidates/front_page_c', 'page', 'c', EFFECT_PEAK_DB],
  ['candidates/jingle_winners_kazoo', 'win', '', MUSIC_RMS_DB],
  ['candidates/jingle_winners_gfunk_a', 'gfunk', 'a', MUSIC_RMS_DB],
  ['candidates/jingle_winners_gfunk_b', 'gfunk', 'b', MUSIC_RMS_DB, 'piano'],
  ['candidates/jingle_winners_gfunk_c', 'gfunk', 'c', MUSIC_RMS_DB, 'lofi'],
];
// PT17-4: CC0 loops for gfunk b and c (OpenGameArt; credited in ASSETS.md), downloaded into the
// gitignored autobuild/Incoming/ when missing and decoded by tools/decode_audio.gd. `downbeat` is a
// bar line in the DECODED file's seconds (decode_audio trims the lead-in), found from the kick onsets.
const LOOPS = {
  piano: { url: 'https://opengameart.org/sites/default/files/piano1.ogg', downbeat: 48.127, bpm: 90.0, speed: 1.0 },
  lofi: { url: 'https://opengameart.org/sites/default/files/LofiLoop_2.ogg', downbeat: 9.57, bpm: 109.1, speed: 0.8409 },
};
const INCOMING = 'autobuild/Incoming/cc0_loops';
function loopArgs(key, tmp) {
  const loop = LOOPS[key];
  const ogg = path.join(INCOMING, path.basename(loop.url));
  if (!fs.existsSync(ogg)) {
    const got = spawnSync('node', ['autobuild/fetch_url.mjs', loop.url, ogg], { encoding: 'utf8' });
    console.log(got.stdout.trim());
    if (got.status !== 0) process.exit(1);
  }
  const raw = path.join(tmp, `${key}_loop.f32`).replaceAll('\\', '/');
  const dec = spawnSync('node', ['autobuild/run_tool.mjs', 'decode_audio', path.resolve(ogg).replaceAll('\\', '/'), raw],
    { encoding: 'utf8' });
  if (dec.status !== 0 || !fs.existsSync(raw)) { console.log(dec.stdout + dec.stderr); process.exit(1); }
  return [raw, String(loop.downbeat), String(loop.bpm), String(loop.speed)];
}
const onlyArg = process.argv.find((a) => a.startsWith('--only='));
const only = onlyArg ? onlyArg.slice(7).split(',') : null;
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'jingles_'));
for (const [name, kind, variant, level, loop] of JOBS) {
  if (only && !only.includes(path.basename(name))) continue;
  const raw = path.join(tmp, `${path.basename(name)}.f32`).replaceAll('\\', '/');
  const gen = spawnSync('node', ['autobuild/run_tool.mjs', 'make_jingles', '--', kind, raw, String(level),
    ...(variant ? [variant] : []), ...(loop ? loopArgs(loop, tmp) : [])], { encoding: 'utf8' });
  console.log(gen.stdout.split('\n').filter((l) => /^wrote|^note/.test(l)).join('\n'));
  if (gen.status !== 0 || !fs.existsSync(raw)) { console.log(gen.stdout + gen.stderr); process.exit(1); }
  const enc = spawnSync('node', ['autobuild/encode_ogg.mjs', raw, `${MUSIC}/${name}.ogg`, '--quality=6', '--fade-ms=5'],
    { encoding: 'utf8' });
  console.log(enc.stdout.trim());
  if (enc.status !== 0) { console.log(enc.stderr); process.exit(1); }
}
fs.rmSync(tmp, { recursive: true, force: true });
