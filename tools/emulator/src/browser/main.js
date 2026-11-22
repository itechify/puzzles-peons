// Browser entry: builds the page chrome, creates the World from the bundled addon sources and drives it with
// requestAnimationFrame. Everything behavioural lives in the core; this file only forwards DOM input.
import fengari from 'fengari';
import { World } from '../core/world.js';
import { DomRenderer, FONT_CSS } from './renderer.js';
import { createMeasurer } from '../core/fontmetrics.js';

const bundle = window.__EMU_BUNDLE;
const params = new URLSearchParams(location.search);
const PREF_KEY = 'ppemu:prefs';
const prefs = (() => { try { return JSON.parse(localStorage.getItem(PREF_KEY)) || {}; } catch { return {}; } })();
const savePrefs = () => { try { localStorage.setItem(PREF_KEY, JSON.stringify(prefs)); } catch { /* storage unavailable */ } };

const addonIds = Object.keys(bundle.addons);
let addonId = params.get('addon') || prefs.addon || bundle.defaultAddon || addonIds[0];
if (!bundle.addons[addonId]) addonId = bundle.defaultAddon || addonIds[0];
const uiScale = Number(params.get('scale') || prefs.scale || 0.64);
const [resW, resH] = String(params.get('res') || prefs.res || '1920x1080').split('x').map(Number);

// ---------------------------------------------------------------- SavedVariables in localStorage
const svKey = (name) => `ppemu:sv:${addonId}:${name}`;
const store = {
  get: (name) => { try { return localStorage.getItem(svKey(name)); } catch { return null; } },
  set: (name, text) => { try { localStorage.setItem(svKey(name), text); } catch { /* storage unavailable */ } },
};

// ---------------------------------------------------------------- text measurement
// With the client's fonts embedded by build.mjs (window.__EMU_FONTS), the page measures from the same advance-width
// tables as the headless runs and draws with the same TTFs. Without them (or with ?fonts=approx), it measures the
// fallback CSS fonts on a canvas.
const embedded = window.__EMU_FONTS;
const useClientFonts = !!(embedded && Object.keys(embedded.metrics || {}).length && params.get('fonts') !== 'approx');
const kerning = params.get('kerning') === '1';
let fontsReady = Promise.resolve([]);
if (useClientFonts) {
  const faces = [];
  for (const [fam, b64] of Object.entries(embedded.files || {})) {
    const bin = atob(b64); const bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    const face = new FontFace(`WoW ${fam}`, bytes.buffer);
    document.fonts.add(face);
    faces.push(face.load());
  }
  fontsReady = Promise.all(faces);
} else if (embedded) {
  console.warn('[emulator] ?fonts=approx: measuring with fallback fonts');
} else {
  console.warn('[emulator] client fonts not embedded (run python -I tools/extract/export_fonts.py, then rebuild): measuring with fallback fonts');
}
const canvas = document.createElement('canvas');
const ctx = canvas.getContext('2d');
const measureCache = new Map();
const measureText = useClientFonts ? createMeasurer(embedded.metrics, { kerning }) : measureCanvas;
function measureCanvas(str, size, family) {
  const key = `${family}|${str}`;
  let w = measureCache.get(key);
  if (w === undefined) {
    ctx.font = `100px ${FONT_CSS[family] || FONT_CSS.friz}`;
    w = ctx.measureText(str).width / 100;
    if (measureCache.size > 20000) measureCache.clear();
    measureCache.set(key, w);
  }
  return w * size;
}

