// Node entry: createWorld({ toc | addonDir | addon, savedVariables, ... }) with files and art read from disk.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { World, memoryStore } from '../core/world.js';
import { parseToc } from '../core/toc.js';
import { jsToLuaAssignments } from '../core/svjs.js';
import { compactMetrics, createMeasurer, FAMILY_FILES } from '../core/fontmetrics.js';

const require = createRequire(import.meta.url);
// LUA_COMPAT_FLOATSTRING must be set before fengari's luaconf is evaluated.
const conf = process.env.FENGARICONF ? JSON.parse(process.env.FENGARICONF) : {};
process.env.FENGARICONF = JSON.stringify({ ...conf, LUA_COMPAT_FLOATSTRING: true });
const fengari = require('fengari');

export const EMULATOR_DIR = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
export const REPO_ROOT = path.resolve(EMULATOR_DIR, '..', '..');

/** Read an addon folder: { name, toc, files, dir }. `tocPath` may be the .toc file or the folder. */
export function loadAddonDir(tocPath) {
  let tocFile = tocPath;
  if (fs.existsSync(tocPath) && fs.statSync(tocPath).isDirectory()) {
    const toc = fs.readdirSync(tocPath).find((f) => f.toLowerCase().endsWith('.toc'));
    if (!toc) throw new Error(`No .toc file in ${tocPath}`);
    tocFile = path.join(tocPath, toc);
  }
  const dir = path.dirname(tocFile);
  const name = path.basename(tocFile).replace(/\.toc$/i, '');
  const toc = fs.readFileSync(tocFile, 'utf8');
  const files = {};
  for (const f of parseToc(toc).files) {
    const p = path.join(dir, f);
    if (fs.existsSync(p)) files[f] = fs.readFileSync(p, 'utf8');
  }
  return { name, toc, files, dir };
}

function walk(dir, base, out, ext = '.png') {
  if (!fs.existsSync(dir)) return out;
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walk(p, base, out, ext);
    else if (e.name.toLowerCase().endsWith(ext)) out.push(path.relative(base, p).replace(/\\/g, '/'));
  }
  return out;
}

/**
 * Media manifest from disk. `urlFor(absPath)` maps a file to the URL the page should use
 * (relative for dist/index.html, absolute paths for headless use).
 */
export function buildManifest(addonDir, { clientArtDir = path.join(EMULATOR_DIR, 'client-art'), urlFor = (p) => p } = {}) {
  const manifest = { client: {}, addon: {}, fileIds: {}, atlas: {} };
  for (const rel of walk(clientArtDir, clientArtDir, [])) {
    const key = rel.toLowerCase().replace(/\.png$/, '');
    const url = urlFor(path.join(clientArtDir, rel));
    if (key.startsWith('atlas/')) manifest.atlas[key.slice(6)] = url;
    else manifest.client[key] = url;
  }
  const idFile = path.join(clientArtDir, 'fileids.json');
  if (fs.existsSync(idFile)) {
    try { Object.assign(manifest.fileIds, JSON.parse(fs.readFileSync(idFile, 'utf8'))); } catch { /* ignore malformed */ }
  }
  if (addonDir) {
    for (const rel of walk(addonDir, addonDir, [])) {
      manifest.addon[rel.toLowerCase().replace(/\.png$/, '')] = urlFor(path.join(addonDir, rel));
    }
  }
  return manifest;
}

export const CLIENT_FONTS_DIR = path.join(EMULATOR_DIR, 'client-art', 'fonts');

/** { family: compactMetrics } for every client font found in `dir` (tools/extract/export_fonts.py writes them). */
export function loadClientFontMetrics(dir = CLIENT_FONTS_DIR) {
  const out = {};
  for (const [fam, file] of Object.entries(FAMILY_FILES)) {
    const p = path.join(dir, file);
    if (fs.existsSync(p)) out[fam] = compactMetrics(fs.readFileSync(p));
  }
  return out;
}

let warnedApprox = false;
const measurers = new Map();
/**
 * The default measureText: the client's fonts when extracted, else the approximation (with a one-time warning).
 * `fonts: 'approx'` or PP_EMU_FONTS=approx forces the approximation; `kerning` or PP_EMU_KERNING=1 turns on
 * pair kerning.
 */
export function defaultMeasurer({ fonts = process.env.PP_EMU_FONTS, kerning = process.env.PP_EMU_KERNING === '1' } = {}) {
  const key = `${fonts === 'approx' ? 'approx' : 'client'}|${!!kerning}`;
  if (measurers.has(key)) return measurers.get(key);
  const metrics = fonts === 'approx' ? {} : loadClientFontMetrics();
  if (fonts !== 'approx' && !Object.keys(metrics).length && !warnedApprox) {
    warnedApprox = true;
    process.stderr.write('[emulator] client fonts not extracted (tools/emulator/client-art/fonts/): text is measured with the approximate width table. Run python -I tools/extract/export_fonts.py for real metrics.\n');
  }
  const m = createMeasurer(metrics, { kerning });
  measurers.set(key, m);
  return m;
}

/** A SavedVariables store persisted to a JSON file ({ addonName: luaText }). */
export function fileStore(file) {
  const read = () => { try { return JSON.parse(fs.readFileSync(file, 'utf8')); } catch { return {}; } };
  return {
    get: (k) => read()[k] ?? null,
    set: (k, v) => { const d = read(); d[k] = v; fs.mkdirSync(path.dirname(file), { recursive: true }); fs.writeFileSync(file, JSON.stringify(d, null, 2)); },
  };
}

/**
 * createWorld(options)
 *   toc             path to a .toc file or addon folder (default: <repo>/PuzzlesPeons)
 *   addon           { name, toc, files } (instead of `toc`)
 *   savedVariables  Lua text, or { VarName: jsValue } to start with saved data
 *   store           custom { get, set }; or savedVariablesFile: path to a JSON file store
 *   uiScale, screen: { width, height }, frameMs, measureText, onLog
 *   fonts           'approx' forces the approximate width table (default: the client's TTFs when extracted)
 *   kerning         apply the fonts' pair kerning (default off; PP_EMU_KERNING=1)
 *   printErrors     log Lua errors to stderr as they happen (default false)
 */
export function createWorld(options = {}) {
  const addon = options.addon || loadAddonDir(options.toc || path.join(REPO_ROOT, 'PuzzlesPeons'));
  let store = options.store;
  if (!store && options.savedVariablesFile) store = fileStore(options.savedVariablesFile);
  if (!store) store = memoryStore();
  if (options.savedVariables !== undefined) {
    const sv = options.savedVariables;
    store.set(addon.name, typeof sv === 'string' ? sv : jsToLuaAssignments(sv));
  }
  const manifest = options.manifest || buildManifest(addon.dir);
  const onLog = options.printErrors
    ? (kind, p) => { if (kind === 'error' && p) process.stderr.write(`[lua error] ${p.message}\n${p.stack}\n`); if (options.onLog) options.onLog(kind, p); }
    : options.onLog;
  const measureText = options.measureText || defaultMeasurer({ fonts: options.fonts ?? process.env.PP_EMU_FONTS, kerning: options.kerning ?? process.env.PP_EMU_KERNING === '1' });
  const world = new World({ ...options, fengari, addon, store, manifest, onLog, measureText });
  if (globalThis.__EMU_ON_WORLD) globalThis.__EMU_ON_WORLD(world);
  return world;
}

export { World, memoryStore };
