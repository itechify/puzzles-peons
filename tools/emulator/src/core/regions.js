// ScriptObject / Region / Texture / FontString / Font: geometry and region-level widget API.
//
// Coordinates: everything is solved in "screen units": the client's virtual coordinate space where the screen
// is 768 units tall and (768 * aspect) wide, y grows upward, origin at the bottom-left. A region with effective
// scale s measures its own sizes/offsets in units of s screen units, so GetLeft() == rect.l / s.

import { ApiError, multi, LuaFunction } from '../lua/vm.js';
import { parseMarkup, layoutLines, luaNumberToString, stripMarkup } from './text.js';

export const POINTS = {
  TOPLEFT: [0, 1], TOP: [0.5, 1], TOPRIGHT: [1, 1],
  LEFT: [0, 0.5], CENTER: [0.5, 0.5], RIGHT: [1, 0.5],
  BOTTOMLEFT: [0, 0], BOTTOM: [0.5, 0], BOTTOMRIGHT: [1, 0],
};
export const LAYERS = { BACKGROUND: 0, BORDER: 1, ARTWORK: 2, OVERLAY: 3, HIGHLIGHT: 4 };
export const STRATA = ['WORLD', 'BACKGROUND', 'LOW', 'MEDIUM', 'HIGH', 'DIALOG', 'FULLSCREEN', 'FULLSCREEN_DIALOG', 'TOOLTIP'];

export function normalizePoint(p, what = 'point') {
  const P = typeof p === 'string' ? p.toUpperCase() : p;
  if (!POINTS[P]) throw new ApiError(`Invalid ${what} '${p}' (expected TOPLEFT, TOP, TOPRIGHT, LEFT, CENTER, RIGHT, BOTTOMLEFT, BOTTOM or BOTTOMRIGHT)`);
  return P;
}

const num = (v, d = 0) => (typeof v === 'number' && !Number.isNaN(v) ? v : d);
const clamp01 = (v) => Math.max(0, Math.min(1, v));

export function luaToString(v) {
  if (v === undefined || v === null) return '';
  if (typeof v === 'number') return luaNumberToString(v);
  return String(v);
}

// ------------------------------------------------------------------------------------------------ ScriptObject
const SCRIPT_SETS = new Map();
export class ScriptObject {
  static luaType = 'ScriptObject';
  static validScripts = [];
  constructor(world, name) {
    this.world = world;
    this.id = world.nextId++;
    this.name = name || null;
    this.scripts = Object.create(null);
    this.hooks = Object.create(null);
    world.bindLua(this);
  }

  get objectType() { return this.constructor.luaType; }
  debugName() {
    if (this.name) return this.name;
    const p = this.parent;
    const pn = p ? p.debugName() : '';
    return pn ? `${pn}.<${this.objectType} #${this.id}>` : `<${this.objectType} #${this.id}>`;
  }

  scriptSet() {
    const c = this.constructor;
    let set = SCRIPT_SETS.get(c);
    if (!set) { set = new Set(c.validScripts); SCRIPT_SETS.set(c, set); }
    return set;
  }
  checkScript(name) {
    if (!this.scriptSet().has(name)) {
      throw new ApiError(`${this.objectType}:SetScript(): ${this.objectType} '${this.debugName()}' doesn't have a "${name}" script`);
    }
  }

  // ---- Lua API
  GetName() { return this.name || undefined; }
  GetObjectType() { return this.objectType; }
  IsObjectType(t) {
    let c = this.constructor;
    while (c && c.luaType) { if (c.luaType.toLowerCase() === String(t).toLowerCase()) return true; c = Object.getPrototypeOf(c); }
    return false;
  }
  GetDebugName() { return this.debugName(); }
  IsForbidden() { return false; }
  SetForbidden() {}
  IsProtected() { return multi(false, false); }
  CanChangeProtectedState() { return true; }

  SetScript(name, fn) {
    this.checkScript(name);
    if (fn !== undefined && !(fn instanceof LuaFunction) && typeof fn !== 'function') {
      throw new ApiError(`${this.objectType}:SetScript(): handler for ${name} must be a function or nil`);
    }
    const old = this.scripts[name];
    if (old instanceof LuaFunction && old !== fn) this.world.vm.release(old);
    if (fn === undefined) delete this.scripts[name]; else this.scripts[name] = fn;
    this.world.onScriptChanged(this, name);
  }
  GetScript(name) { this.checkScript(name); return this.scripts[name]; }
  HasScript(name) { return this.scriptSet().has(name); }
  HookScript(name, fn) {
    this.checkScript(name);
    if (!(fn instanceof LuaFunction) && typeof fn !== 'function') throw new ApiError(`${this.objectType}:HookScript(): handler must be a function`);
    (this.hooks[name] = this.hooks[name] || []).push(fn);
    this.world.onScriptChanged(this, name);
  }

