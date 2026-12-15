// PT15-16: makes the end sequence's jingles and the front page's sound with
// godot/tools/make_jingles.gd, encodes them with encode_ogg.mjs and writes them into
// godot/art/audio/music/ (shipped) and godot/art/audio/music/candidates/ (alternates,
// not shipped). Then measure them with jingle_features.mjs.
//   node autobuild/make_jingles.mjs [--only=jingle_lose,front_page_b]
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
  ['jingle_winners', 'win', '', MUSIC_RMS_DB],
  ['front_page', 'page', '', EFFECT_PEAK_DB],
  ['candidates/jingle_lose_b', 'lose', 'b', MUSIC_RMS_DB],
  ['candidates/jingle_lose_c', 'lose', 'c', MUSIC_RMS_DB],
  ['candidates/jingle_winners_b', 'win', 'b', MUSIC_RMS_DB],
  ['candidates/jingle_winners_c', 'win', 'c', MUSIC_RMS_DB],
  ['candidates/front_page_b', 'page', 'b', EFFECT_PEAK_DB],
  ['candidates/front_page_c', 'page', 'c', EFFECT_PEAK_DB],
];
const onlyArg = process.argv.find((a) => a.startsWith('--only='));
const only = onlyArg ? onlyArg.slice(7).split(',') : null;
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'jingles_'));
for (const [name, kind, variant, level] of JOBS) {
  if (only && !only.includes(path.basename(name))) continue;
  const raw = path.join(tmp, `${path.basename(name)}.f32`).replaceAll('\\', '/');
  const gen = spawnSync('node', ['autobuild/run_tool.mjs', 'make_jingles', '--', kind, raw, String(level),
    ...(variant ? [variant] : [])], { encoding: 'utf8' });
  console.log(gen.stdout.split('\n').filter((l) => /^wrote|^note/.test(l)).join('\n'));
  if (gen.status !== 0 || !fs.existsSync(raw)) { console.log(gen.stdout + gen.stderr); process.exit(1); }
  const enc = spawnSync('node', ['autobuild/encode_ogg.mjs', raw, `${MUSIC}/${name}.ogg`, '--quality=6', '--fade-ms=5'],
    { encoding: 'utf8' });
  console.log(enc.stdout.trim());
  if (enc.status !== 0) { console.log(enc.stderr); process.exit(1); }
}
fs.rmSync(tmp, { recursive: true, force: true });
