// The emulated client: one Lua VM + UI object tree + clock + input. DOM-free; the browser renderer and the
// headless test runner both drive this same object.

import { LuaVM, LuaFunction, ApiError } from '../lua/vm.js';
import { PRELUDE } from '../lua/prelude.js';
import { parseToc } from './toc.js';
import { Media } from './media.js';
import { approxTextWidth } from './text.js';
import { textFit } from './textfit.js';
import { ScriptObject, Region, LayeredRegion, Texture, MaskTexture, FontString, Font, STRATA, LAYERS, POINTS } from './regions.js';
import {
  Frame, Button, CheckButton, StatusBar, Slider, EditBox, Cooldown, ScrollFrame, ModelBase, PlayerModel, DressUpModel,
  CinematicModel, ModelScene, ModelSceneActor, GameTooltip,
} from './frames.js';
import { AnimationGroup, ANIMATION_CLASSES, opsToMatrix } from './animation.js';
import { installApi, POST_PRELUDE, GLOBAL_STRINGS } from './api.js';
import { applyTemplate } from './templates.js';
import { createFonts } from './fonts.js';

export const FRAME_TYPES = {
  frame: Frame, button: Button, checkbutton: CheckButton, statusbar: StatusBar, slider: Slider, editbox: EditBox,
  cooldown: Cooldown, scrollframe: ScrollFrame, model: ModelBase, playermodel: PlayerModel, dressupmodel: DressUpModel,
  cinematicmodel: CinematicModel, modelscene: ModelScene, gametooltip: GameTooltip,
};

const ALL_CLASSES = [
  ScriptObject, Region, LayeredRegion, Texture, MaskTexture, FontString, Font, Frame, Button, CheckButton, StatusBar, Slider,
  EditBox, Cooldown, ScrollFrame, ModelBase, PlayerModel, DressUpModel, CinematicModel, ModelScene, ModelSceneActor,
  GameTooltip, AnimationGroup, ...ANIMATION_CLASSES,
];

const SCREEN_UNITS_H = 768;

// Addon messages: the client's limits as documented (255 bytes of text, prefixes of up to 16 characters) and
// a throttle modelled as a token bucket (a burst of ADDON_BURST sends, refilled ADDON_REFILL per second;
// the real client's numbers are unverified, see docs/CLIENT_CHECKS.md). Enum.SendAddonMessageResult values.
export const ADDON_MESSAGE_MAX = 255;
export const ADDON_PREFIX_MAX = 16;
export const ADDON_BURST = 10;
export const ADDON_REFILL = 1;
export const SEND_RESULT = { Success: 0, InvalidPrefix: 1, InvalidMessage: 2, AddonMessageThrottle: 3, InvalidChatType: 4,
  NotInGroup: 5, TargetRequired: 6, InvalidChannel: 7, ChannelThrottle: 8, GeneralError: 9, NotInGuild: 10,
  AddOnMessageLockdown: 11, TargetOffline: 12 };
export const REGISTER_RESULT = { Success: 0, DuplicatePrefix: 1, InvalidPrefix: 2, MaxPrefixes: 3 };
const ADDON_CHAT_TYPES = new Set(['PARTY', 'RAID', 'INSTANCE_CHAT', 'GUILD', 'OFFICER', 'WHISPER', 'CHANNEL', 'SAY', 'YELL']);

export class World {
  /**
   * @param {object} opts
   *   fengari        Fengari module ({ lua, lauxlib, lualib, to_luastring })
   *   addon          { name, toc (text), files: { 'Core/Util.lua': source } }
   *   manifest       media manifest (see media.js)
   *   screen         { width, height } physical pixels (default 1920x1080)
   *   uiScale        UIParent scale (default 0.64 like a 1080p client with "UI scale" maxed down)
   *   store          { get(addonName) -> string|null, set(addonName, text) } SavedVariables persistence
   *   measureText    (str, size, family) -> width in the same units as size
   *   frameMs        fixed step for advance() (default 1000/60)
   *   onLog          (kind, payload) callback for errors/chat/sounds/warnings (optional)
   */
  constructor(opts) {
    this.opts = opts;
    this.fengari = opts.fengari;
    this.addon = opts.addon;
    this.toc = parseToc(opts.addon.toc || '');
    this.addonName = opts.addon.name;
    this.screen = { width: 1920, height: 1080, ...(opts.screen || {}) };
    this.uiScale = opts.uiScale || 0.64;
    this.store = opts.store || memoryStore();
    this.measureText = opts.measureText || approxTextWidth;
    this.frameMs = opts.frameMs || 1000 / 60;
    this.onLog = opts.onLog || null;
    this.listeners = new Map();
    this.time = opts.startTime ?? 1000; // GetTime() seconds; the client's clock does not start at 0
    this.realStart = Date.now();
    this.combat = false;
    // The world outside the UI (see "the world" below): who the player is, where, and the server clock.
    this.player = { guid: 'Player-0000-00000001', name: 'Peon', level: 60, ...(opts.player || {}) };
    this.instance = null;            // null (open world) | 'party' | 'raid' | 'pvp' | 'arena' | 'scenario'
    this.units = {};                 // other unit tokens the client would know: { boss1: { level } }
    this.serverClock = opts.serverTime ?? null;   // epoch seconds; null = the real clock
    this.killSeq = 0;
    this.errors = [];
    this.warnings = [];
    this.chat = [];
    this.sounds = [];
    this.nilGlobals = new Map();
    this.cursor = { x: 0, y: 0 };
    this.modifiers = { shift: false, ctrl: false, alt: false, meta: false };
    this.loadCount = 0;
    // Addon messages (C_ChatInfo): this player's name, whether GUILD sends are accepted, the peers (other
    // worlds in the same guild) and the inbox of messages waiting for the next frame. These outlive a /reload,
    // like the player and the guild do; the registered prefixes and the throttle bucket do not (resetState).
    this.playerName = opts.playerName || this.player.name;
    this.player.name = this.playerName;
    this.realmName = opts.realmName || 'Emulator';
    this.inGuild = opts.inGuild !== false;
    this.wowFriends = (opts.wowFriends || []).map((friend) => ({ ...friend }));
    this.regionalNames = opts.regionalNames === true;
    this.chatLockdown = false;
    this.peers = new Set();
    this.addonInbox = [];
    this.addonLog = [];
    this.boot(false);
  }

  // ---------------------------------------------------------------- events for the renderer / page
  on(ev, fn) { if (!this.listeners.has(ev)) this.listeners.set(ev, new Set()); this.listeners.get(ev).add(fn); return () => this.listeners.get(ev).delete(fn); }
  emit(ev, payload) { const s = this.listeners.get(ev); if (s) for (const fn of [...s]) fn(payload); if (this.onLog) this.onLog(ev, payload); }