  hasScript(name) { return !!(this.scripts[name] || this.hooks[name]); }

  /** Run a script handler (and hooks) with error protection. */
  fire(name, ...args) {
    const h = this.scripts[name];
    const hooks = this.hooks[name];
    if (!h && !hooks) return;
    const label = `${name} of ${this.debugName()}`;
    if (h) this.world.invoke(h, [this, ...args], label);
    if (hooks) for (const hk of hooks.slice()) this.world.invoke(hk, [this, ...args], label);
  }
}

// ------------------------------------------------------------------------------------------------ Region
export class Region extends ScriptObject {
  static luaType = 'Region';
  constructor(world, name, parent) {
    super(world, name);
    this.parent = null;
    this.points = [];
    this.width = 0;
    this.height = 0;
    this.scale = 1;
    this.alpha = 1;
    this.shown = true;
    this.ignoreParentAlpha = false;
    this.ignoreParentScale = false;
    this.animGroups = [];
    this._rgen = -1; this._rect = null; this._solving = false;
    this._vgen = -1; this._vis = false;
    this._sgen = -1; this._escale = 1;
  }

  // ---- geometry core
  effectiveScale() {
    const w = this.world;
    if (this._sgen === w.geomGen) return this._escale;
    let s = this.scale;
    if (this.parent && !this.ignoreParentScale) s *= this.parent.effectiveScale();
    this._sgen = w.geomGen; this._escale = s;
    return s;
  }

  /** Returns {l, b, w, h} in screen units, or null when the region has no resolvable anchors. */
  rect() {
    const w = this.world;
    if (this._rgen === w.geomGen) return this._rect;
    if (this._solving) {
      // A dependency loop slipped past SetPoint's check (e.g. via sizes): treat as unresolved.
      return null;
    }
    this._solving = true;
    let r = null;
    try { r = this.solveRect(); } finally { this._solving = false; }
    this._rgen = w.geomGen; this._rect = r;
    return r;
  }

  /** Explicit (or intrinsic) size in own units; 0 means unset. */
  intrinsicWidth() { return this.width; }
  intrinsicHeight(/* widthUnits */) { return this.height; }

  solveRect() {
    if (this.layoutOverride) return this.layoutOverride();
    if (this.points.length === 0) return null;
    const s = this.effectiveScale();
    let L = null, R = null, CX = null, T = null, B = null, CY = null;
    for (const p of this.points) {
      const rr = p.rel ? p.rel.rect() : this.world.screenRect();
      if (!rr) return null;
      const [fx, fy] = POINTS[p.relPoint];
      const ax = rr.l + fx * rr.w + p.x * s;
      const ay = rr.b + fy * rr.h + p.y * s;
      const [px, py] = POINTS[p.point];
      if (px === 0) L = ax; else if (px === 1) R = ax; else CX = ax;
      if (py === 0) B = ay; else if (py === 1) T = ay; else CY = ay;
    }
    let l, wdt;
    const hFixed = L !== null && R !== null;
    if (hFixed) { l = L; wdt = R - L; }
    else {
      const W = this.intrinsicWidth() * s;
      if (L !== null && CX !== null) { l = L; wdt = 2 * (CX - L); }
      else if (R !== null && CX !== null) { wdt = 2 * (R - CX); l = R - wdt; }
      else if (L !== null) { l = L; wdt = W; }
      else if (R !== null) { l = R - W; wdt = W; }
      else if (CX !== null) { l = CX - W / 2; wdt = W; }
      else return null;
    }
    let b, hgt;
    if (T !== null && B !== null) { b = B; hgt = T - B; }
    else {
      const H = this.intrinsicHeight(hFixed || this.width > 0 ? wdt / s : 0) * s;
      if (B !== null && CY !== null) { b = B; hgt = 2 * (CY - B); }
      else if (T !== null && CY !== null) { hgt = 2 * (T - CY); b = T - hgt; }
      else if (B !== null) { b = B; hgt = H; }
      else if (T !== null) { b = T - H; hgt = H; }
      else if (CY !== null) { b = CY - H / 2; hgt = H; }
      else return null;
    }
    let r = { l, b, w: wdt, h: hgt };
    if (this.clampedToScreen) r = this.world.clampRect(r, this);
    return r;
  }

