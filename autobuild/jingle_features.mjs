// Measures a jingle's musical features without listening (PT14-5): length, the
// melody's pitch over time (harmonic-sum f0 per 93 ms window), start vs end note, the
// key (Krumhansl-Schmuckler on the whole chroma: best major vs best minor), the final
// chord's root and whether its third is major or minor, and brightness (spectral
// centroid, energy-weighted). PT15-16: also the loud-part RMS (dBFS: the RMS over the
// 93 ms windows within 12 dB of the loudest) and the peak in dBFS, for level matching.
// Decodes through godot/tools/decode_audio.gd.
//   node autobuild/jingle_features.mjs <abs path.ogg> [...]
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const GODOT = process.env.GODOT_BIN || 'C:/Godot/Godot_v4.7.1-stable_win64_console.exe';
const RATE = 44100;
const N = 4096;
const HOP = 1024;
const NAMES = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
const MAJOR = [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88];
const MINOR = [6.33, 2.68, 3.52, 5.38, 2.6, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17];

function fft(re, im) {
  const n = re.length;
  for (let i = 1, j = 0; i < n; i++) {
    let bit = n >> 1;
    for (; j & bit; bit >>= 1) j ^= bit;
    j ^= bit;
    if (i < j) { [re[i], re[j]] = [re[j], re[i]]; [im[i], im[j]] = [im[j], im[i]]; }
  }
  for (let len = 2; len <= n; len <<= 1) {
    const a = (-2 * Math.PI) / len;
    for (let i = 0; i < n; i += len) {
      for (let k = 0; k < len / 2; k++) {
        const c = Math.cos(a * k), s = Math.sin(a * k);
        const ur = re[i + k], ui = im[i + k];
        const vr = re[i + k + len / 2] * c - im[i + k + len / 2] * s;
        const vi = re[i + k + len / 2] * s + im[i + k + len / 2] * c;
        re[i + k] = ur + vr; im[i + k] = ui + vi;
        re[i + k + len / 2] = ur - vr; im[i + k + len / 2] = ui - vi;
      }
    }
  }
}

const midiName = (m) => `${NAMES[((m % 12) + 12) % 12]}${Math.floor(m / 12) - 1}`;
const median = (a) => { const s = [...a].sort((x, y) => x - y); return s.length ? s[Math.floor(s.length / 2)] : NaN; };
function corr(a, b) {
  const ma = a.reduce((x, y) => x + y) / 12, mb = b.reduce((x, y) => x + y) / 12;
  let num = 0, da = 0, db = 0;
  for (let i = 0; i < 12; i++) { num += (a[i] - ma) * (b[i] - mb); da += (a[i] - ma) ** 2; db += (b[i] - mb) ** 2; }
  return num / Math.sqrt(da * db);
}

