// Checks the macOS export zip (PT12-0) without a Mac and without an unzip tool:
// a pure-node zip reader (central directory + zlib.inflateRawSync).
//   node autobuild/mac_zip_check.mjs build/CashGrab-mac.zip [path/to/macos.zip template]
// Prints one line per check and the size; exit 1 if any check fails.
// build.mjs imports `checkMacZip`.
import { readFileSync, statSync, existsSync } from "node:fs";
import { inflateRawSync } from "node:zlib";
import { pathToFileURL } from "node:url";

const APP_NAME = "Cash Grab";
const VERSION = "0.1.0";
const CPU_X86_64 = 0x01000007;
const CPU_ARM64 = 0x0100000c;
const LC_CODE_SIGNATURE = 0x1d;

// Every entry: name, unix mode (external attributes >>> 16), method, sizes, local header offset.
function readEntries(buf) {
  let end = buf.length - 22;
  while (end >= 0 && buf.readUInt32LE(end) !== 0x06054b50) end--;
  if (end < 0) throw new Error("not a zip (no end of central directory)");
  const count = buf.readUInt16LE(end + 10);
  let at = buf.readUInt32LE(end + 16);
  const entries = new Map();
  for (let i = 0; i < count; i++) {
    if (buf.readUInt32LE(at) !== 0x02014b50) throw new Error(`bad central directory entry ${i}`);
    const nameLen = buf.readUInt16LE(at + 28);
    const extraLen = buf.readUInt16LE(at + 30);
    const commentLen = buf.readUInt16LE(at + 32);
    const name = buf.toString("utf8", at + 46, at + 46 + nameLen);
    entries.set(name, {
      name,
      method: buf.readUInt16LE(at + 10),
      packed: buf.readUInt32LE(at + 20),
      size: buf.readUInt32LE(at + 24),
      mode: buf.readUInt32LE(at + 38) >>> 16,
      local: buf.readUInt32LE(at + 42),
    });
    at += 46 + nameLen + extraLen + commentLen;
  }
  return entries;
}

function extract(buf, entry) {
  if (entry.packed === 0xffffffff || entry.local === 0xffffffff) throw new Error("zip64 entry not supported");
  const at = entry.local;
  if (buf.readUInt32LE(at) !== 0x04034b50) throw new Error(`bad local header for ${entry.name}`);
  const start = at + 30 + buf.readUInt16LE(at + 26) + buf.readUInt16LE(at + 28);
  const data = buf.subarray(start, start + entry.packed);
  if (entry.method === 0) return data;
  if (entry.method === 8) return inflateRawSync(data);
  throw new Error(`unknown compression ${entry.method} for ${entry.name}`);
}

function plistString(xml, key) {
  const m = xml.match(new RegExp(`<key>${key}</key>\\s*<string>([^<]*)</string>`));
  return m ? m[1] : null;
}

// The signature SuperBlob at `at` holds a CodeDirectory with the CS_ADHOC flag (0x2).
function adhocDirectory(bin, at) {
  if (bin.readUInt32BE(at) !== 0xfade0cc0) return false;
  const count = bin.readUInt32BE(at + 8);
  for (let i = 0; i < count; i++) {
    const blob = at + bin.readUInt32BE(at + 12 + i * 8 + 4);
    if (bin.readUInt32BE(blob) === 0xfade0c02 && (bin.readUInt32BE(blob + 12) & 0x2) !== 0) return true;
  }
  return false;
}

// Each slice of a fat Mach-O: {cpu, signed} (signed = has an LC_CODE_SIGNATURE).
function machSlices(bin) {
  if (bin.readUInt32BE(0) !== 0xcafebabe) return null;
  const slices = [];
  const n = bin.readUInt32BE(4);
  for (let i = 0; i < n; i++) {
    const cpu = bin.readUInt32BE(8 + i * 20);
    const offset = bin.readUInt32BE(8 + i * 20 + 8);
    let signed = false;
    if (bin.readUInt32LE(offset) === 0xfeedfacf) {
      const ncmds = bin.readUInt32LE(offset + 16);
      let at = offset + 32;
      for (let c = 0; c < ncmds; c++) {
        const cmd = bin.readUInt32LE(at);
        if (cmd === LC_CODE_SIGNATURE) signed = adhocDirectory(bin, offset + bin.readUInt32LE(at + 8));
        at += bin.readUInt32LE(at + 4);
      }
    }
    slices.push({ cpu, signed });
  }
  return slices;
}