  // ---------------------------------------------------------------- boot / reload
  resetState() {
    this.menuModifiers = new Map();
    this.nextId = 1;
    this.geomGen = 1;
    this.visGen = 1;
    this.frames = [];
    this.fonts = new Map();
    this.eventMap = new Map();
    this.timers = [];
    this.timerSeq = 0;
    this.updateFrames = new Set();
    this.sizeFrames = new Map();
    this.playingGroups = new Set();
    this.animEffects = new Map();
    this.pendingModelLoaded = new Set();
    this.mouseFocus = null;
    this.mouseDownFrames = new Map();
    this.buttonsDown = new Set();
    this.dragState = null;
    this.moving = null;
    this.sizing = null;
    this.sliderDrag = null;
    this.focusedEditBox = null;
    this.warned = new Set();
    this.classMetas = new Map();
    this.loggedIn = false;
    this.pendingReload = false;
    this.cooldownsDone = new WeakSet();
    this.addonPrefixes = new Set();
    this.addonTokens = ADDON_BURST;
  }

  boot(reloading) {
    this.resetState();
    this.loadCount++;
    this.media = new Media(this.opts.manifest, this.addonName);
    this.vm = new LuaVM(this.fengari, {
      onError: (e) => this.recordError(e),
      onNativeError: (e) => this.emit('nativeError', e),
    });
    // Root frames
    this.UIParent = new Frame(this, 'UIParent', null);
    this.UIParent.scale = this.uiScale;
    this.UIParent.layoutOverride = () => this.screenRect();
    this.WorldFrame = new Frame(this, 'WorldFrame', null);
    this.WorldFrame.layoutOverride = () => this.screenRect();
    this.WorldFrame.strataExplicit = 'WORLD';
    const emuHelpers = installApi(this);
    this.vm.setGlobal('UIParent', this.UIParent);
    this.vm.setGlobal('WorldFrame', this.WorldFrame);
    createFonts(this);
    // Prelude: Lua-side compat + helpers. Not rewritten (it may use 5.3 features internally).
    const hooks = this.vm.run(PRELUDE, '=[emulator prelude]', [emuHelpers], { rewrite: false }) || [];
    this.hooks = { runSlash: hooks[0], closeSpecial: hooks[1], serialize: hooks[2] };
    this.vm.run(POST_PRELUDE, '=[emulator FrameXML]', [], { rewrite: false });
    this.emit('reset');
    this.loadAddon(reloading);
  }

  loadAddon(reloading) {
    const addonName = this.addonName;
    // Use a Lua-side holder so every file receives the same table.
    this.vm.run('local t = {} __EMU_NS = t', '=[ns]', [], { rewrite: false });
    const files = this.toc.files;
    for (const file of files) {
      if (!/\.lua$/i.test(file)) {
        this.warnOnce(`file:${file}`, `TOC file '${file}' is not Lua; XML and other files are not supported by the emulator (skipped)`);
        continue;
      }
      const src = this.addon.files[file];
      if (src === undefined) {
        this.recordError({ message: `Couldn't open Interface/AddOns/${addonName}/${file} (listed in the TOC but missing)`, stack: '', label: 'loading addon' });
        continue;
      }
      const r = this.vm.load(src, `@Interface/AddOns/${addonName}/${file}`);
      if (r.error) { this.recordError({ message: r.error, stack: '', label: `loading ${file}` }); continue; }
      this.callWithNs(r.fn, addonName, file);
      this.vm.release(r.fn);
    }
    this.vm.run('__EMU_NS = nil', '=[ns]', [], { rewrite: false });
    // SavedVariables are applied after the addon's files ran and before ADDON_LOADED, only if saved data exists.
    const saved = this.store.get(addonName);
    if (saved) this.vm.run(saved, `=[SavedVariables ${addonName}]`, []);
    this.addonLoaded = true;
    this.fireEvent('ADDON_LOADED', addonName);
    this.loggedIn = true;
    this.fireEvent('PLAYER_LOGIN');
    this.fireEvent('PLAYER_ENTERING_WORLD', !reloading, !!reloading);
    this.checkSizeChanged();
  }

  callWithNs(fn, addonName, file) {
    // Call chunk(addonName, ns) where ns is the shared Lua table stored in __EMU_NS.
    const { lua } = this.vm; const L = this.vm.L;
    const top = lua.lua_gettop(L);
    lua.lua_rawgeti(L, this.vm.REG, this.vm.tracebackRef);
    lua.lua_rawgeti(L, this.vm.REG, fn.ref);
    lua.lua_pushstring(L, this.vm.ls(addonName));
    lua.lua_getglobal(L, this.vm.ls('__EMU_NS'));
    const status = lua.lua_pcall(L, 2, 0, top + 1);
    if (status !== lua.LUA_OK) {
      const full = lua.lua_tojsstring(L, -1) || '(non-string error)';
      const cut = full.indexOf('\nstack traceback:');
      this.recordError({ message: cut >= 0 ? full.slice(0, cut) : full, stack: cut >= 0 ? full.slice(cut + 1) : '', label: `running ${file}` });
    }
    lua.lua_settop(L, top);
  }

  /** /reload: PLAYER_LOGOUT, write SavedVariables, rebuild the whole UI with a fresh Lua state. */
  reload() {
    this.logout();
    this.boot(true);
  }

  logout() {
    this.fireEvent('PLAYER_LOGOUT');
    this.saveVariables();
  }

  saveVariables() {
    if (!this.hooks.serialize) return null;
    const names = this.toc.savedVariables.concat(this.toc.savedVariablesPerCharacter);
    const out = this.vm.call(this.hooks.serialize, [names], 'SavedVariables serializer');
    const text = out ? out[0] : null;
    if (text !== null && text !== undefined) this.store.set(this.addonName, text);
    return text;
  }

  // ---------------------------------------------------------------- Lua object binding
  classMeta(cls) {
    let ref = this.classMetas.get(cls);
    if (ref !== undefined) return ref;
    const names = new Set();
    for (let p = cls.prototype; p && p !== Object.prototype; p = Object.getPrototypeOf(p)) {
      for (const k of Object.getOwnPropertyNames(p)) {
        if (/^[A-Z]/.test(k) && typeof p[k] === 'function') names.add(k);
      }
    }
    const vm = this.vm; const { lua } = vm; const L = vm.L;
    const methodsRef = vm.makeMethodTable(cls.luaType, [...names], (self) => (self instanceof cls ? self : null));
    // Lua-implemented methods (vararg formatting)
    const extras = [];
    if (names.has('SetText')) extras.push('M.SetFormattedText = function(self, fmt, ...) return self:SetText(string.format(fmt, ...)) end');
    if (cls.permissive) extras.push(`setmetatable(M, { __index = function(_, k)
      if type(k) == "string" and k:match("^[A-Z]") then
        emuPermissive("${cls.luaType}", k)
        return function() end
      end
    end })`);
    if (extras.length) {
      const r = vm.load(`local M, emuPermissive = ...\n${extras.join('\n')}`, `=[methods ${cls.luaType}]`, { rewrite: false });
      vm.call(r.fn, [{ _luaRef: methodsRef }, (type, k) => this.warnOnce(`perm:${type}:${k}`, `${type}:${k}() is not emulated; called as a no-op`)], 'method setup');
      vm.release(r.fn);
    }
    // metatable { __index = methods, __tostring }
    lua.lua_createtable(L, 0, 2);
    lua.lua_rawgeti(L, vm.REG, methodsRef);
    lua.lua_setfield(L, -2, vm.ls('__index'));
    ref = vm.lauxlib.luaL_ref(L, vm.REG);
    this.classMetas.set(cls, ref);
    return ref;
  }
  bindLua(obj) { this.vm.bindObject(obj, this.classMeta(obj.constructor)); }

