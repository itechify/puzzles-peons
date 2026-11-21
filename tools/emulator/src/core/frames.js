// Frame and Frame subtypes.

import { ApiError, multi } from '../lua/vm.js';
import { Region, Texture, MaskTexture, FontString, STRATA, luaToString } from './regions.js';

const num = (v, d = 0) => (typeof v === 'number' && !Number.isNaN(v) ? v : d);

const FRAME_SCRIPTS = [
  'OnLoad', 'OnShow', 'OnHide', 'OnEvent', 'OnUpdate', 'OnSizeChanged', 'OnEnter', 'OnLeave', 'OnMouseDown', 'OnMouseUp',
  'OnMouseWheel', 'OnDragStart', 'OnDragStop', 'OnReceiveDrag', 'OnKeyDown', 'OnKeyUp', 'OnChar', 'OnAttributeChanged',
  'OnHyperlinkClick', 'OnHyperlinkEnter', 'OnHyperlinkLeave', 'OnEnable', 'OnDisable', 'OnGamePadButtonDown',
  'OnGamePadButtonUp', 'OnGamePadStick',
];

// ------------------------------------------------------------------------------------------------ Frame
export class Frame extends Region {
  static luaType = 'Frame';
  static validScripts = FRAME_SCRIPTS;
  static mouseByDefault = false;
  constructor(world, name, parent) {
    super(world, name);
    this.children = [];
    this.regions = [];
    this.strataExplicit = null;
    this.levelExplicit = null;
    this.mouseEnabled = this.constructor.mouseByDefault;
    this.mouseClickEnabled = true;
    this.mouseMotionEnabled = true;
    this.mouseWheelEnabled = false;
    this.keyboardEnabled = false;
    this.propagateKeyboard = false;
    this.events = new Set();
    this.unitFilters = new Map();
    this.movable = false; this.resizable = false; this.userPlaced = false;
    this.clampedToScreen = false; this.clampInsets = [0, 0, 0, 0];
    this.resizeBounds = [0, 0, 0, 0];
    this.hitInsets = [0, 0, 0, 0];
    this.toplevel = false;
    this.dragButtons = new Set();
    this.frameId = 0;
    this.attributes = Object.create(null);
    this.clipsChildren = false;
    this.backdrop = null;
    this.skin = null; // renderer hint for templates drawn in CSS (panel buttons, close buttons, ...)
    this.disabledLayers = new Set();
    world.registerFrame(this);
    if (parent) this.attachTo(parent);
  }

  attachTo(p) {
    this.parent = p;
    p.children.push(this);
  }

  isDescendantOf(f) {
    for (let p = this.parent; p; p = p.parent) if (p === f) return true;
    return false;
  }

  getStrata() {
    if (this.strataExplicit) return this.strataExplicit;
    return this.parent ? this.parent.getStrata() : 'MEDIUM';
  }
  getLevel() {
    if (this.levelExplicit !== null) return this.levelExplicit;
    return this.parent ? this.parent.getLevel() + 1 : 0;
  }

  setShown(v) {
    if (this.shown === v) return;
    const parentVisible = this.parent ? this.parent.isVisible() : true;
    this.shown = v;
    this.world.visGen++;
    if (parentVisible) this.world.propagateVisibility(this, v);
  }

  // ---- regions
  CreateTexture(name, layer, template, sublevel) {
    if (template) this.world.warnOnce(`tex-template:${template}`, `CreateTexture template '${template}' (XML virtual) is not supported; ignored`);
    return this.world.nameGlobal(new Texture(this.world, this.world.resolveName(name, this), this, layer, sublevel));
  }
  CreateMaskTexture(name, layer, template, sublevel) {
    return this.world.nameGlobal(new MaskTexture(this.world, this.world.resolveName(name, this), this, layer || 'ARTWORK', sublevel));
  }
  CreateFontString(name, layer, template) {
    const fs = this.world.nameGlobal(new FontString(this.world, this.world.resolveName(name, this), this, layer, undefined));
    if (template) {
      const fo = this.world.fontObject(template);
      if (fo) fs.SetFontObject(fo);
      else this.world.warnOnce(`fs-template:${template}`, `CreateFontString template '${template}' is not a known font object; font not set`);
    }
    return fs;
  }
  CreateLine() { throw new ApiError('Frame:CreateLine() is not implemented by the emulator'); }
  GetChildren() { return multi(...this.children); }
  GetNumChildren() { return this.children.length; }
  GetRegions() { return multi(...this.regions.filter((r) => !(r instanceof MaskTexture))); }
  GetNumRegions() { return this.regions.length; }
  EnableDrawLayer(l) { this.disabledLayers.delete(String(l).toUpperCase()); }
  DisableDrawLayer(l) { this.disabledLayers.add(String(l).toUpperCase()); }
  SetDrawLayerEnabled(l, v) { if (v) this.EnableDrawLayer(l); else this.DisableDrawLayer(l); }

  // ---- parent / strata / level
  SetParent(p) {
    let np = null;
    if (p !== undefined && p !== null) {
      np = this.resolveRegionArg(p, 'SetParent');
      if (!(np instanceof Frame)) throw new ApiError(`${this.objectType}:SetParent(): parent must be a frame`);
    }
    if (np === this.parent) return;
    if (np && (np === this || np.isDescendantOf(this))) throw new ApiError(`${this.objectType}:SetParent(): cannot parent a frame to itself or a descendant`);
    const wasVisible = this.isVisible();
    if (this.parent) { const i = this.parent.children.indexOf(this); if (i >= 0) this.parent.children.splice(i, 1); }
    this.parent = null;
    if (np) this.attachTo(np);
    this.levelExplicit = null;
    this.world.visGen++;
    this.touchGeometry();
    const nowVisible = this.isVisible();
    if (wasVisible !== nowVisible) this.world.propagateVisibility(this, nowVisible);
  }
  SetFrameStrata(s) {
    const S = String(s).toUpperCase();
    if (S === 'PARENT') { this.strataExplicit = null; return; }
    if (!STRATA.includes(S)) throw new ApiError(`${this.objectType}:SetFrameStrata(): Unknown frame strata '${s}'`);
    this.strataExplicit = S;
  }
  GetFrameStrata() { return this.getStrata(); }
  SetFixedFrameStrata() {}
  SetFixedFrameLevel() {}
  SetFrameLevel(l) { this.levelExplicit = Math.max(0, Math.min(10000, Math.floor(num(l)))); }
  GetFrameLevel() { return this.getLevel(); }
  Raise() { this.levelExplicit = this.world.maxLevelInStrata(this.getStrata(), this) + 1; }
  Lower() { this.levelExplicit = Math.max(0, (this.parent ? this.parent.getLevel() + 1 : 0)); }
  SetToplevel(v) { this.toplevel = !!v; }
  IsToplevel() { return this.toplevel; }