  /** True if `this` (transitively) anchors to `target`. */
  dependsOn(target, seen = new Set()) {
    if (this === target) return true;
    if (seen.has(this)) return false;
    seen.add(this);
    for (const p of this.points) if (p.rel && p.rel.dependsOn(target, seen)) return true;
    if (this.layoutDependsOn && this.layoutDependsOn(target, seen)) return true;
    return false;
  }

  defaultRelative() { return this.parent || null; }

  resolveRegionArg(v, method) {
    if (v === undefined) return undefined;
    if (typeof v === 'string') {
      const g = this.world.vm.getGlobal(v);
      if (!(g instanceof Region)) throw new ApiError(`${this.objectType}:${method}(): Couldn't find region named '${v}'`);
      return g;
    }
    if (!(v instanceof Region)) throw new ApiError(`${this.objectType}:${method}(): relativeTo must be a region, a region name or nil`);
    return v;
  }

  touchGeometry() { this.world.geomGen++; }

  // ---- Lua API: anchors
  SetPoint(point, a, b, c, d) {
    if (typeof point !== 'string') throw new ApiError(`Usage: ${this.objectType}:SetPoint("point" [, relativeTo] [, "relativePoint"] [, offsetX, offsetY])`);
    const P = normalizePoint(point);
    let rel; let relPoint = P; let x = 0; let y = 0;
    if (arguments.length >= 2 && typeof a === 'number') {
      x = a; y = num(b);
      rel = this.defaultRelative();
    } else {
      const r = this.resolveRegionArg(a, 'SetPoint');
      rel = r === undefined ? this.defaultRelative() : r;
      if (typeof b === 'string') { relPoint = normalizePoint(b, 'relativePoint'); x = num(c); y = num(d); }
      else if (typeof b === 'number') { x = b; y = num(c); }
    }
    if (rel === this) throw new ApiError(`${this.objectType}:SetPoint(): Cannot anchor to itself`);
    if (rel && rel.dependsOn(this)) throw new ApiError(`${this.objectType}:SetPoint(): Cannot anchor to a region dependent on it (${this.debugName()} -> ${rel.debugName()})`);
    const existing = this.points.findIndex((p) => p.point === P);
    const entry = { point: P, rel, relPoint, x, y };
    if (existing >= 0) this.points[existing] = entry; else this.points.push(entry);
    this.touchGeometry();
  }
  SetAllPoints(rel, doResize) {
    const r = this.resolveRegionArg(rel, 'SetAllPoints');
    const target = r === undefined ? this.defaultRelative() : r;
    if (target === this) throw new ApiError(`${this.objectType}:SetAllPoints(): Cannot anchor to itself`);
    if (target && target.dependsOn(this)) throw new ApiError(`${this.objectType}:SetAllPoints(): Cannot anchor to a region dependent on it`);
    this.points = [
      { point: 'TOPLEFT', rel: target, relPoint: 'TOPLEFT', x: 0, y: 0 },
      { point: 'BOTTOMRIGHT', rel: target, relPoint: 'BOTTOMRIGHT', x: 0, y: 0 },
    ];
    this.touchGeometry();
  }
  ClearAllPoints() { if (this.points.length) { this.points = []; this.touchGeometry(); } }
  ClearPoint(point) { const P = normalizePoint(point); this.points = this.points.filter((p) => p.point !== P); this.touchGeometry(); }
  ClearPointsOffset() { for (const p of this.points) { p.x = 0; p.y = 0; } this.touchGeometry(); }
  AdjustPointsOffset(dx, dy) { for (const p of this.points) { p.x += num(dx); p.y += num(dy); } this.touchGeometry(); }
  GetNumPoints() { return this.points.length; }
  GetPoint(i) {
    const p = this.points[(i === undefined ? 1 : i) - 1];
    if (!p) return undefined;
    return multi(p.point, p.rel || undefined, p.relPoint, p.x, p.y);
  }
  GetPointByName(name) {
    const P = normalizePoint(name);
    const p = this.points.find((q) => q.point === P);
    if (!p) return undefined;
    return multi(p.point, p.rel || undefined, p.relPoint, p.x, p.y);
  }