  /** Copy the functions of a JS mixin { name: (self, ...args) => ... } into a bound object's Lua table. */
  mixinFunctions(obj, fns) {
    for (const [k, fn] of Object.entries(fns)) this.vm.setField(obj, k, (...args) => fn(...args));
  }

  // ---------------------------------------------------------------- frames
  createFrame(type, name, parent, templates, id) {
    const T = String(type || 'Frame');
    let cls = FRAME_TYPES[T.toLowerCase()];
    if (!cls) {
      this.warnOnce(`ftype:${T}`, `CreateFrame("${T}") is not a supported frame type; created a plain Frame instead`);
      cls = Frame;
    }
    let p = parent;
    if (typeof p === 'string') p = this.vm.getGlobal(p);
    if (p !== undefined && p !== null && !(p instanceof Frame)) throw new ApiError('CreateFrame(): parent must be a frame or nil');
    const nm = this.resolveName(name, p);
    const f = new cls(this, nm, p || null);
    if (nm) this.vm.setGlobal(nm, f);
    if (templates) for (const t of String(templates).split(',').map((s) => s.trim()).filter(Boolean)) applyTemplate(this, f, t);
    if (typeof id === 'number') f.frameId = id;
    return f;
  }

  resolveName(name, parent) {
    if (name === undefined || name === null || name === '') return null;
    let n = String(name);
    if (n.includes('$parent') || n.includes('$Parent')) n = n.replace(/\$[pP]arent/g, parent && parent.name ? parent.name : '');
    return n;
  }

  registerFrame(f) { this.frames.push(f); }
  /** Named regions become globals, like the client. */
  nameGlobal(obj) { if (obj.name) this.vm.setGlobal(obj.name, obj); return obj; }

  fontObject(name) {
    if (name instanceof Font) return name;
    return this.fonts.get(String(name)) || null;
  }

  atlasInfo() { return null; }

  queueModelLoaded(obj) { this.pendingModelLoaded.add(obj); }

  screenRect() { return { l: 0, b: 0, w: this.screenUnitsWidth(), h: SCREEN_UNITS_H }; }
  screenUnitsWidth() { return SCREEN_UNITS_H * this.screen.width / this.screen.height; }

  clampRect(r, frame) {
    const s = frame.effectiveScale();
    const [il, ir, it, ib] = frame.clampInsets || [0, 0, 0, 0];
    const W = this.screenUnitsWidth(); const H = SCREEN_UNITS_H;
    let { l, b } = r;
    const minL = -il * s; const maxR = W - ir * s;
    const minB = -ib * s; const maxT = H - it * s;
    if (l + r.w > maxR + 1e-9) l = maxR - r.w;
    if (l < minL) l = minL;
    if (b + r.h > maxT + 1e-9) b = maxT - r.h;
    if (b < minB) b = minB;
    return { l, b, w: r.w, h: r.h };
  }

  maxLevelInStrata(strata, except) {
    let m = 0;
    for (const f of this.frames) {
      if (f === except || f.isDescendantOf(except)) continue;
      if (f.getStrata() === strata) m = Math.max(m, f.getLevel());
    }
    return m;
  }

  createAnimationGroup(owner, name) { return new AnimationGroup(this, owner, this.resolveName(name, owner)); }

  // ---------------------------------------------------------------- scripts & errors
  invoke(fn, args, label) {
    if (fn instanceof LuaFunction) return this.vm.call(fn, args, label);
    if (typeof fn === 'function') {
      try { return [fn(...args)]; } catch (e) {
        this.recordError({ message: e instanceof ApiError ? e.message : `[emulator JS error] ${e && e.message}`, stack: e && e.stack ? String(e.stack) : '', label });
      }
    }
    return undefined;
  }

  onScriptChanged(obj, name) {
    if (name === 'OnUpdate' && obj instanceof Frame) {
      if (obj.hasScript('OnUpdate')) this.updateFrames.add(obj); else this.updateFrames.delete(obj);
    }
    if (name === 'OnSizeChanged' && obj instanceof Frame) {
      if (obj.hasScript('OnSizeChanged')) { if (!this.sizeFrames.has(obj)) this.sizeFrames.set(obj, sizeKey(obj)); } else this.sizeFrames.delete(obj);
    }
  }

  recordError(e) {
    const message = String(e.message || e);
    const existing = this.errors.find((x) => x.message === message);
    if (existing) { existing.count++; existing.time = this.time; existing.label = e.label || existing.label; this.emit('error', existing); return; }
    const rec = { message, stack: e.stack || '', label: e.label || '', count: 1, time: this.time, id: this.errors.length + 1 };
    this.errors.push(rec);
    this.emit('error', rec);
  }
  warnOnce(key, message) {
    if (this.warned.has(key)) return;
    this.warned.add(key);
    const w = { message, time: this.time };
    this.warnings.push(w);
    this.emit('warning', w);
  }
  addChat(text, color) { const m = { text: String(text), color: color || null, time: this.time }; this.chat.push(m); if (this.chat.length > 500) this.chat.shift(); this.emit('chat', m); }
  addSound(entry) { const s = { ...entry, time: this.time }; this.sounds.push(s); if (this.sounds.length > 200) this.sounds.shift(); this.emit('sound', s); }

  // ---------------------------------------------------------------- events
  registerEvent(f, ev) { if (!this.eventMap.has(ev)) this.eventMap.set(ev, new Set()); this.eventMap.get(ev).add(f); }
  unregisterEvent(f, ev) { const s = this.eventMap.get(ev); if (s) s.delete(f); }
  fireEvent(ev, ...args) {
    const set = this.eventMap.get(ev);
    if (set) {
      for (const f of [...set]) {
        if (!f.events.has(ev)) continue;
        const units = f.unitFilters.get(ev);
        if (units && units.length && !units.includes(args[0])) continue;
        f.fire('OnEvent', ev, ...args);
      }
    }
    this.afterExternalCall();
  }

  afterExternalCall() {
    if (this.pendingReload) { this.pendingReload = false; this.reload(); }
  }