  // ---- input
  EnableMouse(v) { this.mouseEnabled = v === undefined ? true : !!v; }
  IsMouseEnabled() { return this.mouseEnabled; }
  SetMouseClickEnabled(v) { this.mouseClickEnabled = !!v; if (v) this.mouseEnabled = true; }
  IsMouseClickEnabled() { return this.mouseEnabled && this.mouseClickEnabled; }
  SetMouseMotionEnabled(v) { this.mouseMotionEnabled = !!v; if (v) this.mouseEnabled = true; }
  IsMouseMotionEnabled() { return this.mouseEnabled && this.mouseMotionEnabled; }
  EnableMouseWheel(v) { this.mouseWheelEnabled = v === undefined ? true : !!v; }
  IsMouseWheelEnabled() { return this.mouseWheelEnabled; }
  EnableKeyboard(v) { this.keyboardEnabled = v === undefined ? true : !!v; }
  IsKeyboardEnabled() { return this.keyboardEnabled; }
  SetPropagateKeyboardInput(v) { this.propagateKeyboard = !!v; }
  GetPropagateKeyboardInput() { return this.propagateKeyboard; }
  EnableGamePadButton() {}
  EnableGamePadStick() {}
  SetHitRectInsets(l, r, t, b) { this.hitInsets = [num(l), num(r), num(t), num(b)]; }
  GetHitRectInsets() { return multi(...this.hitInsets); }
  IsMouseMotionFocus() { return this.world.mouseFocus === this; }
  RegisterForDrag(...buttons) {
    this.dragButtons = new Set(buttons.filter(Boolean).map((b) => normalizeDragButton(b)));
  }

  // ---- events
  RegisterEvent(ev) {
    if (typeof ev !== 'string' || !ev) throw new ApiError(`${this.objectType}:RegisterEvent(): Usage: RegisterEvent("event")`);
    this.events.add(ev); this.unitFilters.delete(ev); this.world.registerEvent(this, ev);
    return true;
  }
  RegisterUnitEvent(ev, ...units) {
    this.RegisterEvent(ev);
    this.unitFilters.set(ev, units.filter(Boolean));
    return true;
  }
  UnregisterEvent(ev) { this.events.delete(ev); this.unitFilters.delete(ev); this.world.unregisterEvent(this, ev); }
  UnregisterAllEvents() { for (const ev of [...this.events]) this.UnregisterEvent(ev); }
  IsEventRegistered(ev) { return this.events.has(ev); }
  RegisterAllEvents() { this.world.warnOnce('allevents', 'RegisterAllEvents is ignored by the emulator'); }

  // ---- moving / sizing
  SetMovable(v) { this.movable = !!v; }
  IsMovable() { return this.movable; }
  SetResizable(v) { this.resizable = !!v; }
  IsResizable() { return this.resizable; }
  SetResizeBounds(minW, minH, maxW, maxH) { this.resizeBounds = [num(minW), num(minH), num(maxW), num(maxH)]; }
  GetResizeBounds() { return multi(...this.resizeBounds); }
  SetMinResize() { throw new ApiError('Frame:SetMinResize() was removed from the client; use SetResizeBounds(minW, minH[, maxW, maxH])'); }
  SetMaxResize() { throw new ApiError('Frame:SetMaxResize() was removed from the client; use SetResizeBounds(minW, minH, maxW, maxH)'); }
  StartMoving() {
    if (!this.movable) throw new ApiError(`${this.objectType}:StartMoving(): Frame '${this.debugName()}' is not movable`);
    this.world.startMoving(this);
  }
  StartSizing(point) {
    if (!this.resizable) throw new ApiError(`${this.objectType}:StartSizing(): Frame '${this.debugName()}' is not resizable`);
    this.world.startSizing(this, point ? String(point).toUpperCase() : 'BOTTOMRIGHT');
  }
  StopMovingOrSizing() { this.world.stopMovingOrSizing(this); }
  IsDragging() { return this.world.dragState && this.world.dragState.started && this.world.dragState.frame === this; }
  SetUserPlaced(v) { this.userPlaced = !!v; }
  IsUserPlaced() { return this.userPlaced; }
  SetDontSavePosition() {}
  SetClampedToScreen(v) { this.clampedToScreen = !!v; this.touchGeometry(); }
  IsClampedToScreen() { return this.clampedToScreen; }
  SetClampRectInsets(l, r, t, b) { this.clampInsets = [num(l), num(r), num(t), num(b)]; this.touchGeometry(); }
  GetClampRectInsets() { return multi(...this.clampInsets); }

  // ---- misc
  SetID(id) { this.frameId = num(id); }
  GetID() { return this.frameId; }
  SetAttribute(k, v) { this.attributes[k] = v; this.fire('OnAttributeChanged', k, v); }
  GetAttribute(k) { return this.attributes[k]; }
  SetClipsChildren(v) { this.clipsChildren = !!v; }
  DoesClipChildren() { return this.clipsChildren; }
  SetFlattensRenderLayers() {}
  SetIsFrameBuffer() {}
  SetFrameBuffer() {}
  SetHyperlinksEnabled() {}
  SetHyperlinkPropagateToParent() {}
  GetBoundsRect() { return this.GetRect(); }
  SetShadowlessFont() {}
  ExecuteAttribute() { return false; }
  GetFrameRef() { return undefined; }
  SetWindow() {}
  LockHighlight() { this.lockedHighlight = true; }
  UnlockHighlight() { this.lockedHighlight = false; }
}

export function normalizeDragButton(b) {
  const s = String(b);
  if (/^any/i.test(s)) return 'Any';
  return s.replace(/(Up|Down)$/, '');
}

// ------------------------------------------------------------------------------------------------ Backdrop
// Installed on frames that inherit "BackdropTemplate" (the modern client only exposes these via the template).
export const BackdropMethods = {
  SetBackdrop(self, info) {
    if (info === undefined || info === null) { self.backdrop = null; return; }
    const prev = self.backdrop || {};
    self.backdrop = { info, color: prev.color || [1, 1, 1, 1], borderColor: prev.borderColor || [1, 1, 1, 1] };
  },
  GetBackdrop(self) { return self.backdrop ? self.backdrop.info : undefined; },
  ApplyBackdrop(self) {
    const info = self.world.vm.getField(self, 'backdropInfo');
    if (info) BackdropMethods.SetBackdrop(self, info);
    const c = self.world.vm.getField(self, 'backdropColor');
    if (c && self.backdrop) self.backdrop.color = [num(c.r, 1), num(c.g, 1), num(c.b, 1), num(self.world.vm.getField(self, 'backdropColorAlpha'), num(c.a, 1))];
    const bc = self.world.vm.getField(self, 'backdropBorderColor');
    if (bc && self.backdrop) self.backdrop.borderColor = [num(bc.r, 1), num(bc.g, 1), num(bc.b, 1), num(self.world.vm.getField(self, 'backdropBorderColorAlpha'), num(bc.a, 1))];
  },
  ClearBackdrop(self) { self.backdrop = null; },
  SetBackdropColor(self, r, g, b, a) { if (self.backdrop) self.backdrop.color = [num(r, 1), num(g, 1), num(b, 1), num(a, 1)]; },
  GetBackdropColor(self) { return self.backdrop ? multi(...self.backdrop.color) : undefined; },
  SetBackdropBorderColor(self, r, g, b, a) { if (self.backdrop) self.backdrop.borderColor = [num(r, 1), num(g, 1), num(b, 1), num(a, 1)]; },
  GetBackdropBorderColor(self) { return self.backdrop ? multi(...self.backdrop.borderColor) : undefined; },
  OnBackdropLoaded(self) { BackdropMethods.ApplyBackdrop(self); },
  OnBackdropSizeChanged() {},
  HasBackdropInfo(self, info) { return !!self.backdrop && self.backdrop.info === info; },
};

