// PT17-3: downloads Poly Haven HDRIs (CC0) as .hdr into the gitignored
// autobuild/Incoming/polyhaven_hdri/, md5-checked against Poly Haven's file list.
// godot/tools/make_portraits.gd turns a horizon view of each into a framed photo.
//   node autobuild/fetch_hdri.mjs <slug> [<slug> ...] [--res=2k]
import { createHash } from "node:crypto";
import { mkdirSync, writeFileSync, existsSync, readFileSync } from "node:fs";
import { join } from "node:path";

const args = process.argv.slice(2);
const resArg = args.find((a) => a.startsWith("--res="));
const res = resArg ? resArg.slice(6) : "2k";
const slugs = args.filter((a) => !a.startsWith("--"));
if (!slugs.length) {
  console.error("usage: node autobuild/fetch_hdri.mjs <slug> [...] [--res=2k]");
  process.exit(2);
}
const outDir = join("autobuild", "Incoming", "polyhaven_hdri");
mkdirSync(outDir, { recursive: true });
let failed = 0;
for (const slug of slugs) {
  const listing = await (await fetch(`https://api.polyhaven.com/files/${slug}`)).json();
  const entry = listing?.hdri?.[res]?.hdr;
  if (!entry) {
    console.error(`no hdr at ${res} for ${slug}`);
    failed++;
    continue;
  }
  const dest = join(outDir, `${slug}_${res}.hdr`);
  if (existsSync(dest) && md5(readFileSync(dest)) === entry.md5) {
    console.log(`have  ${dest}`);
    continue;
  }
  const body = Buffer.from(await (await fetch(entry.url)).arrayBuffer());
  if (md5(body) !== entry.md5) {
    console.error(`md5 mismatch: ${entry.url}`);
    failed++;
    continue;
  }
  writeFileSync(dest, body);
  console.log(`got   ${dest} (${body.length} bytes)  source: https://polyhaven.com/a/${slug} (CC0)`);
}
process.exit(failed ? 1 : 0);

function md5(buf) {
  return createHash("md5").update(buf).digest("hex");
}