  // ---- Lua API: size
  SetSize(w, h) {
    if (typeof w !== 'number' || typeof h !== 'number') throw new ApiError(`Usage: ${this.objectType}:SetSize(width, height)`);
    this.width = Math.max(0, w); this.height = Math.max(0, h); this.touchGeometry();
  }
  SetWidth(w) { if (typeof w !== 'number') throw new ApiError(`Usage: ${this.objectType}:SetWidth(width)`); this.width = Math.max(0, w); this.touchGeometry(); }
  SetHeight(h) { if (typeof h !== 'number') throw new ApiError(`Usage: ${this.objectType}:SetHeight(height)`); this.height = Math.max(0, h); this.touchGeometry(); }
  GetWidth() { const r = this.rect(); return r ? r.w / this.effectiveScale() : this.intrinsicWidth(); }
  GetHeight() { const r = this.rect(); return r ? r.h / this.effectiveScale() : this.intrinsicHeight(this.width); }
  GetSize() { return multi(this.GetWidth(), this.GetHeight()); }
  GetLeft() { const r = this.rect(); return r ? r.l / this.effectiveScale() : undefined; }
  GetRight() { const r = this.rect(); return r ? (r.l + r.w) / this.effectiveScale() : undefined; }
  GetTop() { const r = this.rect(); return r ? (r.b + r.h) / this.effectiveScale() : undefined; }
  GetBottom() { const r = this.rect(); return r ? r.b / this.effectiveScale() : undefined; }
  GetCenter() {
    const r = this.rect(); if (!r) return undefined;
    const s = this.effectiveScale();
    return multi((r.l + r.w / 2) / s, (r.b + r.h / 2) / s);
  }
  GetRect() {
    const r = this.rect(); if (!r) return undefined;
    const s = this.effectiveScale();
    return multi(r.l / s, r.b / s, r.w / s, r.h / s);
  }
  GetScaledRect() { const r = this.rect(); if (!r) return undefined; return multi(r.l, r.b, r.w, r.h); }
  IsRectValid() { return !!this.rect(); }
  IsAnchoringRestricted() { return false; }

  // ---- Lua API: scale / alpha / visibility
  SetScale(s) {
    if (typeof s !== 'number' || !(s > 0)) throw new ApiError(`${this.objectType}:SetScale(): Scale must be > 0`);
    this.scale = s; this.touchGeometry();
  }
  GetScale() { return this.scale; }
  GetEffectiveScale() { return this.effectiveScale(); }
  SetIgnoreParentScale(v) { this.ignoreParentScale = !!v; this.touchGeometry(); }
  IsIgnoringParentScale() { return this.ignoreParentScale; }
  SetAlpha(a) { this.alpha = clamp01(num(a, 1)); }
  GetAlpha() { return this.alpha; }
  SetIgnoreParentAlpha(v) { this.ignoreParentAlpha = !!v; }
  IsIgnoringParentAlpha() { return this.ignoreParentAlpha; }
  GetEffectiveAlpha() { return this.effectiveAlpha(); }
  effectiveAlpha() {
    let a = this.alpha;
    if (this.parent && !this.ignoreParentAlpha) a *= this.parent.effectiveAlpha();
    return a;
  }

  isVisible() {
    const w = this.world;
    if (this._vgen === w.visGen) return this._vis;
    const v = this.shown && (this.parent ? this.parent.isVisible() : true);
    this._vgen = w.visGen; this._vis = v;
    return v;
  }
  Show() { this.setShown(true); }
  Hide() { this.setShown(false); }
  SetShown(v) { this.setShown(!!v); }
  IsShown() { return this.shown; }
  IsVisible() { return this.isVisible(); }
  setShown(v) {
    if (this.shown === v) return;
    this.shown = v;
    this.world.visGen++;
  }

  GetParent() { return this.parent || undefined; }

  IsMouseOver(top, bottom, left, right) {
    const r = this.rect(); if (!r) return false;
    const s = this.effectiveScale();
    const { x, y } = this.world.cursor;
    return x >= r.l + num(left) * s && x <= r.l + r.w + num(right) * s && y >= r.b + num(bottom) * s && y <= r.b + r.h + num(top) * s;
  }

  // ---- animations
  CreateAnimationGroup(name, template) {
    if (template) this.world.warnOnce(`anim-template:${template}`, `CreateAnimationGroup template '${template}' is not supported; ignored`);
    return this.world.createAnimationGroup(this, name);
  }
  GetAnimationGroups() { return multi(...this.animGroups); }
  StopAnimating() { for (const g of this.animGroups) g.Stop(); }
  GetSourceLocation() { return undefined; }
  SetPassThroughButtons() {}
}