// ------------------------------------------------------------------------------------------------ Button
const BUTTON_SCRIPTS = [...FRAME_SCRIPTS, 'OnClick', 'PreClick', 'PostClick', 'OnDoubleClick'];

export class Button extends Frame {
  static luaType = 'Button';
  static validScripts = BUTTON_SCRIPTS;
  static mouseByDefault = true;
  constructor(world, name, parent) {
    super(world, name, parent);
    this.enabled = true;
    this.buttonState = 'NORMAL';
    this.stateLocked = false;
    this.clickRegs = new Set(['LeftButtonUp']);
    this.fontString = null;
    this.fonts = { normal: null, highlight: null, disabled: null };
    this.normalTexture = null; this.pushedTexture = null; this.highlightTexture = null; this.disabledTexture = null;
    this.pushedTextOffset = [0, 0];
    this.motionWhileDisabled = false;
  }

  // text
  ensureFontString() {
    if (!this.fontString) {
      const fs = new FontString(this.world, this.name ? `${this.name}Text` : null, this, 'OVERLAY');
      fs.SetPoint('CENTER', this, 'CENTER', 0, 0);
      this.fontString = fs;
      if (this.name) this.world.vm.setGlobal(`${this.name}Text`, fs);
    }
    this.updateTextFont();
    return this.fontString;
  }
  currentFont() {
    if (!this.enabled && this.fonts.disabled) return this.fonts.disabled;
    if (this.world.mouseFocus === this && this.enabled && this.fonts.highlight) return this.fonts.highlight;
    return this.fonts.normal;
  }
  updateTextFont() {
    if (!this.fontString) return;
    const f = this.currentFont();
    if (f && this.fontString.fontObject !== f && !this.fontString.font) { this.fontString.fontObject = f; this.touchGeometry(); }
    const off = this.buttonState === 'PUSHED' ? this.pushedTextOffset : [0, 0];
    const p = this.fontString.points.find((q) => q.point === 'CENTER' && q.rel === this);
    if (p && (p.x !== off[0] || p.y !== off[1])) { p.x = off[0]; p.y = off[1]; this.touchGeometry(); }
  }
  SetText(t) {
    const fs = this.ensureFontString();
    if (!fs.hasFont()) {
      this.world.warnOnce(`btn-nofont:${this.debugName()}`, `${this.objectType}:SetText() on '${this.debugName()}' without a font object: the client will not draw this text (call SetNormalFontObject). Emulator falls back to GameFontNormal.`);
      fs.fontObject = this.world.fontObject('GameFontNormal');
    }
    fs.SetText(t);
  }
  GetText() { return this.fontString && this.fontString.text !== '' ? this.fontString.text : undefined; }
  GetFontString() { return this.fontString || undefined; }
  SetFontString(fs) {
    if (!(fs instanceof FontString)) throw new ApiError('Button:SetFontString(): argument must be a FontString');
    this.fontString = fs;
    if (!fs.points.length) fs.SetPoint('CENTER', this, 'CENTER', 0, 0);
  }
  GetTextWidth() { return this.fontString ? this.fontString.GetStringWidth() : 0; }
  GetTextHeight() { return this.fontString ? this.fontString.GetStringHeight() : 0; }
  setFontObj(kind, obj) {
    const f = typeof obj === 'string' ? this.world.fontObject(obj) : obj;
    if (obj !== undefined && !f) throw new ApiError(`Button:Set${kind[0].toUpperCase()}${kind.slice(1)}FontObject(): unknown font object '${obj}'`);
    this.fonts[kind] = f || null;
    this.updateTextFont();
  }
  SetNormalFontObject(o) { this.setFontObj('normal', o); }
  GetNormalFontObject() { return this.fonts.normal || undefined; }
  SetHighlightFontObject(o) { this.setFontObj('highlight', o); }
  GetHighlightFontObject() { return this.fonts.highlight || undefined; }
  SetDisabledFontObject(o) { this.setFontObj('disabled', o); }
  GetDisabledFontObject() { return this.fonts.disabled || undefined; }
  SetPushedTextOffset(x, y) { this.pushedTextOffset = [num(x), num(y)]; }
  GetPushedTextOffset() { return multi(...this.pushedTextOffset); }

  // state textures
  stateTexture(kind, asset, layer, blend) {
    const key = `${kind}Texture`;
    if (asset instanceof Texture) {
      this[key] = asset;
      if (asset.parent !== this) asset.SetParent(this);
      if (!asset.points.length) asset.SetAllPoints(this);
      if (kind === 'highlight') asset.SetDrawLayer('HIGHLIGHT');
      asset.buttonStateKind = kind;
      return;
    }
    if (asset === undefined || asset === null || asset === '') {
      if (this[key]) { this[key].tex = null; }
      return;
    }
    if (!this[key]) {
      const t = new Texture(this.world, null, this, layer);
      t.SetAllPoints(this);
      t.buttonStateKind = kind;
      this[key] = t;
    }
    if (typeof asset === 'number' || typeof asset === 'string') this[key].SetTexture(asset);
    if (blend) this[key].SetBlendMode(blend);
  }
  SetNormalTexture(a) { this.stateTexture('normal', a, 'ARTWORK'); }
  GetNormalTexture() { return this.normalTexture || undefined; }
  SetPushedTexture(a) { this.stateTexture('pushed', a, 'ARTWORK'); }
  GetPushedTexture() { return this.pushedTexture || undefined; }
  SetDisabledTexture(a) { this.stateTexture('disabled', a, 'ARTWORK'); }
  GetDisabledTexture() { return this.disabledTexture || undefined; }
  SetHighlightTexture(a, blend) { this.stateTexture('highlight', a, 'HIGHLIGHT', blend === undefined ? 'ADD' : blend); }
  GetHighlightTexture() { return this.highlightTexture || undefined; }
  atlasState(kind, atlas, layer) {
    this.stateTexture(kind, '', layer);
    if (!this[`${kind}Texture`]) { const t = new Texture(this.world, null, this, layer); t.SetAllPoints(this); t.buttonStateKind = kind; this[`${kind}Texture`] = t; }
    this[`${kind}Texture`].SetAtlas(atlas);
  }
  SetNormalAtlas(a) { this.atlasState('normal', a, 'ARTWORK'); }
  SetPushedAtlas(a) { this.atlasState('pushed', a, 'ARTWORK'); }
  SetDisabledAtlas(a) { this.atlasState('disabled', a, 'ARTWORK'); }
  SetHighlightAtlas(a, blend) { this.atlasState('highlight', a, 'HIGHLIGHT'); if (blend) this.highlightTexture.SetBlendMode(blend); }
  ClearNormalTexture() { if (this.normalTexture) this.normalTexture.tex = null; }
  ClearPushedTexture() { if (this.pushedTexture) this.pushedTexture.tex = null; }
  ClearDisabledTexture() { if (this.disabledTexture) this.disabledTexture.tex = null; }
  ClearHighlightTexture() { if (this.highlightTexture) this.highlightTexture.tex = null; }