// ---------------------------------------------------------------- page chrome
document.body.innerHTML = `
<div id="app">
  <div id="toolbar">
    <div class="group"><label>Addon</label><select id="addon"></select></div>
    <div class="group">
      <button id="reload" title="/reload: PLAYER_LOGOUT, save SavedVariables, rebuild the UI">Reload</button>
      <button id="resetsv" title="Delete this addon's SavedVariables and reload">Reset SV</button>
    </div>
    <div class="group"><button id="combat" class="danger" title="Fires PLAYER_REGEN_DISABLED / ENABLED">Enter combat</button></div>
    <div class="group"><select id="worldevent" title="Fires the client events of ordinary play (kills, quests, bosses)">
      <option value="">World event...</option>
      <option value="kill">Kill with experience</option><option value="kills">50 kills</option><option value="grey">Grey kill</option>
      <option value="quest">Quest turned in</option><option value="level">Level up</option><option value="area">Area discovered</option>
      <option value="boss">Dungeon boss</option><option value="raid">Raid boss</option><option value="bg">Battleground finished</option>
      <option value="day">Clock +1 day</option><option value="week">Clock +1 week</option>
    </select></div>
    <div class="group"><label>UI scale</label><select id="scale"></select><label>Screen</label><select id="res"></select></div>
    <div class="group"><input id="slash" placeholder="/slash command  (Enter)" spellcheck="false"></div>
    <div class="group"><input id="addonmsg" placeholder="guild addon message from Guildmate  (Enter)" spellcheck="false" title="Injects CHAT_MSG_ADDON on the first registered prefix, channel GUILD, sender Guildmate (prefix|text to name another prefix)"></div>
    <div class="group">
      <button id="compartment" title="AddonCompartmentFunc from the TOC">Compartment</button>
      <button id="inspect" title="Outline frames, inspect on hover">Inspector</button>
      <button id="pause">Pause</button><button id="step" title="Advance one frame">Step</button>
    </div>
    <div class="group"><span id="status" class="badge">0 errors</span></div>
  </div>
  <div id="main">
    <div id="viewport"><div id="stage"></div></div>
    <div id="side">
      <div id="tabs">
        <button data-tab="errors" class="active">Errors <span id="errcount" class="badge">0</span></button>
        <button data-tab="chat">Chat</button>
        <button data-tab="sounds">Sounds</button>
        <button data-tab="warnings">Warnings <span id="warncount" class="badge">0</span></button>
        <button data-tab="frame">Frame</button>
      </div>
      <div id="pane-errors" class="tabpane active"></div>
      <div id="pane-chat" class="tabpane"></div>
      <div id="pane-sounds" class="tabpane"></div>
      <div id="pane-warnings" class="tabpane"></div>
      <div id="pane-frame" class="tabpane"><div class="empty">Turn on the inspector and hover a frame. Click pins it.</div></div>
    </div>
  </div>
</div>`;
if (kerning) document.body.classList.add('emu-kerning');
const $ = (id) => document.getElementById(id);
const stage = $('stage');
const viewport = $('viewport');

for (const id of addonIds) $('addon').add(new Option(bundle.addons[id].title || id, id, false, id === addonId));
for (const s of [0.53, 0.64, 0.71, 0.8, 0.9, 1, 1.15]) $('scale').add(new Option(String(s), String(s), false, s === uiScale));
if (![...$('scale').options].some((o) => o.selected)) $('scale').add(new Option(String(uiScale), String(uiScale), true, true));
for (const r of ['1920x1080', '2560x1440', '1280x720', '1366x768', '3440x1440']) $('res').add(new Option(r, r, false, r === `${resW}x${resH}`));

// ---------------------------------------------------------------- world
const addon = bundle.addons[addonId];
let world;
const renderer = new DomRenderer(null, stage);
function makeWorld() {
  world = new World({
    fengari, addon, manifest: addon.manifest, screen: { width: resW, height: resH }, uiScale, store, measureText,
    onLog: (kind) => { if (kind === 'error' || kind === 'warning') dirty.logs = true; if (kind === 'chat') dirty.chat = true; if (kind === 'sound') dirty.sounds = true; },
  });
  world.on('reset', () => renderer.reset());
  world.on('nativeError', (e) => console.error('[emulator JS error inside an API call]', e));
  renderer.setWorld(world);
}
const dirty = { logs: true, chat: true, sounds: true };
// For agents driving the page: window.emu.world is the same World API the headless runner exposes.
window.emu = { renderer, get world() { return world; }, fontsReady, fonts: useClientFonts ? 'client' : 'fallback', kerning };
makeWorld();

// ---------------------------------------------------------------- stage fit + input
let fit = { scale: 1, x: 0, y: 0 };
function layoutStage() {
  const vw = viewport.clientWidth; const vh = viewport.clientHeight;
  const sw = world.screen.width; const sh = world.screen.height;
  const s = Math.min(vw / sw, vh / sh);
  fit = { scale: s, x: (vw - sw * s) / 2, y: (vh - sh * s) / 2 };
  Object.assign(stage.style, { width: `${sw}px`, height: `${sh}px`, transform: `translate(${fit.x}px, ${fit.y}px) scale(${s})` });
}
new ResizeObserver(layoutStage).observe(viewport);
layoutStage();