// Returns {ok, lines, mb}. Never throws; a reader error is one failed line.
export function checkMacZip(path, template = null) {
  const lines = [];
  let ok = true;
  const check = (pass, text) => {
    lines.push(`${pass ? "ok  " : "FAIL"} ${text}`);
    if (!pass) ok = false;
  };
  let mb = "0";
  try {
    mb = (statSync(path).size / 1048576).toFixed(1);
    const buf = readFileSync(path);
    const entries = readEntries(buf);
    const names = [...entries.keys()];
    const plistName = names.find((n) => /^[^/]+\.app\/Contents\/Info\.plist$/.test(n));
    check(!!plistName, `Info.plist present (${plistName ?? "none"})`);
    if (!plistName) return { ok, lines, mb };
    const app = plistName.slice(0, plistName.indexOf("/Contents/"));
    const xml = extract(buf, entries.get(plistName)).toString("utf8");
    const bundleName = plistString(xml, "CFBundleName") ?? "";
    const short = plistString(xml, "CFBundleShortVersionString");
    check(bundleName.includes(APP_NAME) && short === VERSION,
      `Info.plist: CFBundleName "${bundleName}", version ${short}`);
    const exeName = plistString(xml, "CFBundleExecutable") ?? "";
    const exe = entries.get(`${app}/Contents/MacOS/${exeName}`);
    check(!!exe && (exe.mode & 0o111) !== 0,
      `executable ${app}/Contents/MacOS/${exeName} ${exe ? "mode " + exe.mode.toString(8) : "missing"}`);
    if (exe) {
      const bin = extract(buf, exe);
      const slices = machSlices(bin);
      const cpus = (slices ?? []).map((s) => s.cpu);
      check(!!slices && cpus.includes(CPU_X86_64) && cpus.includes(CPU_ARM64),
        `universal binary: ${slices ? cpus.map((c) => c === CPU_X86_64 ? "x86_64" : c === CPU_ARM64 ? "arm64" : "0x" + c.toString(16)).join(" + ") : "not a fat Mach-O"} (${(bin.length / 1048576).toFixed(1)} MB)`);
      const sealed = entries.has(`${app}/Contents/_CodeSignature/CodeResources`);
      check(sealed && !!slices && slices.every((s) => s.signed),
        `ad-hoc signature: CodeResources ${sealed ? "present" : "missing"}, ad-hoc LC_CODE_SIGNATURE in ${(slices ?? []).filter((s) => s.signed).length} of ${(slices ?? []).length} slices`);
    }
    const pck = names.find((n) => n.startsWith(`${app}/Contents/Resources/`) && n.endsWith(".pck"));
    check(!!pck, `pck: ${pck ?? "missing"}${pck ? ` (${(entries.get(pck).size / 1048576).toFixed(1)} MB)` : ""}`);
    // PT15-17: the app icon is ours, not the template's Godot icon (compared
    // byte for byte with the template's icns when the template is given).
    const icnsName = names.find((n) => n.startsWith(`${app}/Contents/Resources/`) && n.endsWith(".icns"));
    if (!icnsName) {
      check(false, "app icon: no .icns in Contents/Resources");
    } else {
      const icns = extract(buf, entries.get(icnsName));
      let same = null;
      if (template && existsSync(template)) {
        const tbuf = readFileSync(template);
        const tentries = readEntries(tbuf);
        const tname = [...tentries.keys()].find((n) => /Contents\/Resources\/[^/]+\.icns$/.test(n));
        if (tname) same = Buffer.compare(extract(tbuf, tentries.get(tname)), icns) === 0;
      }
      check(same !== true, `app icon: ${icnsName.slice(app.length + 1)} ${(icns.length / 1024).toFixed(0)} KB, ` +
        (same === null ? "template not compared" : "differs from the template's Godot icon"));
    }
  } catch (err) {
    check(false, `could not read ${path}: ${err.message}`);
  }
  return { ok, lines, mb };
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? "").href) {
  const path = process.argv[2] ?? "build/CashGrab-mac.zip";
  const { ok, lines, mb } = checkMacZip(path, process.argv[3] ?? null);
  console.log(lines.join("\n"));
  console.log(`MAC: ${ok ? "ok" : "FAILED"} ${mb} MB ${path}`);
  process.exit(ok ? 0 : 1);
}