  /** Whether a state texture should currently draw (normal/pushed/disabled swap like the client). */
  stateTextureVisible(t) {
    const kind = t.buttonStateKind;
    if (!kind || kind === 'highlight') return true;
    const hasDisabled = this.disabledTexture && this.disabledTexture.tex;
    const hasPushed = this.pushedTexture && this.pushedTexture.tex;
    let want;
    if (!this.enabled && hasDisabled) want = 'disabled';
    else if (this.buttonState === 'PUSHED' && hasPushed) want = 'pushed';
    else want = 'normal';
    return kind === want;
  }

  // enable / click
  Enable() { this.SetEnabled(true); }
  Disable() { this.SetEnabled(false); }
  SetEnabled(v) {
    v = !!v;
    if (this.enabled === v) return;
    this.enabled = v;
    if (!v && !this.stateLocked) this.buttonState = 'NORMAL';
    this.updateTextFont();
    this.fire(v ? 'OnEnable' : 'OnDisable');
  }
  IsEnabled() { return this.enabled; }
  SetMotionScriptsWhileDisabled(v) { this.motionWhileDisabled = !!v; }
  GetMotionScriptsWhileDisabled() { return this.motionWhileDisabled; }
  RegisterForClicks(...regs) {
    this.clickRegs = new Set();
    for (const r of regs) if (r) this.clickRegs.add(r);
  }
  RegisterForMouse() {}
  wantsClick(button, down) {
    const r = this.clickRegs;
    if (r.has(down ? 'AnyDown' : 'AnyUp')) return true;
    return r.has(`${button}${down ? 'Down' : 'Up'}`);
  }
  Click(button, down) {
    if (!this.enabled) return;
    this.doClick(button || 'LeftButton', !!down);
  }
  doClick(button, down) {
    this.fire('PreClick', button, down);
    this.onClickInternal(button, down);
    this.fire('OnClick', button, down);
    this.fire('PostClick', button, down);
  }
  onClickInternal() {}
  GetButtonState() { return this.buttonState; }
  SetButtonState(s, lock) {
    this.buttonState = String(s).toUpperCase() === 'PUSHED' ? 'PUSHED' : 'NORMAL';
    this.stateLocked = !!lock;
    this.updateTextFont();
  }
  IsDown() { return this.buttonState === 'PUSHED'; }
  SetFormattedText() { /* replaced by a Lua implementation in the prelude bindings */ }
}

export class CheckButton extends Button {
  static luaType = 'CheckButton';
  constructor(world, name, parent) {
    super(world, name, parent);
    this.checked = false;
    this.checkedTexture = null; this.disabledCheckedTexture = null;
  }
  SetChecked(v) { this.checked = !!v; }
  GetChecked() { return this.checked; }
  SetCheckedTexture(a) { this.stateTexture('checked', a, 'OVERLAY'); }
  GetCheckedTexture() { return this.checkedTexture || undefined; }
  SetDisabledCheckedTexture(a) { this.stateTexture('disabledChecked', a, 'OVERLAY'); }
  GetDisabledCheckedTexture() { return this.disabledCheckedTexture || undefined; }
  onClickInternal() { this.checked = !this.checked; }
  stateTextureVisible(t) {
    if (t.buttonStateKind === 'checked') return this.checked && (this.enabled || !(this.disabledCheckedTexture && this.disabledCheckedTexture.tex));
    if (t.buttonStateKind === 'disabledChecked') return this.checked && !this.enabled;
    return super.stateTextureVisible(t);
  }
}

// ------------------------------------------------------------------------------------------------ StatusBar
export class StatusBar extends Frame {
  static luaType = 'StatusBar';
  static validScripts = [...FRAME_SCRIPTS, 'OnValueChanged', 'OnMinMaxChanged'];
  constructor(world, name, parent) {
    super(world, name, parent);
    this.min = 0; this.max = 1; this.value = 0;
    this.orientation = 'HORIZONTAL';
    this.reverseFill = false;
    this.fillStyle = 'STANDARD';
    this.barTexture = null;
    this.barColor = null;
  }
  fraction() {
    const range = this.max - this.min;
    if (range <= 0) return 0;
    return Math.max(0, Math.min(1, (this.value - this.min) / range));
  }
  installBar(t) {
    const bar = this;
    t.layoutOverride = function barLayout() {
      const r = bar.rect(); if (!r) return null;
      const f = bar.fraction();
      if (bar.orientation === 'VERTICAL') {
        const h = r.h * f;
        if (bar.fillStyle === 'CENTER') return { l: r.l, b: r.b + (r.h - h) / 2, w: r.w, h };
        return bar.reverseFill || bar.fillStyle === 'REVERSE' ? { l: r.l, b: r.b + r.h - h, w: r.w, h } : { l: r.l, b: r.b, w: r.w, h };
      }
      const w = r.w * f;
      if (bar.fillStyle === 'CENTER') return { l: r.l + (r.w - w) / 2, b: r.b, w, h: r.h };
      return bar.reverseFill || bar.fillStyle === 'REVERSE' ? { l: r.l + r.w - w, b: r.b, w, h: r.h } : { l: r.l, b: r.b, w, h: r.h };
    };
    t.layoutDependsOn = (target, seen) => bar.dependsOn(target, seen);
    t.barOwner = this;
    if (this.barColor) t.vertexColor = this.barColor.slice();
    this.barTexture = t;
  }
  SetStatusBarTexture(asset, layer) {
    if (asset instanceof Texture) { this.installBar(asset); return; }
    if (!this.barTexture) this.installBar(new Texture(this.world, null, this, layer || 'ARTWORK'));
    if (asset !== undefined) this.barTexture.SetTexture(asset);
  }
  SetStatusBarAtlas(atlas) { if (!this.barTexture) this.installBar(new Texture(this.world, null, this, 'ARTWORK')); this.barTexture.SetAtlas(atlas); }
  GetStatusBarTexture() { return this.barTexture || undefined; }
  SetStatusBarColor(r, g, b, a) {
    this.barColor = [num(r, 1), num(g, 1), num(b, 1), num(a, 1)];
    if (this.barTexture) this.barTexture.vertexColor = this.barColor.slice();
  }
  GetStatusBarColor() { return multi(...(this.barColor || [1, 1, 1, 1])); }
  SetStatusBarDesaturated(v) { if (this.barTexture) this.barTexture.SetDesaturated(v); }
  SetMinMaxValues(mn, mx) {
    if (typeof mn !== 'number' || typeof mx !== 'number') throw new ApiError('Usage: StatusBar:SetMinMaxValues(min, max)');
    if (mn > mx) throw new ApiError('StatusBar:SetMinMaxValues(): min must be <= max');
    this.min = mn; this.max = mx;
    const v = Math.max(mn, Math.min(mx, this.value));
    this.fire('OnMinMaxChanged', mn, mx);
    if (v !== this.value) { this.value = v; this.fire('OnValueChanged', v); }
    this.touchGeometry();
  }
  GetMinMaxValues() { return multi(this.min, this.max); }
  SetValue(v) {
    if (typeof v !== 'number') throw new ApiError('Usage: StatusBar:SetValue(value)');
    const nv = Math.max(this.min, Math.min(this.max, v));
    if (nv !== this.value) { this.value = nv; this.touchGeometry(); this.fire('OnValueChanged', nv); }
  }
  GetValue() { return this.value; }
  SetOrientation(o) { this.orientation = String(o).toUpperCase(); this.touchGeometry(); }
  GetOrientation() { return this.orientation; }
  SetReverseFill(v) { this.reverseFill = !!v; this.touchGeometry(); }
  GetReverseFill() { return this.reverseFill; }
  SetFillStyle(s) { this.fillStyle = String(s).toUpperCase(); this.touchGeometry(); }
  GetFillStyle() { return this.fillStyle; }
  SetRotatesTexture() {}
  GetRotatesTexture() { return false; }
  SetSmoothedValue(v) { this.SetValue(v); }
}