function toUI(ev) {
  const rect = viewport.getBoundingClientRect();
  const px = (ev.clientX - rect.left - fit.x) / fit.scale;
  const py = (ev.clientY - rect.top - fit.y) / fit.scale;
  const k = world.screen.height / 768;
  const sx = px / k; const sy = 768 - py / k;
  return world.toUI(sx, sy);
}
const BUTTONS = ['LeftButton', 'MiddleButton', 'RightButton', 'Button4', 'Button5'];
let pinned = null;
viewport.addEventListener('mousedown', (ev) => {
  ev.preventDefault();
  if (document.activeElement && document.activeElement !== document.body) document.activeElement.blur();
  const [x, y] = toUI(ev);
  world.mouseMove(x, y);
  if (renderer.inspect && ev.altKey) { pinned = renderer.inspectTarget(); showFrameInfo(pinned); return; }
  world.mouseDown(x, y, BUTTONS[ev.button] || 'LeftButton');
  if (renderer.inspect) { pinned = renderer.inspectTarget(); showFrameInfo(pinned); }
});
window.addEventListener('mouseup', (ev) => { const [x, y] = toUI(ev); world.mouseUp(x, y, BUTTONS[ev.button] || 'LeftButton'); });
window.addEventListener('mousemove', (ev) => {
  const [x, y] = toUI(ev);
  world.mouseMove(x, y);
  if (renderer.inspect && !pinned) showFrameInfo(renderer.inspectTarget());
});
viewport.addEventListener('contextmenu', (ev) => ev.preventDefault());
viewport.addEventListener('wheel', (ev) => { ev.preventDefault(); world.mouseWheel(ev.deltaY < 0 ? 1 : -1); }, { passive: false });

const typingInChrome = () => { const a = document.activeElement; return a && (a.tagName === 'INPUT' || a.tagName === 'SELECT' || a.tagName === 'TEXTAREA'); };
window.addEventListener('keydown', (ev) => {
  world.setModifiers({ shift: ev.shiftKey, ctrl: ev.ctrlKey, alt: ev.altKey, meta: ev.metaKey });
  if (typingInChrome()) return;
  if (ev.key === 'Enter' && !world.focusedEditBox) { ev.preventDefault(); $('slash').focus(); return; }
  if (world.focusedEditBox && ev.key.length === 1 && !ev.ctrlKey && !ev.metaKey) { world.typeText(ev.key); ev.preventDefault(); return; }
  if (['Shift', 'Control', 'Alt', 'Meta'].includes(ev.key)) return;
  world.keyDown(ev.key);
  if (ev.key === 'Escape' || ev.key === 'Tab' || ev.key === ' ' || ev.key.startsWith('Arrow') || ev.key === 'Backspace') ev.preventDefault();
});
window.addEventListener('keyup', (ev) => {
  world.setModifiers({ shift: ev.shiftKey, ctrl: ev.ctrlKey, alt: ev.altKey, meta: ev.metaKey });
  if (!typingInChrome() && !['Shift', 'Control', 'Alt', 'Meta'].includes(ev.key)) world.keyUp(ev.key);
});
window.addEventListener('beforeunload', () => { try { world.logout(); } catch { /* best effort */ } });

