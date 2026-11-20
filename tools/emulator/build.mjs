#!/usr/bin/env node
// Bundles the emulator, Fengari and the addon Lua sources into dist/ (open dist/index.html via file://).
//
//   node tools/emulator/build.mjs                    bundle PuzzlesPeons (if present) + every fixture
//   node tools/emulator/build.mjs --default fixtures/grid   choose the addon the page opens by default
//   node tools/emulator/build.mjs --only fixtures/grid      bundle just one addon
//   node tools/emulator/build.mjs --watch            rebuild when Lua, TOC, art or emulator sources change
//
// Art is referenced with relative URLs (client-art/, <addon>/Media/), not copied, so dist/ must stay inside the repo.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import * as esbuild from 'esbuild';
import { loadAddonDir, buildManifest, loadClientFontMetrics, CLIENT_FONTS_DIR } from './src/node/index.js';
import { FAMILY_FILES } from './src/core/fontmetrics.js';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO = path.resolve(HERE, '..', '..');
const DIST = path.join(HERE, 'dist');

const args = process.argv.slice(2);
const opt = (name) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : undefined; };
const watch = args.includes('--watch');

function discoverAddons() {
  const list = [];
  const main = path.join(REPO, 'PuzzlesPeons');
  if (fs.existsSync(path.join(main, 'PuzzlesPeons.toc'))) list.push({ id: 'PuzzlesPeons', dir: main });
  const fx = path.join(HERE, 'fixtures');
  if (fs.existsSync(fx)) {
    for (const d of fs.readdirSync(fx, { withFileTypes: true })) {
      if (d.isDirectory() && fs.readdirSync(path.join(fx, d.name)).some((f) => f.endsWith('.toc'))) list.push({ id: `fixtures/${d.name}`, dir: path.join(fx, d.name) });
    }
  }
  return list;
}

const stubNode = {
  name: 'stub-node-builtins',
  setup(b) {
    b.onResolve({ filter: /^(fs|os|path|tmp|child_process|readline-sync)$/ }, (a) => ({ path: a.path, namespace: 'stub' }));
    b.onLoad({ filter: /.*/, namespace: 'stub' }, () => ({ contents: 'module.exports = {}', loader: 'js' }));
  },
};

async function build() {
  const t0 = Date.now();
  fs.mkdirSync(DIST, { recursive: true });
  const only = opt('--only');
  let addons = discoverAddons();
  if (only) addons = addons.filter((a) => a.id === only);
  if (!addons.length) throw new Error('No addons found to bundle');
  const urlFor = (abs) => path.relative(DIST, abs).split(path.sep).join('/');
  const out = { addons: {}, defaultAddon: opt('--default') || (addons.find((a) => a.id === 'PuzzlesPeons') ? 'PuzzlesPeons' : addons[0].id), builtAt: new Date().toISOString() };
  for (const a of addons) {
    const loaded = loadAddonDir(a.dir);
    const missing = Object.keys(loaded.files).length;
    const manifest = buildManifest(a.dir, { urlFor });
    const meta = Object.fromEntries(loaded.toc.split(/\r?\n/).map((l) => /^##\s*([^:]+?)\s*:\s*(.*)$/.exec(l)).filter(Boolean).map((m) => [m[1], m[2].trim()]));
    out.addons[a.id] = {
      name: loaded.name,
      title: `${(meta.Title || loaded.name).replace(/\|c[0-9a-fA-F]{8}|\|r/g, '')} (${a.id})`,
      toc: loaded.toc,
      files: loaded.files,
      manifest,
      compartment: { click: meta.AddonCompartmentFunc, enter: meta.AddonCompartmentFuncOnEnter, leave: meta.AddonCompartmentFuncOnLeave },
    };
    console.log(`  ${a.id}: ${missing} Lua files, ${Object.keys(manifest.addon).length} addon PNGs`);
  }
  const clientCount = Object.keys(Object.values(out.addons)[0].manifest.client).length;
  console.log(`  client-art: ${clientCount} PNGs`);
  fs.writeFileSync(path.join(DIST, 'addons.js'), `window.__EMU_BUNDLE = ${JSON.stringify(out)};\n`);
  // The client's fonts (tools/extract/export_fonts.py), embedded as base64 with their metric tables: fonts loaded
  // from file:// URLs are blocked as cross-origin, and the page must measure exactly what the headless runs do.
  const metrics = loadClientFontMetrics();
  const files = {};
  for (const fam of Object.keys(metrics)) files[fam] = fs.readFileSync(path.join(CLIENT_FONTS_DIR, FAMILY_FILES[fam])).toString('base64');
  fs.writeFileSync(path.join(DIST, 'fonts.js'), `window.__EMU_FONTS = ${JSON.stringify({ metrics, files })};\n`);
  console.log(Object.keys(metrics).length ? `  client fonts: ${Object.keys(metrics).join(', ')}` : '  client fonts: not extracted (the page will use fallback fonts; run python -I tools/extract/export_fonts.py)');

  await esbuild.build({
    entryPoints: [path.join(HERE, 'src', 'browser', 'main.js')],
    bundle: true, format: 'iife', platform: 'browser', target: 'es2020',
    outfile: path.join(DIST, 'emulator.js'),
    plugins: [stubNode],
    define: { 'process.env.FENGARICONF': JSON.stringify(JSON.stringify({ LUA_COMPAT_FLOATSTRING: true })) },
    logLevel: 'warning', sourcemap: true,
  });
  const cssText = fs.readFileSync(path.join(HERE, 'src', 'browser', 'page.css'), 'utf8');
  fs.writeFileSync(path.join(DIST, 'index.html'), `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>WoW UI Emulator</title>
<style>
${cssText}
</style>
</head>
<body>
<noscript>The emulator needs JavaScript.</noscript>
<script src="addons.js"></script>
<script src="fonts.js"></script>
<script src="emulator.js"></script>
</body>
</html>
`);
  console.log(`built ${path.relative(REPO, path.join(DIST, 'index.html'))} in ${Date.now() - t0} ms (default addon: ${out.defaultAddon})`);
}

await build();

if (watch) {
  const roots = [path.join(REPO, 'PuzzlesPeons'), path.join(HERE, 'fixtures'), path.join(HERE, 'src'), path.join(HERE, 'client-art')].filter((p) => fs.existsSync(p));
  let timer = null;
  const kick = () => { clearTimeout(timer); timer = setTimeout(() => build().catch((e) => console.error(e.message)), 150); };
  for (const r of roots) fs.watch(r, { recursive: true }, kick);
  console.log(`watching ${roots.length} folders for changes...`);
}