// ------------------------------------------------------------------------------------------------ Slider
export class Slider extends Frame {
  static luaType = 'Slider';
  static validScripts = [...FRAME_SCRIPTS, 'OnValueChanged', 'OnMinMaxChanged'];
  static mouseByDefault = true;
  constructor(world, name, parent) {
    super(world, name, parent);
    this.min = 0; this.max = 0; this.value = 0; this.step = 0;
    this.orientation = 'VERTICAL';
    this.obeyStep = false;
    this.thumb = null;
    this.enabled = true;
  }
  fraction() { const r = this.max - this.min; return r > 0 ? (this.value - this.min) / r : 0; }
  SetThumbTexture(asset, layer) {
    if (asset instanceof Texture) this.thumb = asset;
    else {
      if (!this.thumb) this.thumb = new Texture(this.world, null, this, layer || 'ARTWORK');
      if (asset !== undefined) this.thumb.SetTexture(asset);
    }
    const s = this;
    const t = this.thumb;
    if (!t.width) { t.width = 32; t.height = 32; }
    t.layoutOverride = function thumbLayout() {
      const r = s.rect(); if (!r) return null;
      const sc = t.effectiveScale();
      const tw = t.width * sc; const th = t.height * sc;
      const f = s.fraction();
      if (s.orientation === 'HORIZONTAL') return { l: r.l + (r.w - tw) * f, b: r.b + r.h / 2 - th / 2, w: tw, h: th };
      return { l: r.l + r.w / 2 - tw / 2, b: r.b + r.h - th - (r.h - th) * f, w: tw, h: th };
    };
    t.layoutDependsOn = (target, seen) => s.dependsOn(target, seen);
  }
  SetThumbAtlas(atlas) { this.SetThumbTexture(); this.thumb.SetAtlas(atlas); }
  GetThumbTexture() { return this.thumb || undefined; }
  SetMinMaxValues(mn, mx) {
    if (typeof mn !== 'number' || typeof mx !== 'number') throw new ApiError('Usage: Slider:SetMinMaxValues(min, max)');
    this.min = mn; this.max = mx;
    this.fire('OnMinMaxChanged', mn, mx);
    const v = Math.max(mn, Math.min(mx, this.value));
    if (v !== this.value) { this.value = v; this.fire('OnValueChanged', v, false); }
    this.touchGeometry();
  }
  GetMinMaxValues() { return multi(this.min, this.max); }
  setValueInternal(v, userInput) {
    let nv = Math.max(this.min, Math.min(this.max, v));
    if (userInput && this.obeyStep && this.step > 0) nv = this.min + Math.round((nv - this.min) / this.step) * this.step;
    if (nv !== this.value) { this.value = nv; this.touchGeometry(); this.fire('OnValueChanged', nv, userInput); }
  }
  SetValue(v, treatAsMouseEvent) {
    if (typeof v !== 'number') throw new ApiError('Usage: Slider:SetValue(value)');
    this.setValueInternal(v, !!treatAsMouseEvent);
  }
  GetValue() { return this.value; }
  SetValueStep(s) { this.step = num(s); }
  GetValueStep() { return this.step; }
  SetObeyStepOnDrag(v) { this.obeyStep = !!v; }
  GetObeyStepOnDrag() { return this.obeyStep; }
  SetStepsPerPage() {}
  GetStepsPerPage() { return 1; }
  SetOrientation(o) { this.orientation = String(o).toUpperCase(); this.touchGeometry(); }
  GetOrientation() { return this.orientation; }
  Enable() { this.enabled = true; }
  Disable() { this.enabled = false; }
  SetEnabled(v) { this.enabled = !!v; }
  IsEnabled() { return this.enabled; }
  /** Set value from the cursor (screen units). */
  valueFromCursor(x, y) {
    const r = this.rect(); if (!r) return;
    let f;
    const t = this.thumb; const sc = this.effectiveScale();
    const tw = t ? t.width * sc : 0; const th = t ? t.height * sc : 0;
    if (this.orientation === 'HORIZONTAL') f = (x - r.l - tw / 2) / Math.max(1e-6, r.w - tw);
    else f = (r.b + r.h - y - th / 2) / Math.max(1e-6, r.h - th);
    f = Math.max(0, Math.min(1, f));
    this.setValueInternal(this.min + f * (this.max - this.min), true);
  }
}