  // ---------------------------------------------------------------- time
  advance(ms) {
    let rem = ms;
    while (rem > 1e-9) {
      const dt = Math.min(rem, this.frameMs);
      this.step(dt / 1000);
      rem -= dt;
    }
  }

  step(dt) {
    this.time += dt;
    this.addonTokens = Math.min(ADDON_BURST, this.addonTokens + ADDON_REFILL * dt);
    this.deliverAddonMessages();
    this.runTimers();
    if (this.pendingModelLoaded.size) {
      const list = [...this.pendingModelLoaded]; this.pendingModelLoaded.clear();
      for (const m of list) m.fire('OnModelLoaded');
    }
    this.updateMovingSizing();
    this.updateMouseFocus();
    for (const f of [...this.updateFrames]) {
      if (f.isVisible() && this.updateFrames.has(f)) f.fire('OnUpdate', dt);
    }
    for (const g of [...this.playingGroups]) g.advance(dt);
    this.computeAnimEffects();
    this.checkCooldowns();
    this.checkSizeChanged();
    this.afterExternalCall();
  }

  addTimer(seconds, cb, { iterations = 1, ticker = false } = {}) {
    if (!(cb instanceof LuaFunction) && typeof cb !== 'function') throw new ApiError('C_Timer: callback must be a function');
    const s = Math.max(0, typeof seconds === 'number' ? seconds : 0);
    const entry = { due: this.time + s, interval: s, cb, seq: this.timerSeq++, remaining: iterations, ticker, cancelled: false, handle: null };
    this.timers.push(entry);
    return entry;
  }
  runTimers() {
    const startSeq = this.timerSeq;
    const due = this.timers.filter((t) => !t.cancelled && t.due <= this.time + 1e-9 && t.seq < startSeq).sort((a, b) => a.due - b.due || a.seq - b.seq);
    for (const t of due) {
      if (t.cancelled) continue;
      const args = t.handle ? [t.handle] : [];
      this.invoke(t.cb, args, t.ticker ? 'C_Timer ticker callback' : 'C_Timer callback');
      if (t.ticker && !t.cancelled && (t.remaining === undefined || t.remaining === null || --t.remaining > 0)) {
        t.due += Math.max(t.interval, 0.001);
        if (t.due < this.time) t.due = this.time + t.interval;
        t.seq = this.timerSeq++;
      } else {
        t.cancelled = true;
      }
    }
    this.timers = this.timers.filter((t) => !t.cancelled);
  }

  computeAnimEffects() {
    const effects = new Map();
    for (const g of this.playingGroups) g.collectEffects(effects);
    for (const e of effects.values()) e.matrix = e.ops.length ? opsToMatrix(e.ops) : null;
    this.animEffects = effects;
  }

  checkCooldowns() {
    for (const f of this.frames) {
      if (f instanceof Cooldown && f.duration > 0 && !f.done && this.time >= f.start + f.duration) {
        f.done = true;
        f.fire('OnCooldownDone');
      }
    }
  }

  checkSizeChanged() {
    for (const [f, prev] of this.sizeFrames) {
      const k = sizeKey(f);
      if (k !== prev) {
        this.sizeFrames.set(f, k);
        f.fire('OnSizeChanged', f.GetWidth(), f.GetHeight());
      }
    }
  }

  // ---------------------------------------------------------------- visibility
  propagateVisibility(frame, shown) {
    const visit = (f) => {
      if (shown) {
        f.fire('OnShow');
        if (f instanceof EditBox && f.autoFocus && f.isVisible()) this.setEditFocus(f);
      } else {
        f.fire('OnHide');
        this.onFrameHidden(f);
      }
      for (const c of f.children.slice()) if (c.shown) visit(c);
    };
    visit(frame);
  }
  onFrameHidden(f) {
    if (this.moving && this.moving.frame === f) this.moving = null;
    if (this.sizing && this.sizing.frame === f) this.sizing = null;
    if (this.focusedEditBox === f) this.setEditFocus(null);
    for (const t of this.frames) if (t instanceof GameTooltip && t.owner === f && t.shown) t.Hide();
  }

  // ---------------------------------------------------------------- mouse
  /** Convert UIParent coordinates to screen units. */
  fromUI(x, y) { const s = this.UIParent.effectiveScale(); return [x * s, y * s]; }
  toUI(x, y) { const s = this.UIParent.effectiveScale(); return [x / s, y / s]; }

  setCursorScreen(x, y) {
    this.cursor = { x, y };
    this.updateMovingSizing();
    if (this.sliderDrag) this.sliderDrag.valueFromCursor(x, y);
    const d = this.dragState;
    if (d && !d.started) {
      const dist = Math.hypot(x - d.x, y - d.y);
      if (dist >= 3) {
        d.started = true;
        d.frame.fire('OnDragStart', d.button);
      }
    }
    this.updateMouseFocus();
  }

  mouseMove(x, y) { const [sx, sy] = this.fromUI(x, y); this.setCursorScreen(sx, sy); this.afterExternalCall(); }

  mouseDown(x, y, button = 'LeftButton') {
    if (x !== undefined) { const [sx, sy] = this.fromUI(x, y); this.cursor = { x: sx, y: sy }; this.updateMouseFocus(); }
    this.buttonsDown.add(button);
    // The client's GLOBAL_MOUSE_DOWN / GLOBAL_MOUSE_UP (SystemDocumentation) fire for every press, whatever frame takes it.
    // Their order against the frame's own OnMouseDown is unverified; the emulator fires them first.
    this.fireEvent('GLOBAL_MOUSE_DOWN', button);
    const f = this.hitTest();
    this.mouseDownFrames.set(button, f);
    if (!f) { this.setEditFocus(null); this.afterExternalCall(); return null; }
    for (let p = f; p; p = p.parent) if (p.toplevel) { p.Raise(); break; }
    if (f instanceof EditBox) { if (f.enabled) this.setEditFocus(f); } else if (this.focusedEditBox) this.setEditFocus(null);
    const isButton = f instanceof Button;
    const enabled = !isButton || f.enabled;
    if (isButton && enabled && !f.stateLocked) { f.buttonState = 'PUSHED'; f.updateTextFont(); }
    if (enabled) f.fire('OnMouseDown', button);
    if (isButton && enabled && f.wantsClick(button, true)) f.doClick(button, true);
    if (f instanceof Slider && f.enabled && button === 'LeftButton') { this.sliderDrag = f; f.valueFromCursor(this.cursor.x, this.cursor.y); }
    if (enabled && (f.dragButtons.has(button.replace(/(Up|Down)$/, '')) || f.dragButtons.has('Any'))) {
      this.dragState = { frame: f, button, x: this.cursor.x, y: this.cursor.y, started: false };
    }
    this.afterExternalCall();
    return f;
  }