// ------------------------------------------------------------------------------------------------ LayeredRegion
export class LayeredRegion extends Region {
  static luaType = 'LayeredRegion';
  constructor(world, name, parent, layer, sublevel) {
    super(world, name, parent);
    this.drawLayer = 'ARTWORK';
    this.subLevel = 0;
    this.vertexColor = [1, 1, 1, 1];
    if (layer !== undefined) this.SetDrawLayer(layer, sublevel);
    this.parent = parent;
    parent.regions.push(this);
  }
  SetDrawLayer(layer, sub) {
    const L = String(layer).toUpperCase();
    if (LAYERS[L] === undefined) throw new ApiError(`${this.objectType}:SetDrawLayer(): Invalid layer '${layer}'`);
    this.drawLayer = L;
    if (typeof sub === 'number') {
      if (sub < -8 || sub > 7) throw new ApiError(`${this.objectType}:SetDrawLayer(): sublevel must be between -8 and 7`);
      this.subLevel = sub;
    }
  }
  GetDrawLayer() { return multi(this.drawLayer, this.subLevel); }
  SetVertexColor(r, g, b, a) { this.vertexColor = [num(r, 1), num(g, 1), num(b, 1), num(a, 1)]; }
  GetVertexColor() { return multi(...this.vertexColor); }
  SetParent(p) {
    const np = this.resolveRegionArg(p, 'SetParent');
    if (!np || !np.regions) throw new ApiError(`${this.objectType}:SetParent(): parent must be a frame`);
    if (np === this.parent) return;
    const i = this.parent.regions.indexOf(this);
    if (i >= 0) this.parent.regions.splice(i, 1);
    this.parent = np;
    np.regions.push(this);
    this.world.visGen++; this.touchGeometry();
  }
  SetScale(s) { super.SetScale(s); }
}