// ------------------------------------------------------------------------------------------------ EditBox
export class EditBox extends Frame {
  static luaType = 'EditBox';
  static validScripts = [...FRAME_SCRIPTS, 'OnEnterPressed', 'OnEscapePressed', 'OnTextChanged', 'OnTextSet', 'OnEditFocusGained',
    'OnEditFocusLost', 'OnTabPressed', 'OnSpacePressed', 'OnCursorChanged', 'OnInputLanguageChanged', 'OnArrowPressed', 'OnCharComposition'];
  static mouseByDefault = true;
  constructor(world, name, parent) {
    super(world, name, parent);
    this.text = '';
    this.autoFocus = true;
    this.maxLetters = 0; this.numeric = false; this.multiLine = false; this.password = false;
    this.fontObject = null; this.font = null; this.textColor = null; this.justifyH = 'LEFT';
    this.textInsets = [0, 0, 0, 0];
    this.enabled = true;
    this.cursor = 0;
    this.history = [];
  }
  hasFocus() { return this.world.focusedEditBox === this; }
  setTextInternal(s, userInput) {
    if (this.numeric) s = s.replace(/[^0-9]/g, '');
    if (this.maxLetters > 0) s = [...s].slice(0, this.maxLetters).join('');
    if (s === this.text) return;
    this.text = s; this.cursor = s.length;
    this.fire('OnTextChanged', userInput);
  }
  SetText(t) { this.setTextInternal(luaToString(t), false); this.fire('OnTextSet'); }
  GetText() { return this.text; }
  Insert(t) { this.setTextInternal(this.text + luaToString(t), false); }
  GetNumber() { const n = parseFloat(this.text); return Number.isNaN(n) ? 0 : n; }
  SetNumber(n) { this.SetText(luaToString(n)); }
  SetFocus() { this.world.setEditFocus(this); }
  ClearFocus() { if (this.hasFocus()) this.world.setEditFocus(null); }
  HasFocus() { return this.hasFocus(); }
  SetAutoFocus(v) { this.autoFocus = !!v; }
  IsAutoFocus() { return this.autoFocus; }
  SetMaxLetters(n) { this.maxLetters = num(n); }
  GetMaxLetters() { return this.maxLetters; }
  SetMaxBytes() {}
  SetNumeric(v) { this.numeric = !!v; }
  IsNumeric() { return this.numeric; }
  SetMultiLine(v) { this.multiLine = !!v; }
  IsMultiLine() { return this.multiLine; }
  SetPassword(v) { this.password = !!v; }
  IsPassword() { return this.password; }
  SetFontObject(o) {
    const f = typeof o === 'string' ? this.world.fontObject(o) : o;
    if (!f) throw new ApiError(`EditBox:SetFontObject(): unknown font object '${o}'`);
    this.fontObject = f;
  }
  GetFontObject() { return this.fontObject || undefined; }
  SetFont(path, size, flags) { this.font = { path, size: num(size, 12), flags: flags || '' }; return true; }
  GetFont() { const f = this.font || (this.fontObject ? { path: this.fontObject.fontPath, size: this.fontObject.fontSize, flags: this.fontObject.fontFlags } : null); return f ? multi(f.path, f.size, f.flags) : undefined; }
  SetTextColor(r, g, b, a) { this.textColor = [num(r, 1), num(g, 1), num(b, 1), num(a, 1)]; }
  GetTextColor() { return multi(...(this.textColor || (this.fontObject ? this.fontObject.textColor : [1, 1, 1, 1]))); }
  SetJustifyH(j) { this.justifyH = String(j).toUpperCase(); }
  GetJustifyH() { return this.justifyH; }
  SetJustifyV() {}
  SetTextInsets(l, r, t, b) { this.textInsets = [num(l), num(r), num(t), num(b)]; }
  GetTextInsets() { return multi(...this.textInsets); }
  HighlightText() {}
  ClearHighlightText() {}
  SetCursorPosition(p) { this.cursor = Math.max(0, Math.min(this.text.length, num(p))); }
  GetCursorPosition() { return this.cursor; }
  SetBlinkSpeed() {}
  SetCountInvisibleLetters() {}
  SetHistoryLines() {}
  AddHistoryLine(l) { this.history.push(l); }
  SetAltArrowKeyMode() {}
  SetSecureText() {}
  GetNumLetters() { return [...this.text].length; }
  Enable() { this.enabled = true; this.fire('OnEnable'); }
  Disable() { this.enabled = false; this.ClearFocus(); this.fire('OnDisable'); }
  SetEnabled(v) { if (v) this.Enable(); else this.Disable(); }
  IsEnabled() { return this.enabled; }
  SetShadowOffset() {}
  SetShadowColor() {}
  SetSpacing() {}
  IsInIMECompositionMode() { return false; }
}

// ------------------------------------------------------------------------------------------------ Cooldown
export class Cooldown extends Frame {
  static luaType = 'Cooldown';
  static validScripts = [...FRAME_SCRIPTS, 'OnCooldownDone'];
  constructor(world, name, parent) {
    super(world, name, parent);
    this.start = 0; this.duration = 0; this.reverse = false; this.drawSwipe = true; this.drawEdge = false;
    this.swipeColor = [0, 0, 0, 0.8]; this.hideNumbers = false; this.paused = false;
  }
  SetCooldown(start, duration) { this.start = num(start); this.duration = num(duration); this.done = false; }
  SetCooldownDuration(duration) { this.start = this.world.time; this.duration = num(duration); this.done = false; }
  SetCooldownUNIX(start, duration) { this.SetCooldown(start, duration); }
  Clear() { this.duration = 0; }
  GetCooldownTimes() { return multi(this.start * 1000, this.duration * 1000); }
  GetCooldownDuration() { return this.duration * 1000; }
  SetReverse(v) { this.reverse = !!v; }
  GetReverse() { return this.reverse; }
  SetDrawSwipe(v) { this.drawSwipe = !!v; }
  SetDrawEdge(v) { this.drawEdge = !!v; }
  SetDrawBling() {}
  SetSwipeColor(r, g, b, a) { this.swipeColor = [num(r), num(g), num(b), num(a, 1)]; }
  SetSwipeTexture() {}
  SetEdgeTexture() {}
  SetBlingTexture() {}
  SetHideCountdownNumbers(v) { this.hideNumbers = !!v; }
  SetCountdownFont() {}
  SetUseCircularEdge() {}
  SetEdgeScale() {}
  Pause() { this.paused = true; }
  Resume() { this.paused = false; }
  IsPaused() { return this.paused; }
  progress() {
    if (this.duration <= 0) return null;
    const p = (this.world.time - this.start) / this.duration;
    return p >= 1 ? null : Math.max(0, p);
  }
}

// ------------------------------------------------------------------------------------------------ ScrollFrame
export class ScrollFrame extends Frame {
  static luaType = 'ScrollFrame';
  static validScripts = [...FRAME_SCRIPTS, 'OnVerticalScroll', 'OnHorizontalScroll', 'OnScrollRangeChanged'];
  constructor(world, name, parent) {
    super(world, name, parent);
    this.scrollChild = null; this.hScroll = 0; this.vScroll = 0;
    this.clipsChildren = true;
  }
  SetScrollChild(child) {
    if (!(child instanceof Frame)) throw new ApiError('ScrollFrame:SetScrollChild(): argument must be a frame');
    if (this.scrollChild) { this.scrollChild.layoutOverride = null; }
    this.scrollChild = child;
    if (child.parent !== this) child.SetParent(this);
    const sf = this;
    child.layoutOverride = function scrollChildLayout() {
      const r = sf.rect(); if (!r) return null;
      const s = child.effectiveScale();
      const w = (child.width || r.w / s) * s; const h = child.height * s;
      return { l: r.l - sf.hScroll * s, b: r.b + r.h - h + sf.vScroll * s, w, h };
    };
    child.layoutDependsOn = (target, seen) => sf.dependsOn(target, seen);
    this.touchGeometry();
  }
  GetScrollChild() { return this.scrollChild || undefined; }
  SetVerticalScroll(v) { this.vScroll = num(v); this.touchGeometry(); this.fire('OnVerticalScroll', this.vScroll); }
  GetVerticalScroll() { return this.vScroll; }
  SetHorizontalScroll(v) { this.hScroll = num(v); this.touchGeometry(); this.fire('OnHorizontalScroll', this.hScroll); }
  GetHorizontalScroll() { return this.hScroll; }
  GetVerticalScrollRange() {
    if (!this.scrollChild) return 0;
    return Math.max(0, this.scrollChild.GetHeight() - this.GetHeight());
  }
  GetHorizontalScrollRange() {
    if (!this.scrollChild) return 0;
    return Math.max(0, this.scrollChild.GetWidth() - this.GetWidth());
  }
  UpdateScrollChildRect() { this.touchGeometry(); }
}