  mouseUp(x, y, button = 'LeftButton') {
    if (x !== undefined) { const [sx, sy] = this.fromUI(x, y); this.setCursorScreen(sx, sy); }
    this.buttonsDown.delete(button);
    this.fireEvent('GLOBAL_MOUSE_UP', button);
    const f = this.mouseDownFrames.get(button);
    this.mouseDownFrames.delete(button);
    if (this.sliderDrag && button === 'LeftButton') this.sliderDrag = null;
    const drag = this.dragState && this.dragState.button === button ? this.dragState : null;
    if (drag) this.dragState = null;
    if (f) {
      const isButton = f instanceof Button;
      const enabled = !isButton || f.enabled;
      if (isButton && !f.stateLocked) { f.buttonState = 'NORMAL'; f.updateTextFont(); }
      if (enabled) f.fire('OnMouseUp', button);
      if (drag && drag.started) {
        f.fire('OnDragStop');
        const target = this.mouseFocus;
        if (target && target !== f) target.fire('OnReceiveDrag');
      } else if (isButton && enabled && this.mouseFocus === f && f.wantsClick(button, false)) {
        f.doClick(button, false);
      }
    }
    this.afterExternalCall();
    return f;
  }

  click(x, y, button = 'LeftButton') { this.mouseMove(x, y); this.mouseDown(x, y, button); return this.mouseUp(x, y, button); }

  mouseWheel(delta) {
    const f = this.hitTest((fr) => fr.mouseWheelEnabled);
    if (f) f.fire('OnMouseWheel', delta);
    this.afterExternalCall();
    return f;
  }

  /** Top-most visible, mouse-enabled frame under the cursor (or matching `pred`). */
  hitTest(pred) {
    const { x, y } = this.cursor;
    let best = null; let bestKey = null;
    for (const f of this.frames) {
      if (pred ? !pred(f) : !f.mouseEnabled) continue;
      if (!f.isVisible()) continue;
      const r = f.rect(); if (!r) continue;
      const s = f.effectiveScale();
      const [il, ir, it, ib] = f.hitInsets;
      if (x < r.l + il * s || x > r.l + r.w - ir * s || y < r.b + ib * s || y > r.b + r.h - it * s) continue;
      if (!this.insideClipAncestors(f, x, y)) continue;
      const key = [STRATA.indexOf(f.getStrata()), f.getLevel(), f.id];
      if (!best || cmpKey(key, bestKey) > 0) { best = f; bestKey = key; }
    }
    return best;
  }
  insideClipAncestors(f, x, y) {
    for (let p = f.parent; p; p = p.parent) {
      if (!p.clipsChildren) continue;
      const r = p.rect(); if (!r) continue;
      if (x < r.l || x > r.l + r.w || y < r.b || y > r.b + r.h) return false;
    }
    return true;
  }

  updateMouseFocus() {
    let f = this.hitTest();
    if (f instanceof Button && !f.enabled && !f.motionWhileDisabled) {
      // Disabled buttons still capture the mouse but don't run motion scripts.
    }
    if (f === this.mouseFocus) return;
    const old = this.mouseFocus;
    this.mouseFocus = f;
    const motionOk = (fr) => !(fr instanceof Button) || fr.enabled || fr.motionWhileDisabled;
    if (old) { if (motionOk(old)) old.fire('OnLeave', true); if (old instanceof Button) old.updateTextFont(); }
    if (f) { if (motionOk(f)) f.fire('OnEnter', true); if (f instanceof Button) f.updateTextFont(); }
  }

  // ---------------------------------------------------------------- moving / sizing
  startMoving(f) {
    const r = f.rect(); if (!r) return;
    this.sizing = null;
    this.moving = { frame: f, dx: this.cursor.x - r.l, dy: this.cursor.y - r.b };
    f.userPlaced = true;
  }
  startSizing(f, point) {
    const r = f.rect(); if (!r) return;
    this.moving = null;
    this.sizing = { frame: f, point, start: { ...r }, cx: this.cursor.x, cy: this.cursor.y };
    f.userPlaced = true;
  }
  updateMovingSizing() {
    const c = this.cursor;
    if (this.moving) {
      const { frame: f, dx, dy } = this.moving;
      const s = f.effectiveScale();
      const r = f.rect(); if (!r) return;
      let l = c.x - dx; let b = c.y - dy;
      if (f.clampedToScreen) ({ l, b } = this.clampRect({ l, b, w: r.w, h: r.h }, f));
      f.points = [{ point: 'BOTTOMLEFT', rel: null, relPoint: 'BOTTOMLEFT', x: l / s, y: b / s }];
      this.geomGen++;
    }
    if (this.sizing) {
      const { frame: f, point, start, cx, cy } = this.sizing;
      const s = f.effectiveScale();
      const dx = c.x - cx; const dy = c.y - cy;
      let { l, b, w, h } = start;
      const P = point;
      if (P.includes('RIGHT')) w = start.w + dx;
      if (P.includes('LEFT')) { w = start.w - dx; }
      if (P.includes('TOP')) h = start.h + dy;
      if (P.includes('BOTTOM')) { h = start.h - dy; }
      const [minW, minH, maxW, maxH] = f.resizeBounds;
      w = Math.max(minW * s, w); h = Math.max(minH * s, h);
      if (maxW > 0) w = Math.min(maxW * s, w);
      if (maxH > 0) h = Math.min(maxH * s, h);
      if (P.includes('LEFT')) l = start.l + start.w - w;
      if (P.includes('BOTTOM')) b = start.b + start.h - h;
      f.width = w / s; f.height = h / s;
      f.points = [{ point: 'BOTTOMLEFT', rel: null, relPoint: 'BOTTOMLEFT', x: l / s, y: b / s }];
      this.geomGen++;
    }
  }
  stopMovingOrSizing(f) {
    if ((this.moving && this.moving.frame === f) || (this.sizing && this.sizing.frame === f)) {
      this.moving = null; this.sizing = null;
      // Re-anchor like the client: one point picked by which third of the screen the frame's center is in.
      const r = f.rect(); if (!r) return;
      const s = f.effectiveScale();
      const W = this.screenUnitsWidth(); const H = SCREEN_UNITS_H;
      const cx = r.l + r.w / 2; const cy = r.b + r.h / 2;
      const hx = cx < W / 3 ? 'LEFT' : cx > 2 * W / 3 ? 'RIGHT' : '';
      const vy = cy < H / 3 ? 'BOTTOM' : cy > 2 * H / 3 ? 'TOP' : '';
      const P = (vy + hx) || 'CENTER';
      const [fx, fy] = POINTS[P];
      f.points = [{ point: P, rel: null, relPoint: P, x: (r.l + fx * r.w - fx * W) / s, y: (r.b + fy * r.h - fy * H) / s }];
      this.geomGen++;
    }
  }

  // ---------------------------------------------------------------- keyboard
  setModifiers(m) { Object.assign(this.modifiers, m); }

