// PT19-10: re-encodes an 8-bit RGB/RGBA PNG losslessly, smaller: each row gets
// the filter with the smallest sum of absolute bytes (and the five single-filter
// encodings are tried too), deflated at level 9; the smallest result is written
// back if it is smaller than the input. Godot's save_png uses zlib's default level.
//   node autobuild/png_squeeze.mjs <file.png>
import { readFileSync, writeFileSync } from "node:fs";
import { inflateSync, deflateSync, crc32, constants } from "node:zlib";

export function squeezePng(path) {
  const src = readFileSync(path);
  let at = 8;
  let ihdr = null;
  const idat = [];
  while (at < src.length) {
    const len = src.readUInt32BE(at);
    const type = src.toString("latin1", at + 4, at + 8);
    const data = src.subarray(at + 8, at + 8 + len);
    if (type === "IHDR") ihdr = Buffer.from(data);
    if (type === "IDAT") idat.push(data);
    at += 12 + len;
  }
  const w = ihdr.readUInt32BE(0);
  const h = ihdr.readUInt32BE(4);
  const depth = ihdr[8];
  const colour = ihdr[9];
  const bpp = { 2: 3, 6: 4 }[colour];
  if (depth !== 8 || !bpp || ihdr[12] !== 0) return { before: src.length, after: src.length, skipped: true };
  const raw = inflateSync(Buffer.concat(idat));
  const stride = w * bpp;
  // Unfilter into plain rows.
  const rows = [];
  let prev = Buffer.alloc(stride);
  for (let y = 0; y < h; y++) {
    const f = raw[y * (stride + 1)];
    const line = Buffer.from(raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1)));
    for (let i = 0; i < stride; i++) {
      const a = i >= bpp ? line[i - bpp] : 0;
      const b = prev[i];
      const c = i >= bpp ? prev[i - bpp] : 0;
      line[i] = (line[i] + [0, a, b, (a + b) >> 1, paeth(a, b, c)][f]) & 255;
    }
    rows.push(line);
    prev = line;
  }
  const filtered = (pick) => {
    const out = Buffer.alloc(h * (stride + 1));
    let up = Buffer.alloc(stride);
    for (let y = 0; y < h; y++) {
      const line = rows[y];
      let best = null;
      let bestF = 0;
      let bestCost = Infinity;
      for (const f of pick === -1 ? [0, 1, 2, 3, 4] : [pick]) {
        const enc = Buffer.alloc(stride);
        let cost = 0;
        for (let i = 0; i < stride; i++) {
          const a = i >= bpp ? line[i - bpp] : 0;
          const b = up[i];
          const c = i >= bpp ? up[i - bpp] : 0;
          const v = (line[i] - [0, a, b, (a + b) >> 1, paeth(a, b, c)][f]) & 255;
          enc[i] = v;
          cost += v < 128 ? v : 256 - v;
        }
        if (cost < bestCost) { bestCost = cost; best = enc; bestF = f; }
      }
      out[y * (stride + 1)] = bestF;
      best.copy(out, y * (stride + 1) + 1);
      up = line;
    }
    return out;
  };
  let smallest = null;
  for (const pick of [-1, 1, 2, 4]) {
    for (const strategy of [constants.Z_DEFAULT_STRATEGY, constants.Z_FILTERED]) {
      const z = deflateSync(filtered(pick), { level: 9, memLevel: 9, strategy });
      if (!smallest || z.length < smallest.length) smallest = z;
    }
  }
  const chunk = (type, data) => {
    const head = Buffer.alloc(8);
    head.writeUInt32BE(data.length, 0);
    head.write(type, 4, "latin1");
    const crc = Buffer.alloc(4);
    crc.writeUInt32BE(crc32(Buffer.concat([head.subarray(4), data])) >>> 0, 0);
    return Buffer.concat([head, data, crc]);
  };
  const png = Buffer.concat([src.subarray(0, 8), chunk("IHDR", ihdr), chunk("IDAT", smallest), chunk("IEND", Buffer.alloc(0))]);
  if (png.length < src.length) writeFileSync(path, png);
  return { before: src.length, after: Math.min(png.length, src.length) };
}

function paeth(a, b, c) {
  const p = a + b - c;
  const pa = Math.abs(p - a);
  const pb = Math.abs(p - b);
  const pc = Math.abs(p - c);
  return pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
}

if (process.argv[1] && process.argv[1].endsWith("png_squeeze.mjs")) {
  for (const p of process.argv.slice(2)) {
    const r = squeezePng(p);
    console.log(`PNG_SQUEEZE: ${p} ${r.before} -> ${r.after} bytes${r.skipped ? " (not 8-bit RGB/RGBA, left)" : ""}`);
  }
}