// ------------------------------------------------------------------------------------------------ Texture
export class Texture extends LayeredRegion {
  static luaType = 'Texture';
  constructor(world, name, parent, layer, sublevel) {
    super(world, name, parent, layer, sublevel);
    this.tex = null; // { kind:'file', path } | { kind:'file', fileId } | { kind:'color', color } | { kind:'atlas', atlas }
    this.texCoord = [0, 0, 0, 1, 1, 0, 1, 1]; // ULx,ULy, LLx,LLy, URx,URy, LRx,LRy
    this.desaturation = 0;
    this.blendMode = 'BLEND';
    this.rotation = 0;
    this.masks = [];
    this.gradient = null;
    this.horizTile = false; this.vertTile = false;
  }
  SetTexture(path, wrapH, wrapV) {
    if (typeof path === 'number' && typeof wrapH === 'number') {
      throw new ApiError('Texture:SetTexture(r, g, b[, a]) was removed from the client; use SetColorTexture(r, g, b[, a])');
    }
    if (path === undefined || path === null || path === '') { this.tex = null; return false; }
    if (typeof path === 'number') this.tex = { kind: 'file', fileId: path };
    else this.tex = { kind: 'file', path: String(path) };
    this.gradient = null;
    return true;
  }
  SetColorTexture(r, g, b, a) { this.tex = { kind: 'color', color: [num(r), num(g), num(b), num(a, 1)] }; }
  SetAtlas(atlas, useAtlasSize) {
    if (!atlas) { this.tex = null; return false; }
    this.tex = { kind: 'atlas', atlas: String(atlas) };
    if (useAtlasSize) {
      const info = this.world.atlasInfo(String(atlas));
      if (info) { this.width = info.width; this.height = info.height; this.touchGeometry(); }
    }
    return true;
  }
  GetAtlas() { return this.tex && this.tex.kind === 'atlas' ? this.tex.atlas : undefined; }
  GetTexture() {
    if (!this.tex) return undefined;
    if (this.tex.kind === 'file') return this.tex.path !== undefined ? this.tex.path : this.tex.fileId;
    if (this.tex.kind === 'atlas') return this.tex.atlas;
    return 'FileData ID 0';
  }
  GetTextureFilePath() { return this.tex && this.tex.kind === 'file' ? (this.tex.path ?? this.tex.fileId) : undefined; }
  GetTextureFileID() { return this.tex && this.tex.kind === 'file' && this.tex.fileId !== undefined ? this.tex.fileId : undefined; }
  SetTexCoord(...a) {
    // Seen in the real client (2026-11-20): a texture masked with the legacy SetMask() refuses tex coords.
    // (Blizzard code does set tex coords on textures masked through MaskTexture objects, so those stay allowed.)
    if (this.legacyMask) throw new ApiError('Texture:SetTexCoord(): Cannot set tex coords when texture has mask.');
    if (a.length >= 8) this.texCoord = a.slice(0, 8).map((v) => num(v));
    else if (a.length >= 4) {
      const [l, r, t, b] = a.map((v) => num(v));
      this.texCoord = [l, t, l, b, r, t, r, b];
    } else throw new ApiError('Usage: Texture:SetTexCoord(left, right, top, bottom) or (ULx, ULy, LLx, LLy, URx, URy, LRx, LRy)');
  }
  GetTexCoord() { return multi(...this.texCoord); }
  SetDesaturated(v) { this.desaturation = v ? 1 : 0; }
  IsDesaturated() { return this.desaturation > 0; }
  SetDesaturation(v) { this.desaturation = clamp01(num(v)); }
  GetDesaturation() { return this.desaturation; }
  SetBlendMode(m) {
    const M = String(m).toUpperCase();
    if (!['DISABLE', 'BLEND', 'ALPHAKEY', 'ADD', 'MOD'].includes(M)) throw new ApiError(`Texture:SetBlendMode(): Invalid blend mode '${m}'`);
    this.blendMode = M;
  }
  GetBlendMode() { return this.blendMode; }
  SetRotation(rad) { this.rotation = num(rad); }
  GetRotation() { return this.rotation; }
  SetGradient(orientation, minColor, maxColor) {
    const c = (o) => (o && typeof o === 'object' ? [num(o.r, 1), num(o.g, 1), num(o.b, 1), num(o.a, 1)] : [1, 1, 1, 1]);
    this.gradient = { orientation: String(orientation).toUpperCase(), min: c(minColor), max: c(maxColor) };
  }
  SetHorizTile(v) { this.horizTile = !!v; }
  GetHorizTile() { return this.horizTile; }
  SetVertTile(v) { this.vertTile = !!v; }
  GetVertTile() { return this.vertTile; }
  AddMaskTexture(mask) {
    if (!(mask instanceof MaskTexture)) throw new ApiError('Texture:AddMaskTexture(): argument must be a MaskTexture');
    if (!this.masks.includes(mask)) this.masks.push(mask);
  }
  RemoveMaskTexture(mask) { this.masks = this.masks.filter((m) => m !== mask); }
  GetNumMaskTextures() { return this.masks.length; }
  GetMaskTexture(i) { return this.masks[i - 1]; }
  SetMask(path) {
    if (!path) { this.masks = []; this.legacyMask = false; return; }
    this.legacyMask = true;
    const m = new MaskTexture(this.world, null, this.parent, 'ARTWORK');
    m.SetTexture(path); m.SetAllPoints(this);
    this.masks = [m];
  }
  SetSnapToPixelGrid() {}
  IsSnappingToPixelGrid() { return false; }
  SetTexelSnappingBias() {}
  GetTexelSnappingBias() { return 0; }
  SetNonBlocking() {}
  SetBlockingLoadsRequested() {}
  IsBlockingLoadRequested() { return false; }
  SetTextureSliceMargins() {}
  SetTextureSliceMode() {}
  ClearTextureSlice() {}
  IsObjectLoaded() { return true; }
  ResetTexCoord() { this.texCoord = [0, 0, 0, 1, 1, 0, 1, 1]; }

  /** Atlas or file is being rendered with an intrinsic size? (unused: textures have no intrinsic size) */
}

export class MaskTexture extends Texture {
  static luaType = 'MaskTexture';
}

// ------------------------------------------------------------------------------------------------ Font objects
export const FONT_FILES = {
  'fonts/frizqt__.ttf': 'friz', 'fonts/frizqt___cyr.ttf': 'friz', 'fonts/arialn.ttf': 'narrow',
  'fonts/morpheus.ttf': 'morpheus', 'fonts/skurri.ttf': 'skurri', 'fonts/2002.ttf': 'narrow',
};
export function fontFamilyKey(path) {
  if (!path) return 'friz';
  return FONT_FILES[String(path).toLowerCase().replace(/\\/g, '/')] || 'friz';
}