// ------------------------------------------------------------------------------------------------ Models (placeholder render)
export class ModelBase extends Frame {
  static luaType = 'Model';
  static validScripts = [...FRAME_SCRIPTS, 'OnModelLoaded', 'OnAnimFinished', 'OnAnimStarted', 'OnModelCleared'];
  static permissive = true;
  constructor(world, name, parent) {
    super(world, name, parent);
    this.model = null; // { kind, id }
    this.animation = 0; this.facing = 0; this.camDistance = 1; this.portraitZoom = 0;
    this.modelScale = 1; this.position = [0, 0, 0];
  }
  setModel(kind, id) { this.model = { kind, id }; this.world.queueModelLoaded(this); }
  SetDisplayInfo(id) { this.setModel('display', id); }
  GetDisplayInfo() { return this.model && this.model.kind === 'display' ? this.model.id : 0; }
  SetCreature(id) { this.setModel('creature', id); }
  SetUnit(unit) { this.setModel('unit', unit); }
  SetModel(path) { this.setModel('file', path); }
  SetModelByFileID(id) { this.setModel('file', id); }
  GetModelFileID() { return this.model && this.model.kind === 'file' ? this.model.id : undefined; }
  ClearModel() { this.model = null; this.fire('OnModelCleared'); }
  SetAnimation(a) { this.animation = num(a); }
  SetSequence(a) { this.animation = num(a); }
  GetAnimation() { return this.animation; }
  HasAnimation() { return true; }
  SetFacing(f) { this.facing = num(f); }
  GetFacing() { return this.facing; }
  SetRotation(r) { this.facing = num(r); }
  SetCamDistanceScale(d) { this.camDistance = num(d, 1); }
  GetCamDistanceScale() { return this.camDistance; }
  SetPortraitZoom(z) { this.portraitZoom = num(z); }
  GetPortraitZoom() { return this.portraitZoom; }
  SetModelScale(s) { this.modelScale = num(s, 1); }
  GetModelScale() { return this.modelScale; }
  SetPosition(x, y, z) { this.position = [num(x), num(y), num(z)]; }
  GetPosition() { return multi(...this.position); }
  SetKeepModelOnHide() {}
  RefreshCamera() {}
  RefreshUnit() {}
  FreezeAnimation() {}
  SetPaused() {}
  IsLoaded() { return !!this.model; }
  placeholderLabel() {
    const m = this.model;
    const what = m ? `${m.kind} ${m.id}` : 'no model';
    return `${this.objectType}: ${what} · anim ${this.animation}`;
  }
}
export class PlayerModel extends ModelBase { static luaType = 'PlayerModel'; }
export class DressUpModel extends PlayerModel { static luaType = 'DressUpModel'; }
export class CinematicModel extends PlayerModel { static luaType = 'CinematicModel'; }

export class ModelSceneActor extends Region {
  // A Region only for scripts/alpha bookkeeping; it is never rendered on its own.
  static luaType = 'ModelSceneActor';
  static validScripts = ['OnModelLoaded', 'OnAnimFinished', 'OnModelLoading', 'OnShow', 'OnHide', 'OnUpdate'];
  static permissive = true;
  constructor(world, scene, tag) {
    super(world, null);
    this.scene = scene; this.tag = tag || null;
    this.parent = scene;
    this.model = null; this.animation = 0; this.yaw = 0; this.actorScale = 1; this.position = [0, 0, 0];
  }
  setModel(kind, id) { this.model = { kind, id }; this.world.queueModelLoaded(this); return true; }
  SetModelByCreatureDisplayID(id) { return this.setModel('display', id); }
  SetModelByFileID(id) { return this.setModel('file', id); }
  SetModelByUnit(unit) { return this.setModel('unit', unit); }
  SetModelByPath(p) { return this.setModel('file', p); }
  ClearModel() { this.model = null; }
  GetModelFileID() { return this.model ? this.model.id : undefined; }
  SetAnimation(a) { this.animation = num(a); }
  GetAnimation() { return this.animation; }
  SetYaw(y) { this.yaw = num(y); }
  GetYaw() { return this.yaw; }
  SetScale(s) { this.actorScale = num(s, 1); }
  GetScale() { return this.actorScale; }
  SetPosition(x, y, z) { this.position = [num(x), num(y), num(z)]; }
  GetPosition() { return multi(...this.position); }
  IsLoaded() { return !!this.model; }
}

export class ModelScene extends Frame {
  static luaType = 'ModelScene';
  static validScripts = [...FRAME_SCRIPTS, 'OnModelLoaded'];
  static permissive = true;
  constructor(world, name, parent) {
    super(world, name, parent);
    this.sceneId = null;
    this.actors = [];
  }
  SetFromModelSceneID(id) { this.sceneId = id; }
  GetModelSceneID() { return this.sceneId; }
  CreateActor(name, template) {
    const a = new ModelSceneActor(this.world, this, null);
    if (template) this.world.warnOnce(`actor-template:${template}`, `ModelScene:CreateActor template '${template}' ignored`);
    this.actors.push(a);
    return a;
  }
  GetActorByTag(tag) {
    let a = this.actors.find((x) => x.tag === tag);
    if (!a) { a = new ModelSceneActor(this.world, this, tag); this.actors.push(a); }
    return a;
  }
  GetNumActors() { return this.actors.length; }
  GetActorAtIndex(i) { return this.actors[i - 1]; }
  ClearScene() { this.actors = []; }
  placeholderLabel() {
    const parts = this.actors.filter((a) => a.shown).map((a) => `${a.tag || 'actor'}=${a.model ? `${a.model.kind} ${a.model.id}` : '-'} anim ${a.animation}`);
    return `ModelScene ${this.sceneId ?? ''}${parts.length ? `: ${parts.join(', ')}` : ''}`;
  }
}

