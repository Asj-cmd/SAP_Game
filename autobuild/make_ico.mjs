// PT15-17: packs PNG files into one Windows .ico (PNG-in-ICO entries, Vista+),
// no dependencies. Each PNG must be square, 1..256 px.
//   node autobuild/make_ico.mjs <out.ico> <a.png> [b.png ...]
import { readFileSync, writeFileSync } from "node:fs";
import { pathToFileURL } from "node:url";

function pngSize(buf, path) {
  if (buf.readUInt32BE(0) !== 0x89504e47 || buf.toString("latin1", 12, 16) !== "IHDR") {
    throw new Error(`${path} is not a PNG`);
  }
  return { w: buf.readUInt32BE(16), h: buf.readUInt32BE(20) };
}

export function makeIco(out, pngs) {
  const images = pngs.map((p) => {
    const data = readFileSync(p);
    const { w, h } = pngSize(data, p);
    if (w !== h || w < 1 || w > 256) throw new Error(`${p} is ${w}x${h}; an ICO entry is square, 1..256 px`);
    return { data, w };
  }).sort((a, b) => a.w - b.w);
  const header = Buffer.alloc(6 + 16 * images.length);
  header.writeUInt16LE(0, 0); // reserved
  header.writeUInt16LE(1, 2); // 1 = icon
  header.writeUInt16LE(images.length, 4);
  let offset = header.length;
  images.forEach((img, i) => {
    const at = 6 + 16 * i;
    header.writeUInt8(img.w === 256 ? 0 : img.w, at); // 0 means 256
    header.writeUInt8(img.w === 256 ? 0 : img.w, at + 1);
    header.writeUInt8(0, at + 2); // no palette
    header.writeUInt8(0, at + 3);
    header.writeUInt16LE(1, at + 4); // planes
    header.writeUInt16LE(32, at + 6); // bits per pixel
    header.writeUInt32LE(img.data.length, at + 8);
    header.writeUInt32LE(offset, at + 12);
    offset += img.data.length;
  });
  writeFileSync(out, Buffer.concat([header, ...images.map((i) => i.data)]));
  return images.map((i) => i.w);
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? "").href) {
  const [out, ...pngs] = process.argv.slice(2);
  if (!out || !pngs.length) {
    console.error("usage: node autobuild/make_ico.mjs <out.ico> <a.png> [b.png ...]");
    process.exit(2);
  }
  console.log(`ICO: ${out} sizes ${makeIco(out, pngs).join(", ")}`);
}