// ---------------------------------------------------------------- toolbar actions
$('addon').onchange = () => { prefs.addon = $('addon').value; savePrefs(); const p = new URLSearchParams(location.search); p.set('addon', prefs.addon); location.search = p.toString(); };
$('reload').onclick = () => { world.reload(); dirty.logs = dirty.chat = true; };
$('resetsv').onclick = () => {
  try { localStorage.removeItem(svKey(addon.name)); } catch { /* storage unavailable */ }
  world.boot(false); // fresh login without saved data (no PLAYER_LOGOUT save)
  dirty.logs = dirty.chat = true;
};
$('combat').onclick = () => {
  world.setCombat(!world.combat);
  $('combat').classList.toggle('on', world.combat);
  $('combat').textContent = world.combat ? 'Leave combat' : 'Enter combat';
};
// Events of ordinary play outside the UI. Ids are made up and unique, so each one counts as new.
let worldSeq = 1;
$('worldevent').onchange = () => {
  const kind = $('worldevent').value; $('worldevent').value = '';
  const n = worldSeq++;
  const inside = (type, fn) => { const was = world.instance; world.setInstance(type); fn(); world.setInstance(was); };
  if (kind === 'kill') world.killUnit();
  else if (kind === 'kills') for (let i = 0; i < 50; i++) world.killUnit();
  else if (kind === 'grey') world.killUnit({ xp: 0 });
  else if (kind === 'quest') world.turnInQuest(9000 + n, 500, 100);
  else if (kind === 'level') world.levelUp();
  else if (kind === 'area') world.discoverArea('Area ' + n, 40);
  else if (kind === 'boss') inside('party', () => world.killBoss(9000 + n, 'Dungeon Boss ' + n));
  else if (kind === 'raid') inside('raid', () => world.killBoss(9500 + n, 'Raid Boss ' + n, { size: 40 }));
  else if (kind === 'bg') inside('pvp', () => { world.advanceServerTime(601); world.finishMatch(1); });
  else if (kind === 'day') world.advanceServerTime(86400);
  else if (kind === 'week') world.advanceServerTime(604800);
  dirty.logs = dirty.chat = true;
};
$('scale').onchange = () => { const s = Number($('scale').value); prefs.scale = s; savePrefs(); world.setUIScale(s); };
$('res').onchange = () => {
  const [w, h] = $('res').value.split('x').map(Number);
  prefs.res = $('res').value; savePrefs();
  world.setScreenSize(w, h); renderer.reset(); layoutStage();
};
$('slash').addEventListener('keydown', (ev) => {
  if (ev.key === 'Enter') {
    const v = $('slash').value.trim();
    if (v) { world.addChat(`> ${v}`, [0.6, 0.6, 0.6]); world.runSlash(v.startsWith('/') ? v : `/${v}`); }
    $('slash').value = ''; $('slash').blur();
  } else if (ev.key === 'Escape') $('slash').blur();
  ev.stopPropagation();
});
// A guild addon message from another player: "text" uses the first prefix the addon registered, "prefix|text" names one.
$('addonmsg').addEventListener('keydown', (ev) => {
  if (ev.key === 'Enter') {
    const v = $('addonmsg').value;
    if (v) {
      const bar = v.indexOf('|');
      const prefix = bar > 0 ? v.slice(0, bar) : ([...world.addonPrefixes][0] || 'PzlPeons');
      const text = bar > 0 ? v.slice(bar + 1) : v;
      world.receiveAddonMessage(prefix, text, 'GUILD', 'Guildmate');
      world.addChat(`> CHAT_MSG_ADDON ${prefix} from Guildmate: ${text}`, [0.6, 0.6, 0.6]);
    }
    $('addonmsg').value = ''; $('addonmsg').blur();
  } else if (ev.key === 'Escape') $('addonmsg').blur();
  ev.stopPropagation();
});
const compFn = addon.compartment && addon.compartment.click;
$('compartment').disabled = !compFn;
$('compartment').onclick = () => { if (compFn) world.lua(`if ${compFn} then ${compFn}("${addon.name}", "LeftButton") end`); };
$('compartment').onmouseenter = () => { const f = addon.compartment && addon.compartment.enter; if (f) world.lua(`if ${f} then ${f}("${addon.name}", Minimap) end`); };
$('compartment').onmouseleave = () => { const f = addon.compartment && addon.compartment.leave; if (f) world.lua(`if ${f} then ${f}("${addon.name}", Minimap) end`); };
$('inspect').onclick = () => {
  renderer.setInspect(!renderer.inspect); pinned = null;
  $('inspect').classList.toggle('on', renderer.inspect);
  if (renderer.inspect) activateTab('frame');
};
let paused = false;
$('pause').onclick = () => { paused = !paused; $('pause').classList.toggle('on', paused); $('pause').textContent = paused ? 'Resume' : 'Pause'; };
$('step').onclick = () => { world.advance(world.frameMs); };
for (const b of document.querySelectorAll('#tabs button')) b.onclick = () => activateTab(b.dataset.tab);
function activateTab(name) {
  for (const b of document.querySelectorAll('#tabs button')) b.classList.toggle('active', b.dataset.tab === name);
  for (const p of document.querySelectorAll('.tabpane')) p.classList.toggle('active', p.id === `pane-${name}`);
}