function analyse(file) {
  const tmp = path.join(os.tmpdir(), `jf_${path.basename(file)}.f32`);
  const r = spawnSync(GODOT, ['--headless', '--path', 'godot', '--script', 'res://tools/decode_audio.gd', '--', file, tmp],
    { encoding: 'utf8', timeout: 120000 });
  if (!fs.existsSync(tmp)) { console.log(`${file}: decode failed\n${r.stdout}${r.stderr}`); return; }
  const raw = fs.readFileSync(tmp);
  fs.unlinkSync(tmp);
  const st = new Float32Array(raw.buffer, raw.byteOffset, raw.length / 4);
  const mono = new Float32Array(st.length / 2);
  let peak = 0;
  for (let i = 0; i < mono.length; i++) { mono[i] = (st[2 * i] + st[2 * i + 1]) / 2; peak = Math.max(peak, Math.abs(st[2 * i]), Math.abs(st[2 * i + 1])); }
  const hann = Float64Array.from({ length: N }, (_, i) => 0.5 - 0.5 * Math.cos((2 * Math.PI * i) / (N - 1)));
  const frames = [];
  for (let at = 0; at + N <= mono.length || at === 0; at += HOP) {
    const re = new Float64Array(N), im = new Float64Array(N);
    let e = 0;
    for (let i = 0; i < N; i++) { const v = at + i < mono.length ? mono[at + i] : 0; re[i] = v * hann[i]; e += v * v; }
    fft(re, im);
    const mag = new Float64Array(N / 2);
    for (let k = 0; k < N / 2; k++) mag[k] = Math.hypot(re[k], im[k]);
    frames.push({ t: at / RATE, rms: Math.sqrt(e / N), mag });
    if (at + N > mono.length) break;
  }
  const maxRms = Math.max(...frames.map((f) => f.rms));
  const loud = frames.filter((f) => f.rms > maxRms * 0.12);
  const body = frames.filter((f) => f.rms > maxRms * 0.25);
  const loudRms = Math.sqrt(body.reduce((a, f) => a + f.rms * f.rms, 0) / body.length);
  const db = (v) => (20 * Math.log10(Math.max(v, 1e-9))).toFixed(1);
  const binHz = RATE / N;
  const at = (mag, hz) => { const k = Math.round(hz / binHz); return Math.max(mag[k - 1] ?? 0, mag[k] ?? 0, mag[k + 1] ?? 0); };
  let cNum = 0, cDen = 0;
  const chromaAll = new Array(12).fill(0);
  for (const f of loud) {
    let num = 0, den = 0;
    for (let k = 1; k < N / 2; k++) {
      const hz = k * binHz;
      if (hz < 60 || hz > 10000) continue;
      num += hz * f.mag[k]; den += f.mag[k];
      if (hz >= 100 && hz <= 2500) {
        const pc = ((Math.round(12 * Math.log2(hz / 440)) + 9) % 12 + 12) % 12;
        const w = f.mag[k] * f.mag[k];
        f.chroma ??= new Array(12).fill(0);
        f.chroma[pc] += w;
      }
    }
    f.centroid = num / den;
    cNum += f.centroid * f.rms * f.rms; cDen += f.rms * f.rms;
    for (let i = 0; i < 12; i++) chromaAll[i] += f.chroma[i] / Math.max(...f.chroma);
    let best = -1, bestM = 0;
    for (let m = 45; m <= 88; m++) {
      const f0 = 440 * 2 ** ((m - 69) / 12);
      let s = 0;
      for (let h = 1; h <= 5; h++) s += at(f.mag, f0 * h) * 0.75 ** (h - 1);
      if (s > best) { best = s; bestM = m; }
    }
    f.midi = bestM;
  }
  const third = Math.max(1, Math.floor(loud.length / 3));
  const startM = median(loud.slice(0, third).map((f) => f.midi));
  const endM = median(loud.slice(-third).map((f) => f.midi));
  const firstNote = loud[0].midi, lastNote = loud[loud.length - 1].midi;
  // Final chord: the chroma of the last 0.35 s that still sounds.
  const tEnd = loud[loud.length - 1].t;
  const tail = loud.filter((f) => f.t >= tEnd - 0.35);
  const ch = new Array(12).fill(0);
  for (const f of tail) for (let i = 0; i < 12; i++) ch[i] += f.chroma[i];
  const top = Math.max(...ch);
  const chN = ch.map((v) => v / top);
  // The root is the pitch class whose triad (root + both thirds + fifth) explains most.
  let root = 0, rootScore = -1;
  for (let p = 0; p < 12; p++) {
    const s = chN[p] + chN[(p + 7) % 12] * 0.8 + Math.max(chN[(p + 4) % 12], chN[(p + 3) % 12]) * 0.6;
    if (s > rootScore) { rootScore = s; root = p; }
  }
  const maj3 = chN[(root + 4) % 12], min3 = chN[(root + 3) % 12], fifth = chN[(root + 7) % 12];
  let bestMaj = [-2, 0], bestMin = [-2, 0];
  for (let k = 0; k < 12; k++) {
    const rot = chromaAll.map((_, i) => chromaAll[(i + k) % 12]);
    const a = corr(rot, MAJOR), b = corr(rot, MINOR);
    if (a > bestMaj[0]) bestMaj = [a, k];
    if (b > bestMin[0]) bestMin = [b, k];
  }
  const contour = loud.filter((_, i) => i % 3 === 0).map((f) => `${f.t.toFixed(2)}:${midiName(f.midi)}`).join(' ');
  console.log(`\n${path.basename(file)}  ${(mono.length / RATE).toFixed(2)} s sounding, peak ${peak.toFixed(2)} (${db(peak)} dBFS), loud-part RMS ${db(loudRms)} dBFS`);
  console.log(`  melody: start ${midiName(firstNote)} -> end ${midiName(lastNote)}; first-third median ${midiName(startM)} -> last-third ${midiName(endM)} (${endM - startM >= 0 ? '+' : ''}${endM - startM} st)`);
  console.log(`  key: major ${NAMES[bestMaj[1]]} r=${bestMaj[0].toFixed(2)} | minor ${NAMES[bestMin[1]]}m r=${bestMin[0].toFixed(2)} -> ${bestMaj[0] >= bestMin[0] ? 'MAJOR' : 'MINOR'}`);
  console.log(`  final chord (last 0.35 s): root ${NAMES[root]}, maj3 ${maj3.toFixed(2)} min3 ${min3.toFixed(2)} 5th ${fifth.toFixed(2)} -> ${maj3 > min3 ? 'major' : 'minor'} third`);
  console.log(`  centroid ${Math.round(cNum / cDen)} Hz`);
  console.log(`  contour ${contour}`);
}

for (const f of process.argv.slice(2)) analyse(path.resolve(f));