  keyDown(key) {
    const K = normalizeKey(key);
    if (this.focusedEditBox) { this.editKey(this.focusedEditBox, K); this.afterExternalCall(); return 'editbox'; }
    let consumed = null;
    const frames = this.frames.filter((f) => f.keyboardEnabled && f.isVisible())
      .sort((a, b) => cmpKey([STRATA.indexOf(b.getStrata()), b.getLevel(), b.id], [STRATA.indexOf(a.getStrata()), a.getLevel(), a.id]));
    for (const f of frames) {
      f.fire('OnKeyDown', K);
      if (!f.propagateKeyboard) { consumed = f; break; }
    }
    let result = consumed ? consumed.debugName() : null;
    if (!consumed && K === 'ESCAPE') {
      const out = this.hooks.closeSpecial ? this.vm.call(this.hooks.closeSpecial, [], 'CloseSpecialWindows') : null;
      if (out && out[0]) result = 'CloseSpecialWindows';
      else { this.addChat('(Escape: the Game Menu would open here)', [0.6, 0.6, 0.6]); result = 'GameMenu'; }
    }
    this.afterExternalCall();
    return result;
  }
  keyUp(key) {
    const K = normalizeKey(key);
    for (const f of this.frames.filter((fr) => fr.keyboardEnabled && fr.isVisible())) { f.fire('OnKeyUp', K); if (!f.propagateKeyboard) break; }
    this.afterExternalCall();
  }
  typeText(str) {
    for (const ch of String(str)) {
      const eb = this.focusedEditBox;
      if (eb) {
        if (ch === '\n') { this.editKey(eb, 'ENTER'); continue; }
        if (eb.numeric && !/[0-9]/.test(ch)) continue;
        if (eb.maxLetters > 0 && [...eb.text].length >= eb.maxLetters) continue;
        eb.setTextInternal(eb.text + ch, true);
        eb.fire('OnChar', ch);
      } else {
        for (const f of this.frames.filter((fr) => fr.keyboardEnabled && fr.isVisible())) { f.fire('OnChar', ch); if (!f.propagateKeyboard) break; }
      }
    }
    this.afterExternalCall();
  }
  editKey(eb, K) {
    switch (K) {
      case 'ENTER': if (eb.hasScript('OnEnterPressed')) eb.fire('OnEnterPressed'); else if (eb.multiLine) eb.setTextInternal(`${eb.text}\n`, true); break;
      case 'ESCAPE': if (eb.hasScript('OnEscapePressed')) eb.fire('OnEscapePressed'); else eb.ClearFocus(); break;
      case 'BACKSPACE': if (eb.text) eb.setTextInternal([...eb.text].slice(0, -1).join(''), true); break;
      case 'TAB': eb.fire('OnTabPressed'); break;
      case 'SPACE': eb.setTextInternal(`${eb.text} `, true); eb.fire('OnChar', ' '); eb.fire('OnSpacePressed'); break;
      case 'UP': case 'DOWN': case 'LEFT': case 'RIGHT': eb.fire('OnArrowPressed', K); break;
      default: if (K.length === 1) { this.typeText(K.toLowerCase()); } break;
    }
  }
  setEditFocus(eb) {
    const old = this.focusedEditBox;
    if (old === eb) return;
    this.focusedEditBox = eb;
    if (old) old.fire('OnEditFocusLost');
    if (eb) eb.fire('OnEditFocusGained');
  }

  // ---------------------------------------------------------------- display
  setUIScale(s) {
    if (!(s > 0)) return;
    this.uiScale = s;
    this.UIParent.scale = s;
    this.geomGen++;
    this.fireEvent('UI_SCALE_CHANGED');
  }
  setScreenSize(width, height) {
    this.screen = { width, height };
    this.geomGen++;
    this.fireEvent('DISPLAY_SIZE_CHANGED');
  }

  // ---------------------------------------------------------------- addon messages (C_ChatInfo)
  // Two worlds linked with link() are guildmates: a GUILD send reaches every peer and comes back to the sender
  // (the client echoes a player's own guild addon messages), a WHISPER reaches the peer whose player name
  // matches `target` and is not echoed. Delivery happens on the receiver's next frame, never inside the
  // sender's Lua call. receiveAddonMessage() injects a raw message (any size, any prefix) for QA.
  link(other) {
    if (!other || other === this) return;
    this.peers.add(other);
    other.peers.add(this);
  }
  unlink(other) {
    this.peers.delete(other);
    if (other) other.peers.delete(this);
  }
  setWowFriends(friends) {
    this.wowFriends = friends.map((friend) => ({ ...friend }));
    this.fireEvent('FRIENDLIST_UPDATE');
  }
  playerMenu(context, tag = 'MENU_UNIT_PLAYER') {
    const items = [];
    const modifier = this.menuModifiers.get(tag);
    if (modifier) {
      const root = { CreateButton: (_self, text, callback) => { items.push({ text, click: () => this.invoke(callback, [], text) }); } };
      this.invoke(modifier, [null, root, context], tag);
    }
    return items;
  }
  registerAddonPrefix(prefix) {
    if (typeof prefix !== 'string' || !prefix || prefix.length > ADDON_PREFIX_MAX) return REGISTER_RESULT.InvalidPrefix;
    if (this.addonPrefixes.has(prefix)) return REGISTER_RESULT.DuplicatePrefix;
    this.addonPrefixes.add(prefix);
    return REGISTER_RESULT.Success;
  }
  sendAddonMessage(prefix, text, chatType, target) {
    const log = (result) => { this.addonLog.push({ prefix, text, chatType, target, result, time: this.time }); if (this.addonLog.length > 200) this.addonLog.shift(); return result; };
    if (typeof prefix !== 'string' || !this.addonPrefixes.has(prefix)) return log(SEND_RESULT.InvalidPrefix);
    if (typeof text !== 'string' || text.length === 0 || text.length > ADDON_MESSAGE_MAX) return log(SEND_RESULT.InvalidMessage);
    const type = chatType === undefined || chatType === null ? 'PARTY' : String(chatType).toUpperCase();
    if (!ADDON_CHAT_TYPES.has(type)) return log(SEND_RESULT.InvalidChatType);
    if (this.chatLockdown) return log(SEND_RESULT.AddOnMessageLockdown);
    if (type === 'WHISPER' && (typeof target !== 'string' || !target)) return log(SEND_RESULT.TargetRequired);
    if (type === 'GUILD' && !this.inGuild) return log(SEND_RESULT.NotInGuild);
    if (type === 'PARTY' || type === 'RAID' || type === 'INSTANCE_CHAT') return log(SEND_RESULT.NotInGroup);
    if (this.addonTokens < 1) return log(SEND_RESULT.AddonMessageThrottle);
    this.addonTokens -= 1;
    const sender = this.playerName;
    if (type === 'GUILD' || type === 'OFFICER') {
      this.addonInbox.push({ prefix, text, channel: type, sender, target: '' });
      for (const p of this.peers) if (p.inGuild) p.addonInbox.push({ prefix, text, channel: type, sender, target: '' });
    } else if (type === 'WHISPER') {
      const realm = (p) => p.realmName.replace(/[\s-]/g, '');
      const qualify = (name, p) => (p.regionalNames ? name.replace(/ +/g, '-') : (name.includes('-') ? name : `${name}-${realm(p)}`)).toLowerCase();
      const peer = [...this.peers].find((p) => qualify(p.playerName, p) === qualify(target, this));
      if (!peer) return log(SEND_RESULT.TargetOffline);
      const from = realm(this) === realm(peer) ? sender : `${sender}-${realm(this)}`;
      peer.addonInbox.push({ prefix, text, channel: 'WHISPER', sender: from, target: peer.playerName });
    } else {
      for (const p of this.peers) p.addonInbox.push({ prefix, text, channel: type, sender, target: '' });
    }
    this.emit('addonMessage', { prefix, text, chatType: type, target, sender });
    return log(SEND_RESULT.Success);
  }
  /** Queues an incoming CHAT_MSG_ADDON for the next frame, as if another client had sent it (no size or prefix checks). */
  receiveAddonMessage(prefix, text, channel = 'GUILD', sender = 'Guildmate') {
    this.addonInbox.push({ prefix, text, channel, sender, target: channel === 'WHISPER' ? this.playerName : '' });
  }
  deliverAddonMessages() {
    if (!this.addonInbox.length || !this.loggedIn) return;
    const list = this.addonInbox.splice(0, this.addonInbox.length);
    for (const m of list) {
      // The client only fires the event for prefixes this session registered.
      if (!this.addonPrefixes.has(m.prefix)) continue;
      this.fireEvent('CHAT_MSG_ADDON', m.prefix, m.text, m.channel, m.sender, m.target, 0, 0, '', 0);
    }
  }