// ------------------------------------------------------------------------------------------------ GameTooltip
export class GameTooltip extends Frame {
  static luaType = 'GameTooltip';
  static validScripts = [...FRAME_SCRIPTS, 'OnTooltipSetItem', 'OnTooltipSetUnit', 'OnTooltipSetSpell', 'OnTooltipCleared', 'OnTooltipAddMoney', 'OnTooltipSetDefaultAnchor'];
  constructor(world, name, parent) {
    super(world, name, parent);
    this.owner = null; this.anchorType = 'ANCHOR_LEFT'; this.anchorOffset = [0, 0];
    this.lines = [];
    this.minWidth = 0; this.padding = 0;
    this.fsLeft = []; this.fsRight = [];
    this.strataExplicit = 'TOOLTIP';
    this.clampedToScreen = true;
    this.shown = false;
    this.backdrop = { info: { bgFile: 'Interface\\Tooltips\\UI-Tooltip-Background', edgeFile: 'Interface\\Tooltips\\UI-Tooltip-Border', edgeSize: 16, insets: { left: 4, right: 4, top: 4, bottom: 4 } }, color: [0.06, 0.06, 0.1, 0.92], borderColor: [0.6, 0.6, 0.6, 1] };
  }
  SetOwner(owner, anchor, x, y) {
    if (!(owner instanceof Region)) throw new ApiError('GameTooltip:SetOwner(): owner must be a frame');
    this.owner = owner;
    this.anchorType = anchor ? String(anchor).toUpperCase() : 'ANCHOR_LEFT';
    this.anchorOffset = [num(x), num(y)];
    this.ClearLines();
  }
  SetAnchorType(anchor, x, y) { this.anchorType = String(anchor).toUpperCase(); this.anchorOffset = [num(x), num(y)]; this.relayout(); }
  GetAnchorType() { return this.anchorType; }
  GetOwner() { return this.owner || undefined; }
  IsOwned(f) { return this.owner === f; }
  ClearLines() { this.lines = []; this.relayout(); this.fire('OnTooltipCleared'); }
  NumLines() { return this.lines.length; }
  SetText(text, r, g, b, a, wrap) {
    this.lines = [];
    this.lines.push({ left: luaToString(text), lc: [num(r, 1), num(g, 1), num(b, 1), num(a, 1)], wrap: !!wrap, header: true });
    this.relayout();
  }
  AddLine(text, r, g, b, wrap) {
    this.lines.push({ left: luaToString(text), lc: [num(r, 1), num(g, 0.82), num(b, 0), 1], wrap: !!wrap });
    this.relayout();
  }
  AddDoubleLine(lt, rt, lr, lg, lb, rr, rg, rb) {
    this.lines.push({ left: luaToString(lt), right: luaToString(rt), lc: [num(lr, 1), num(lg, 0.82), num(lb, 0), 1], rc: [num(rr, 1), num(rg, 0.82), num(rb, 0), 1] });
    this.relayout();
  }
  AppendText(t) { if (this.lines[0]) { this.lines[0].left += luaToString(t); this.relayout(); } }
  AddTexture(path) { const l = this.lines[this.lines.length - 1]; if (l) { l.left = `|T${path}:0|t ${l.left}`; this.relayout(); } }
  SetMinimumWidth(w) { this.minWidth = num(w); this.relayout(); }
  GetMinimumWidth() { return this.minWidth; }
  SetPadding(r, b) { this.padding = num(r) + num(b) * 0; this.relayout(); }
  SetSpellByID(id) { this.SetText(`Spell #${id}`); return true; }
  SetItemByID(id) { this.SetText(`Item #${id}`); return true; }
  SetHyperlink(link) { this.SetText(String(link)); }
  SetUnit(unit) { this.SetText(`Unit: ${unit}`); }
  SetUnitAura() {}
  GetUnit() { return undefined; }
  GetSpell() { return undefined; }
  GetItem() { return undefined; }
  FadeOut() { this.Hide(); }
  SetBackdropColor(r, g, b, a) { this.backdrop.color = [num(r), num(g), num(b), num(a, 1)]; }
  SetBackdropBorderColor(r, g, b, a) { this.backdrop.borderColor = [num(r), num(g), num(b), num(a, 1)]; }
  ProcessInfo() { return false; }
  SetWidth(w) { super.SetWidth(w); }

  setShown(v) {
    super.setShown(v);
    if (!v) { this.owner = null; }
    else this.relayout();
  }

  relayout() {
    const w = this.world;
    const pad = 10;
    const headerFont = w.fontObject('GameTooltipHeaderText');
    const textFont = w.fontObject('GameTooltipText');
    // Fontstrings are created lazily and reused, named like the client (<Name>TextLeft1 / TextRight1).
    const need = this.lines.length;
    while (this.fsLeft.length < need) {
      const i = this.fsLeft.length + 1;
      const L = new FontString(w, this.name ? `${this.name}TextLeft${i}` : null, this, 'ARTWORK');
      const R = new FontString(w, this.name ? `${this.name}TextRight${i}` : null, this, 'ARTWORK');
      L.fontObject = textFont; R.fontObject = textFont;
      L.justifyH = 'LEFT'; R.justifyH = 'RIGHT';
      if (this.name) { w.vm.setGlobal(L.name, L); w.vm.setGlobal(R.name, R); }
      this.fsLeft.push(L); this.fsRight.push(R);
    }
    let width = this.minWidth;
    const measures = [];
    this.lines.forEach((ln, idx) => {
      const L = this.fsLeft[idx]; const R = this.fsRight[idx];
      L.fontObject = ln.header && idx === 0 ? headerFont : textFont;
      L.text = ln.left; L.textColor = ln.lc; L.shown = true; L.width = 0; L.points = [];
      R.text = ln.right || ''; R.textColor = ln.rc || null; R.shown = !!ln.right; R.width = 0; R.points = [];
      const lw = L.measure(0).width; const rw = ln.right ? R.measure(0).width + 20 : 0;
      measures.push({ lw, rw });
      if (!ln.wrap) width = Math.max(width, lw + rw);
    });
    const wrapWidth = Math.max(width, 200);
    this.lines.forEach((ln, idx) => { if (ln.wrap) width = Math.max(width, Math.min(measures[idx].lw, wrapWidth)); });
    for (let i = need; i < this.fsLeft.length; i++) { this.fsLeft[i].shown = false; this.fsRight[i].shown = false; }
    let y = -pad; let h = pad;
    this.lines.forEach((ln, idx) => {
      const L = this.fsLeft[idx]; const R = this.fsRight[idx];
      if (ln.wrap) L.width = width;
      L.points = [{ point: 'TOPLEFT', rel: this, relPoint: 'TOPLEFT', x: pad, y }];
      if (ln.right) R.points = [{ point: 'TOPRIGHT', rel: this, relPoint: 'TOPRIGHT', x: -pad, y }];
      const lh = L.measure(ln.wrap ? width : 0).height || L.effFont().size;
      y -= lh + 2; h += lh + 2;
    });
    this.width = width + pad * 2;
    this.height = h + pad - 2;
    this.positionByAnchor();
    w.visGen++; w.geomGen++;
  }

  positionByAnchor() {
    const o = this.owner; const a = this.anchorType; const [x, y] = this.anchorOffset;
    if (!o || a === 'ANCHOR_NONE' || a === 'ANCHOR_PRESERVE') return;
    const set = (p, rp) => { this.points = [{ point: p, rel: o, relPoint: rp, x, y }]; };
    switch (a) {
      case 'ANCHOR_RIGHT': set('BOTTOMLEFT', 'TOPRIGHT'); break;
      case 'ANCHOR_LEFT': set('BOTTOMRIGHT', 'TOPLEFT'); break;
      case 'ANCHOR_TOP': set('BOTTOM', 'TOP'); break;
      case 'ANCHOR_BOTTOM': set('TOP', 'BOTTOM'); break;
      case 'ANCHOR_TOPLEFT': set('BOTTOMLEFT', 'TOPLEFT'); break;
      case 'ANCHOR_TOPRIGHT': set('BOTTOMRIGHT', 'TOPRIGHT'); break;
      case 'ANCHOR_BOTTOMLEFT': set('TOPRIGHT', 'BOTTOMLEFT'); break;
      case 'ANCHOR_BOTTOMRIGHT': set('TOPLEFT', 'BOTTOMRIGHT'); break;
      case 'ANCHOR_CURSOR': case 'ANCHOR_CURSOR_RIGHT': case 'ANCHOR_CURSOR_LEFT': {
        const s = this.effectiveScale(); const c = this.world.cursor;
        this.points = [{ point: a === 'ANCHOR_CURSOR_LEFT' ? 'BOTTOMRIGHT' : 'BOTTOMLEFT', rel: null, relPoint: 'BOTTOMLEFT', x: c.x / s + x + (a === 'ANCHOR_CURSOR' ? 0 : 20), y: c.y / s + y + 10 }];
        break;
      }
      default: set('BOTTOMRIGHT', 'TOPLEFT');
    }
  }
}