/** Shared font properties used by Font objects and FontStrings. */
export class Font extends ScriptObject {
  static luaType = 'Font';
  constructor(world, name, props = {}) {
    super(world, name);
    this.fontPath = props.font || 'Fonts\\FRIZQT__.TTF';
    this.fontSize = props.size || 12;
    this.fontFlags = props.flags || '';
    this.textColor = props.color || [1, 0.82, 0, 1];
    this.shadowColor = props.shadowColor || [0, 0, 0, 1];
    this.shadowOffset = props.shadowOffset || [1, -1];
    this.justifyH = props.justifyH || 'CENTER';
    this.justifyV = props.justifyV || 'MIDDLE';
    this.spacing = 0;
    this.inherits = null;
  }
  GetFont() { return multi(this.fontPath, this.fontSize, this.fontFlags); }
  SetFont(path, size, flags) { this.fontPath = path; this.fontSize = num(size, this.fontSize); this.fontFlags = flags || ''; this.world.geomGen++; return true; }
  SetTextColor(r, g, b, a) { this.textColor = [num(r, 1), num(g, 1), num(b, 1), num(a, 1)]; }
  GetTextColor() { return multi(...this.textColor); }
  SetShadowColor(r, g, b, a) { this.shadowColor = [num(r), num(g), num(b), num(a, 1)]; }
  GetShadowColor() { return multi(...this.shadowColor); }
  SetShadowOffset(x, y) { this.shadowOffset = [num(x), num(y)]; }
  GetShadowOffset() { return multi(...this.shadowOffset); }
  SetJustifyH(j) { this.justifyH = String(j).toUpperCase(); }
  GetJustifyH() { return this.justifyH; }
  SetJustifyV(j) { this.justifyV = String(j).toUpperCase(); }
  GetJustifyV() { return this.justifyV; }
  SetSpacing(s) { this.spacing = num(s); }
  GetSpacing() { return this.spacing; }
  CopyFontObject(src) {
    const f = typeof src === 'string' ? this.world.fontObject(src) : src;
    if (!(f instanceof Font)) throw new ApiError('Font:CopyFontObject(): invalid font object');
    Object.assign(this, { fontPath: f.fontPath, fontSize: f.fontSize, fontFlags: f.fontFlags, textColor: f.textColor.slice(), shadowColor: f.shadowColor.slice(), shadowOffset: f.shadowOffset.slice(), justifyH: f.justifyH, justifyV: f.justifyV, spacing: f.spacing });
    this.world.geomGen++;
  }
  SetFontObject(src) { this.CopyFontObject(src); }
  GetFontObject() { return this.inherits || undefined; }
  SetAlpha() {}
  GetAlpha() { return 1; }
  SetIndentedWordWrap() {}
}

// ------------------------------------------------------------------------------------------------ FontString
export class FontString extends LayeredRegion {
  static luaType = 'FontString';
  constructor(world, name, parent, layer, template) {
    super(world, name, parent, layer);
    this.text = '';
    this.font = null; // { path, size, flags } once set
    this.fontObject = null;
    this.textColor = null; // own override
    this.shadowColor = null; this.shadowOffset = null;
    this.justifyH = null; this.justifyV = null;
    this.wordWrap = true; this.nonSpaceWrap = false; this.maxLines = 0;
    this.spacing = null;
    this.textScale = 1;
    this._mgen = -1; this._measure = null;
    if (template) this.SetFontObject(template);
  }

  effFont() {
    const fo = this.fontObject;
    return {
      path: this.font ? this.font.path : fo ? fo.fontPath : null,
      size: (this.font ? this.font.size : fo ? fo.fontSize : 12) * this.textScale,
      flags: this.font ? this.font.flags : fo ? fo.fontFlags : '',
      color: this.textColor || (fo ? fo.textColor : [1, 1, 1, 1]),
      shadowColor: this.shadowColor || (fo ? fo.shadowColor : [0, 0, 0, 0]),
      shadowOffset: this.shadowOffset || (fo ? fo.shadowOffset : [0, 0]),
      justifyH: this.justifyH || (fo ? fo.justifyH : 'CENTER'),
      justifyV: this.justifyV || (fo ? fo.justifyV : 'MIDDLE'),
      spacing: this.spacing ?? (fo ? fo.spacing : 0),
    };
  }
  hasFont() { return !!(this.font || this.fontObject); }

  /** Measure with optional wrap width (own units). Cached per geometry generation. */
  measure(maxWidth) {
    const f = this.effFont();
    const runs = parseMarkup(this.text);
    const fam = fontFamilyKey(f.path);
    const { lines, widths } = layoutLines(runs, f.size, fam, this.world.measureText, maxWidth > 0 ? maxWidth : 0, this.wordWrap);
    let nLines = lines.length;
    if (this.maxLines > 0) nLines = Math.min(nLines, this.maxLines);
    if (!this.wordWrap && maxWidth > 0) nLines = Math.min(nLines, runs.filter((r) => r.t === 'br').length + 1);
    const width = Math.max(0, ...widths);
    const height = this.text === '' ? 0 : nLines * f.size + Math.max(0, nLines - 1) * f.spacing;
    return { width, height, lines: nLines, font: f, runs, lineRuns: lines.slice(0, nLines), widths };
  }
  intrinsicWidth() {
    if (this.width > 0) return this.width;
    return this.text === '' ? 0 : Math.ceil(this.measure(0).width);
  }
  intrinsicHeight(widthUnits) {
    if (this.height > 0) return this.height;
    return this.measure(widthUnits).height;
  }