  // ---------------------------------------------------------------- combat
  setCombat(on) {
    on = !!on;
    if (on === this.combat) return;
    if (on) {
      // The client fires PLAYER_REGEN_DISABLED just before lockdown begins.
      this.playerInCombat = true;
      this.fireEvent('PLAYER_REGEN_DISABLED');
      this.combat = true;
    } else {
      this.combat = false;
      this.playerInCombat = false;
      this.fireEvent('PLAYER_REGEN_ENABLED');
    }
  }

  // ---------------------------------------------------------------- the world (events of ordinary play)
  // What the client tells addons while the player is out playing. Each helper fires the events the real
  // client fires for that moment, with the documented payloads, so an addon's detection can be driven.
  /** GetServerTime(): the pinned clock (setServerTime) or the real one. */
  serverTime() { return this.serverClock ?? Math.floor(Date.now() / 1000); }
  setServerTime(t) { this.serverClock = Math.floor(t); }
  advanceServerTime(seconds) { this.serverClock = this.serverTime() + Math.floor(seconds); }
  /** Seconds until the next reset on a fixed UTC grid: daily 15:00, weekly Tuesday 15:00. */
  secondsUntilReset(period) {
    const offset = period === 'week' ? 5 * 86400 + 15 * 3600 : 15 * 3600;
    const len = period === 'week' ? 604800 : 86400;
    const t = this.serverTime();
    return (Math.floor((t - offset) / len) + 1) * len + offset - t;
  }
  /** Another character of the same account (SavedVariables are shared): { guid, name, level }. */
  setPlayer(p) { Object.assign(this.player, p); }
  /** Enter ('party' | 'raid' | 'pvp' | ...) or leave (null) an instance: a loading screen. */
  setInstance(kind) {
    this.instance = kind || null;
    this.units = {};
    this.fireEvent('PLAYER_ENTERING_WORLD', false, false);
  }
  /**
   * A creature dies to the player: PARTY_KILL, then the experience chat line. xp: 0 is a grey kill (no line).
   * opts: { name, xp = 45, guid, xpFirst (the line arrives before the kill), bonus (rested or group suffix) }.
   */
  killUnit(opts = {}) {
    const name = opts.name || 'Kobold Vermin';
    const xp = opts.xp === undefined ? 45 : opts.xp;
    const guid = opts.guid || `Creature-0-0000-0-0-${1000 + (this.killSeq++)}-0000000000`;
    const line = () => {
      if (xp <= 0) return;
      let text = GLOBAL_STRINGS.COMBATLOG_XPGAIN_FIRSTPERSON.replace('%s', name).replace('%d', xp);
      if (opts.bonus) text = GLOBAL_STRINGS.COMBATLOG_XPGAIN_EXHAUSTION1.replace('%s', name).replace('%d', xp).replace('%s', `+${Math.floor(xp / 2)}`).replace('%s', 'Rested');
      this.chatEvent('CHAT_MSG_COMBAT_XP_GAIN', text);
    };
    if (opts.xpFirst) line();
    this.fireEvent('PARTY_KILL', this.player.guid, guid);
    if (!opts.xpFirst) line();
    return guid;
  }
  /** Experience with no kill behind it (a quest, a discovery): the unnamed chat line. */
  gainExperience(xp) { this.chatEvent('CHAT_MSG_COMBAT_XP_GAIN', GLOBAL_STRINGS.COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED.replace('%d', xp)); }
  chatEvent(event, text) { this.fireEvent(event, text, '', '', '', '', '', 0, 0, '', 0, 0, '', 0, false, false, false, false); }
  /** QUEST_TURNED_IN(questID, xpReward, moneyReward), with the quest's experience line when it gives any. */
  turnInQuest(questID, xp = 0, money = 0) {
    this.fireEvent('QUEST_TURNED_IN', questID, xp, money);
    if (xp > 0) this.gainExperience(xp);
  }
  /** PLAYER_LEVEL_UP(level, ...): the player is that level from now on (default: one more). */
  levelUp(level) {
    this.player.level = level === undefined ? this.player.level + 1 : level;
    this.fireEvent('PLAYER_LEVEL_UP', this.player.level, 0, 0, 0, 0, 0, 0, 0, 0, 0);
  }
  /** UI_INFO_MESSAGE with the client's "Discovered" text (with experience when xp > 0). */
  discoverArea(name, xp = 0) {
    const text = xp > 0
      ? GLOBAL_STRINGS.ERR_ZONE_EXPLORED_XP.replace('%s', name).replace('%d', xp)
      : GLOBAL_STRINGS.ERR_ZONE_EXPLORED.replace('%s', name);
    this.fireEvent('UI_INFO_MESSAGE', xp > 0 ? 373 : 372, text);
  }
  /** Any other UI_INFO_MESSAGE line. */
  infoMessage(text) { this.fireEvent('UI_INFO_MESSAGE', 1, text); }
  /**
   * A boss fight: ENCOUNTER_START, then ENCOUNTER_END and, on a kill, BOSS_KILL (the client sends both).
   * opts: { level (boss1's level; -1 = skull), success = true, difficulty = 1, size = 5 }.
   */
  killBoss(encounterID, name = 'Boss', opts = {}) {
    const difficulty = opts.difficulty ?? 1; const size = opts.size ?? 5;
    this.units.boss1 = { level: opts.level ?? -1 };
    this.fireEvent('ENCOUNTER_START', encounterID, name, difficulty, size);
    const success = opts.success === undefined ? true : !!opts.success;
    this.fireEvent('ENCOUNTER_END', encounterID, name, difficulty, size, success ? 1 : 0);
    if (success) this.fireEvent('BOSS_KILL', encounterID, name);
    delete this.units.boss1;
  }
  /** PVP_MATCH_COMPLETE(winner, duration): a battleground or arena match ended. */
  finishMatch(winner = 0) { this.fireEvent('PVP_MATCH_COMPLETE', winner, 600); }