// ---------------------------------------------------------------- side panels
const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const t = (time) => `${time.toFixed(2)}s`;
const col = (c) => (c ? `rgb(${c.map((x) => Math.round(x * 255)).slice(0, 3).join(',')})` : '#fff');
function renderLogs() {
  const errs = world.errors;
  $('errcount').textContent = String(errs.length);
  $('errcount').classList.toggle('err', errs.length > 0);
  $('status').textContent = `${errs.length} error${errs.length === 1 ? '' : 's'}`;
  $('status').classList.toggle('err', errs.length > 0);
  $('pane-errors').innerHTML = `<div class="pane-actions"><button id="clearerr">Clear</button></div>${errs.length ? errs.slice().reverse().map((e) => `
    <div class="log-item err-item"><div class="meta">#${e.id} ×${e.count} · ${esc(e.label || '')} · ${t(e.time)}</div>
    <div class="msg">${esc(e.message)}</div>${e.stack ? `<details><summary class="meta">traceback</summary><pre>${esc(e.stack)}</pre></details>` : ''}</div>`).join('') : '<div class="empty">No Lua errors.</div>'}`;
  $('clearerr').onclick = () => { world.clearErrors(); dirty.logs = true; };
  const warns = world.warnings; const missing = world.getMissingGlobals(); const art = world.getMissingArt();
  $('warncount').textContent = String(warns.length + missing.length);
  $('pane-warnings').innerHTML = `${warns.map((w) => `<div class="log-item">${esc(w.message)}</div>`).join('') || '<div class="empty">No emulator warnings.</div>'}
    <h4>Nil reads of API-like globals</h4>${missing.map((m) => `<div class="log-item"><code>${esc(m.name)}</code> <span class="meta">×${m.count}</span></div>`).join('') || '<div class="empty">None.</div>'}
    <h4>Missing art (placeholders)</h4>${art.map((m) => `<div class="log-item"><code>${esc(m.key)}</code></div>`).join('') || '<div class="empty">None.</div>'}`;
}
function renderChat() {
  $('pane-chat').innerHTML = world.chat.map((m) => `<div class="log-item chat-item" style="color:${col(m.color)}">${esc(m.text)}</div>`).join('') || '<div class="empty">print() and DEFAULT_CHAT_FRAME output shows here.</div>';
  $('pane-chat').scrollTop = 1e9;
}
function renderSounds() {
  $('pane-sounds').innerHTML = world.sounds.slice().reverse().map((s) => `<div class="log-item"><b>${esc(s.kind)}</b> ${esc(s.id ?? '')} <span class="meta">${esc(s.channel || '')} · ${t(s.time)}</span></div>`).join('') || '<div class="empty">PlaySound / PlaySoundFile calls are logged here (nothing is played).</div>';
}
function showFrameInfo(f) {
  const d = renderer.describe(f);
  if (!d) { $('pane-frame').innerHTML = '<div class="empty">No frame under the cursor.</div>'; return; }
  const row = (k, v) => `<div>${k}</div><div>${v}</div>`;
  $('pane-frame').innerHTML = `<div class="kv">${row('name', `<b>${esc(d.name)}</b>`)}${row('type', d.type)}${row('rect', esc(d.rect))}${row('own', esc(d.own))}
    ${row('strata', d.strata)}${row('alpha', d.alpha)}${row('mouse', d.mouse)}${row('keyboard', d.keyboard)}${row('children', d.children)}
    ${row('points', d.points.map(esc).join('<br>') || '-')}${row('scripts', d.scripts.join(', ') || '-')}${row('regions', d.regions.map(esc).join('<br>') || '-')}</div>
    <p class="meta">${pinned ? 'Pinned (click empty space to unpin).' : 'Click a frame to pin it.'}</p>`;
}

// ---------------------------------------------------------------- main loop
let last = performance.now();
function frame(now) {
  // One client frame per animation frame with the real elapsed time (clamped), like the client's OnUpdate.
  const dt = Math.min(100, Math.max(0, now - last));
  last = now;
  try {
    if (!paused && dt > 0) world.step(dt / 1000);
    renderer.render();
  } catch (e) {
    // An emulator bug must not stop the page: report it like a Lua error and keep running.
    world.recordError({ message: `[emulator JS error] ${e && e.message}`, stack: e && e.stack ? String(e.stack) : '', label: 'emulator frame loop' });
    console.error(e);
  }
  if (dirty.logs) { dirty.logs = false; renderLogs(); }
  if (dirty.chat) { dirty.chat = false; renderChat(); }
  if (dirty.sounds) { dirty.sounds = false; renderSounds(); }
  requestAnimationFrame(frame);
}
requestAnimationFrame(frame);