  // ---- Lua API
  SetText(t) {
    if (!this.hasFont()) throw new ApiError(`${this.objectType}:SetText(): Font not set`);
    const s = luaToString(t);
    if (s !== this.text) { this.text = s; this.touchGeometry(); }
  }
  // The client gives nil for an empty FontString, never "" (a Book card's plus plate showed on every card in game).
  GetText() { return this.text === '' ? undefined : this.text; }
  SetFont(path, size, flags) {
    if (typeof path !== 'string' || typeof size !== 'number') throw new ApiError('Usage: FontString:SetFont(path, height[, flags])');
    this.font = { path, size, flags: flags || '' };
    this.touchGeometry();
    return true;
  }
  GetFont() { const f = this.effFont(); return multi(f.path || undefined, f.size, f.flags); }
  SetFontObject(obj) {
    const f = typeof obj === 'string' ? this.world.fontObject(obj) : obj;
    if (!(f instanceof Font)) {
      throw new ApiError(`${this.objectType}:SetFontObject(): ${typeof obj === 'string' ? `unknown font object '${obj}'` : 'argument must be a Font object or font name'}`);
    }
    this.fontObject = f;
    this.font = null;
    this.touchGeometry();
  }
  GetFontObject() { return this.fontObject || undefined; }
  SetTextColor(r, g, b, a) { this.textColor = [num(r, 1), num(g, 1), num(b, 1), num(a, 1)]; }
  GetTextColor() { return multi(...this.effFont().color); }
  SetShadowColor(r, g, b, a) { this.shadowColor = [num(r), num(g), num(b), num(a, 1)]; }
  GetShadowColor() { return multi(...this.effFont().shadowColor); }
  SetShadowOffset(x, y) { this.shadowOffset = [num(x), num(y)]; }
  GetShadowOffset() { return multi(...this.effFont().shadowOffset); }
  SetJustifyH(j) { this.justifyH = String(j).toUpperCase(); }
  GetJustifyH() { return this.effFont().justifyH; }
  SetJustifyV(j) { this.justifyV = String(j).toUpperCase(); }
  GetJustifyV() { return this.effFont().justifyV; }
  SetWordWrap(v) { this.wordWrap = !!v; this.touchGeometry(); }
  CanWordWrap() { return this.wordWrap; }
  SetNonSpaceWrap(v) { this.nonSpaceWrap = !!v; }
  CanNonSpaceWrap() { return this.nonSpaceWrap; }
  SetMaxLines(n) { this.maxLines = num(n); this.touchGeometry(); }
  GetMaxLines() { return this.maxLines; }
  SetSpacing(s) { this.spacing = num(s); this.touchGeometry(); }
  GetSpacing() { return this.effFont().spacing; }
  SetTextHeight(h) { const f = this.effFont(); this.font = { path: f.path, size: num(h, f.size), flags: f.flags }; this.touchGeometry(); }
  SetTextScale(s) { this.textScale = num(s, 1); this.touchGeometry(); }
  GetTextScale() { return this.textScale; }
  GetStringWidth() { return this.measure(0).width; }
  GetUnboundedStringWidth() { return this.measure(0).width; }
  GetWrappedWidth() { const r = this.rect(); return r ? this.measure(r.w / this.effectiveScale()).width : this.GetStringWidth(); }
  GetStringHeight() {
    const r = this.rect();
    return this.measure(r ? r.w / this.effectiveScale() : this.width).height;
  }
  GetLineHeight() { return this.effFont().size; }
  GetNumLines() { const r = this.rect(); return this.measure(r ? r.w / this.effectiveScale() : this.width).lines; }
  IsTruncated() {
    const r = this.rect(); if (!r) return false;
    const s = this.effectiveScale();
    const m = this.measure(this.wordWrap ? r.w / s : 0);
    return m.width > r.w / s + 0.5 || m.height > r.h / s + 0.5;
  }
  SetIndentedWordWrap() {}
  GetIndentedWordWrap() { return false; }
  SetAlphaGradient() { return false; }
  SetFixedColor() {}
  plainText() { return stripMarkup(this.text); }
}