  // ---------------------------------------------------------------- slash commands
  runSlash(text) {
    const t = String(text).trim();
    if (/^\/(reload|rl|reloadui)$/i.test(t)) { this.reload(); return true; }
    const out = this.hooks.runSlash ? this.vm.call(this.hooks.runSlash, [t], `slash command ${t}`) : null;
    const ok = !!(out && out[0]);
    if (!ok && out) this.addChat(`Unknown command: ${t.split(/\s/)[0]} (type /help in the client)`, [1, 1, 0]);
    this.afterExternalCall();
    return ok;
  }

  // ---------------------------------------------------------------- introspection (tests, inspector)
  lua(code) {
    const out = this.vm.run(code, '=(emulator eval)', []);
    this.afterExternalCall();
    return out;
  }
  getErrors() { return this.errors.slice(); }
  clearErrors() { this.errors = []; this.emit('error', null); }
  getWarnings() { return this.warnings.slice(); }
  getChat() { return this.chat.slice(); }
  getSounds() { return this.sounds.slice(); }
  getMissingGlobals() { return [...this.nilGlobals.entries()].map(([name, count]) => ({ name, count })); }
  getMissingArt() { return [...this.media.missing.entries()].map(([key, count]) => ({ key, count })); }
  getFrame(name) { const v = this.vm.getGlobal(name); return v instanceof Region ? v : null; }
  findFrames(pred) { return this.frames.filter((f) => pred(f)); }
  findRegions(pred) {
    const out = [];
    for (const f of this.frames) for (const r of f.regions) if (pred(r)) out.push(r);
    return out;
  }
  /** Visible FontStrings the client would cut off with the current metrics (see textfit.js). */
  textFit(opts) { return textFit(this, opts); }
  findText(str) { return this.findRegions((r) => r instanceof FontString && r.isVisible() && r.plainText().includes(str)); }
  /** Rect in UIParent coordinates { left, bottom, width, height, right, top, cx, cy } or null. */
  uiRect(region) {
    const r = region.rect(); if (!r) return null;
    const s = this.UIParent.effectiveScale();
    const o = { left: r.l / s, bottom: r.b / s, width: r.w / s, height: r.h / s };
    o.right = o.left + o.width; o.top = o.bottom + o.height; o.cx = o.left + o.width / 2; o.cy = o.bottom + o.height / 2;
    return o;
  }
  centerOf(region) {
    const reg = typeof region === 'string' ? this.getFrame(region) : region;
    const r = reg && this.uiRect(reg);
    if (!r) throw new Error(`centerOf: region ${typeof region === 'string' ? region : reg && reg.debugName()} has no rect`);
    return [r.cx, r.cy];
  }
  clickFrame(region, button) { const [x, y] = this.centerOf(region); return this.click(x, y, button); }
  hover(region) { const [x, y] = this.centerOf(region); this.mouseMove(x, y); }

  dumpTree({ visibleOnly = false, regions = true } = {}) {
    const lines = [];
    const fmt = (n) => (Math.round(n * 10) / 10).toString();
    const describe = (o) => {
      const r = this.uiRect(o);
      const geo = r ? `(${fmt(r.left)},${fmt(r.bottom)} ${fmt(r.width)}x${fmt(r.height)})` : '(no rect)';
      return `${o.objectType} ${o.name ? `"${o.name}"` : `#${o.id}`} ${o.isVisible() ? 'visible' : o.shown ? 'shown(parent hidden)' : 'hidden'} ${geo}`;
    };
    const walk = (f, depth) => {
      if (visibleOnly && !f.isVisible()) return;
      const pad = '  '.repeat(depth);
      lines.push(`${pad}${describe(f)} ${f.getStrata()}/${f.getLevel()}${f.mouseEnabled ? ' mouse' : ''}${f.skin ? ` skin=${f.skin}` : ''}`);
      if (regions) {
        for (const r of f.regions) {
          if (visibleOnly && !r.isVisible()) continue;
          if (r instanceof MaskTexture) continue;
          let extra = '';
          if (r instanceof FontString) extra = ` text=${JSON.stringify(r.plainText())}`;
          else if (r instanceof Texture) extra = r.tex ? ` tex=${r.tex.kind === 'color' ? `color(${r.tex.color.map(fmt).join(',')})` : r.tex.kind === 'atlas' ? `atlas:${r.tex.atlas}` : (r.tex.path ?? r.tex.fileId)}` : ' tex=none';
          lines.push(`${pad}  - ${describe(r)} ${r.drawLayer}${extra}`);
        }
      }
      for (const c of f.children) walk(c, depth + 1);
    };
    for (const f of this.frames) if (!f.parent && f !== this.WorldFrame) walk(f, 0);
    return lines.join('\n');
  }
}

function sizeKey(f) { const r = f.rect(); if (!r) return 'none'; const s = f.effectiveScale(); return `${(r.w / s).toFixed(3)}x${(r.h / s).toFixed(3)}`; }
function cmpKey(a, b) { for (let i = 0; i < a.length; i++) { if (a[i] !== b[i]) return a[i] - b[i]; } return 0; }

const KEY_ALIASES = { Escape: 'ESCAPE', Esc: 'ESCAPE', Enter: 'ENTER', Return: 'ENTER', ' ': 'SPACE', Spacebar: 'SPACE', Backspace: 'BACKSPACE', Tab: 'TAB', ArrowUp: 'UP', ArrowDown: 'DOWN', ArrowLeft: 'LEFT', ArrowRight: 'RIGHT', Delete: 'DELETE', Home: 'HOME', End: 'END', PageUp: 'PAGEUP', PageDown: 'PAGEDOWN', Shift: 'LSHIFT', Control: 'LCTRL', Alt: 'LALT' };
export function normalizeKey(key) {
  if (KEY_ALIASES[key]) return KEY_ALIASES[key];
  if (/^F\d+$/i.test(key)) return key.toUpperCase();
  if (key.length === 1) return key.toUpperCase();
  return String(key).toUpperCase();
}

export function memoryStore(initial = {}) {
  const data = { ...initial };
  return { get: (k) => data[k] ?? null, set: (k, v) => { data[k] = v; }, data };
}
