// AnimationGroup + Alpha / Scale / Translation / Rotation (+ FlipBook) animations.
//
// Timeline: animations run in "order" segments (SetOrder, default 1). A segment lasts as long as its longest
// member (startDelay + duration + endDelay). Within a playing group, an animation has no effect before its
// start, interpolates during its duration and holds its end value until the group finishes. When the group
// finishes (not looping) all effects are removed; Alpha animations with SetToFinalAlpha(true) (on the group or the
// animation) write their final alpha into the target region. Groups only advance while their owning region
// is visible. Effects are visual only: GetLeft()/GetAlpha() etc. do not include them (matches the client).

import { ApiError, multi } from '../lua/vm.js';
import { ScriptObject, Region, POINTS, normalizePoint } from './regions.js';

const num = (v, d = 0) => (typeof v === 'number' && !Number.isNaN(v) ? v : d);

const SMOOTH = {
  NONE: (t) => t,
  IN: (t) => t * t,
  OUT: (t) => 1 - (1 - t) * (1 - t),
  IN_OUT: (t) => (t < 0.5 ? 2 * t * t : 1 - 2 * (1 - t) * (1 - t)),
};

export class AnimationGroup extends ScriptObject {
  static luaType = 'AnimationGroup';
  static validScripts = ['OnPlay', 'OnPause', 'OnStop', 'OnFinished', 'OnLoop', 'OnUpdate'];
  constructor(world, owner, name) {
    super(world, name);
    this.parent = owner;
    this.animations = [];
    this.looping = 'NONE';
    this.playing = false; this.paused = false;
    this.elapsed = 0; this.reverse = false; this.bounceBack = false;
    this.toFinalAlpha = false;
    this.loopState = 'NONE';
    owner.animGroups.push(this);
  }
  debugName() { return this.name || `${this.parent.debugName()}.<AnimationGroup #${this.id}>`; }

  segments() {
    const orders = [...new Set(this.animations.map((a) => a.order))].sort((a, b) => a - b);
    let t = 0;
    const segs = new Map();
    for (const o of orders) {
      const len = Math.max(0, ...this.animations.filter((a) => a.order === o).map((a) => a.startDelay + a.duration + a.endDelay));
      segs.set(o, { start: t, len });
      t += len;
    }
    return { segs, total: t };
  }
  totalDuration() { return this.segments().total; }

  // ---- Lua API
  CreateAnimation(type, name, template) {
    const T = String(type || 'Animation');
    const cls = ANIM_TYPES[T.toLowerCase()];
    if (!cls) throw new ApiError(`AnimationGroup:CreateAnimation(): unknown animation type '${type}'`);
    if (template) this.world.warnOnce(`anim-tpl:${template}`, `CreateAnimation template '${template}' ignored`);
    const a = new cls(this.world, this, name);
    this.animations.push(a);
    return a;
  }
  GetAnimations() { return multi(...this.animations); }
  GetParent() { return this.parent; }
  Play(reverse, offset) {
    if (this.playing && !this.paused) return;
    if (this.playing && this.paused) { this.paused = false; this.fire('OnPlay'); return; }
    this.playing = true; this.paused = false;
    this.reverse = !!reverse; this.bounceBack = false;
    this.elapsed = num(offset);
    this.loopState = this.reverse ? 'REVERSE' : 'FORWARD';
    for (const a of this.animations) { a.finishedFired = false; a.playFired = false; }
    this.world.playingGroups.add(this);
    this.fire('OnPlay');
  }
  Restart(reverse, offset) { this.stopInternal(false); this.Play(reverse, offset); }
  Stop() { if (this.playing) { this.stopInternal(false); this.fire('OnStop', true); } }
  Pause() { if (this.playing && !this.paused) { this.paused = true; this.fire('OnPause'); } }
  Finish() { if (this.playing) this.complete(true); }
  IsPlaying() { return this.playing && !this.paused; }
  IsPaused() { return this.playing && this.paused; }
  IsDone() { return !this.playing; }
  IsPendingFinish() { return false; }
  IsReverse() { return this.reverse; }
  SetPlaying(v) { if (v) this.Play(); else this.Stop(); }
  SetLooping(l) {
    const L = String(l || 'NONE').toUpperCase();
    if (!['NONE', 'REPEAT', 'BOUNCE'].includes(L)) throw new ApiError(`AnimationGroup:SetLooping(): invalid loop type '${l}'`);
    this.looping = L;
  }
  GetLooping() { return this.looping; }
  GetLoopState() { return this.loopState; }
  SetToFinalAlpha(v) { this.toFinalAlpha = !!v; }
  IsSetToFinalAlpha() { return this.toFinalAlpha; }
  GetDuration() { return this.totalDuration(); }
  GetProgress() { const d = this.totalDuration(); return d > 0 ? Math.min(1, this.elapsed / d) : 0; }
  GetElapsed() { return this.elapsed; }
  SetAnimationSpeedMultiplier() {}
  RemoveAnimations() { this.animations = []; }

  // ---- engine
  stopInternal() {
    this.playing = false; this.paused = false; this.elapsed = 0;
    this.world.playingGroups.delete(this);
    this.world.animDirty = true;
  }
  complete(requested) {
    for (const a of this.animations) {
      if (a.applyFinal && (this.toFinalAlpha || a.toFinalAlpha)) a.applyFinal(this.reverse);
    }
    this.stopInternal();
    for (const a of this.animations) if (!a.finishedFired) { a.finishedFired = true; a.fire('OnFinished', requested); }
    this.fire('OnFinished', requested);
  }
  advance(dt) {
    if (!this.playing || this.paused) return;
    if (!this.parent.isVisible || !this.parent.isVisible()) return;
    const total = this.totalDuration();
    this.elapsed += dt;
    this.fire('OnUpdate', dt);
    if (!this.playing) return;
    // per-animation play/finish notifications
    const { segs } = this.segments();
    for (const a of this.animations) {
      const seg = segs.get(a.order);
      const t = this.timelineTime(total) - seg.start - a.startDelay;
      if (!a.playFired && t >= 0) { a.playFired = true; a.fire('OnPlay'); }
      if (!a.finishedFired && t >= a.duration) { a.finishedFired = true; a.fire('OnFinished', false); }
    }
    if (this.elapsed >= total) {
      if (this.looping === 'NONE') { this.complete(false); return; }
      this.elapsed = total > 0 ? this.elapsed % total : 0;
      for (const a of this.animations) { a.finishedFired = false; a.playFired = false; }
      if (this.looping === 'BOUNCE') this.bounceBack = !this.bounceBack;
      this.loopState = (this.reverse !== this.bounceBack) ? 'REVERSE' : 'FORWARD';
      this.fire('OnLoop', this.loopState);
    }
  }
  /** Current time on the forward timeline (accounts for reverse/bounce). */
  timelineTime(total) {
    const back = this.reverse !== this.bounceBack;
    return back ? total - this.elapsed : this.elapsed;
  }
  /** Writes effects into `effects` (Map region -> { alpha, ops: [] }). */
  collectEffects(effects) {
    if (!this.playing) return;
    const { segs, total } = this.segments();
    const tl = Math.max(0, Math.min(total, this.timelineTime(total)));
    for (const a of this.animations) {
      const seg = segs.get(a.order);
      const local = tl - seg.start - a.startDelay;
      if (local < 0 && !(this.reverse !== this.bounceBack)) continue; // not started yet (forward)
      let p = a.duration > 0 ? Math.max(0, Math.min(1, local / a.duration)) : (local >= 0 ? 1 : 0);
      p = (SMOOTH[a.smoothing] || SMOOTH.NONE)(p);
      const target = a.targetRegion();
      if (!target) continue;
      let e = effects.get(target);
      if (!e) { e = { alpha: null, ops: [] }; effects.set(target, e); }
      a.contribute(e, p, target);
    }
  }
}

export class Animation extends ScriptObject {
  static luaType = 'Animation';
  static validScripts = ['OnPlay', 'OnPause', 'OnStop', 'OnFinished', 'OnUpdate'];
  constructor(world, group, name) {
    super(world, name);
    this.group = group;
    this.parent = group;
    this.duration = 0; this.startDelay = 0; this.endDelay = 0; this.order = 1;
    this.smoothing = 'NONE';
    this.target = null; this.childKey = null;
    this.origin = { point: 'CENTER', x: 0, y: 0 };
  }
  debugName() { return this.name || `${this.group.debugName()}.<${this.objectType} #${this.id}>`; }
  targetRegion() {
    if (this.target) return this.target;
    const owner = this.group.parent;
    if (this.childKey) {
      const v = this.world.vm.getField(owner, this.childKey);
      return v instanceof Region ? v : null;
    }
    return owner;
  }
  contribute() {}
  SetDuration(d) { this.duration = Math.max(0, num(d)); }
  GetDuration() { return this.duration; }
  SetStartDelay(d) { this.startDelay = Math.max(0, num(d)); }
  GetStartDelay() { return this.startDelay; }
  SetEndDelay(d) { this.endDelay = Math.max(0, num(d)); }
  GetEndDelay() { return this.endDelay; }
  SetOrder(o) { this.order = num(o, 1); }
  GetOrder() { return this.order; }
  SetSmoothing(s) {
    const S = String(s || 'NONE').toUpperCase();
    if (!SMOOTH[S]) throw new ApiError(`Animation:SetSmoothing(): invalid smoothing '${s}'`);
    this.smoothing = S;
  }
  GetSmoothing() { return this.smoothing; }
  SetTarget(t) {
    if (typeof t === 'string') t = this.world.vm.getGlobal(t);
    if (t !== undefined && !(t instanceof Region)) throw new ApiError('Animation:SetTarget(): target must be a region');
    this.target = t || null;
  }
  GetTarget() { return this.targetRegion() || undefined; }
  SetTargetKey(k) { this.childKey = k; }
  SetChildKey(k) { this.childKey = k; }
  SetTargetName(n) { this.SetTarget(n); }
  SetTargetParent() { this.target = null; this.childKey = null; }
  GetParent() { return this.group; }
  GetRegionParent() { return this.group.parent; }
  SetParent(g) { if (g instanceof AnimationGroup) { this.group.animations = this.group.animations.filter((a) => a !== this); this.group = g; this.parent = g; g.animations.push(this); } }
  Play() { this.group.Play(); }
  Stop() { this.group.Stop(); }
  Pause() { this.group.Pause(); }
  IsPlaying() { return this.group.IsPlaying(); }
  IsPaused() { return this.group.IsPaused(); }
  IsStopped() { return !this.group.playing; }
  IsDone() { return !this.group.playing; }
  IsDelaying() { return false; }
  GetElapsed() { return this.group.elapsed; }
  GetProgress() {
    const { segs, total } = this.group.segments();
    const seg = segs.get(this.order);
    const local = this.group.timelineTime(total) - seg.start - this.startDelay;
    return this.duration > 0 ? Math.max(0, Math.min(1, local / this.duration)) : 0;
  }
  GetSmoothProgress() { return (SMOOTH[this.smoothing] || SMOOTH.NONE)(this.GetProgress()); }
  SetPlaying(v) { this.group.SetPlaying(v); }
  SetOrigin(point, x, y) { this.origin = { point: normalizePoint(point), x: num(x), y: num(y) }; }
  GetOrigin() { return multi(this.origin.point, this.origin.x, this.origin.y); }

  originScreen(target) {
    const r = target.rect(); if (!r) return [0, 0];
    const s = target.effectiveScale();
    const [fx, fy] = POINTS[this.origin.point];
    return [r.l + fx * r.w + this.origin.x * s, r.b + fy * r.h + this.origin.y * s];
  }
}

export class AlphaAnimation extends Animation {
  static luaType = 'Alpha';
  constructor(world, group, name) { super(world, group, name); this.from = 1; this.to = 1; this.toFinalAlpha = false; }
  SetFromAlpha(a) { this.from = num(a); }
  GetFromAlpha() { return this.from; }
  SetToAlpha(a) { this.to = num(a); }
  GetToAlpha() { return this.to; }
  SetChange(d) { this.from = 1; this.to = 1 + num(d); }
  SetToFinalAlpha(v) { this.toFinalAlpha = !!v; }
  contribute(e, p) { e.alpha = this.from + (this.to - this.from) * p; }
  applyFinal(reverse) {
    const t = this.targetRegion();
    if (t) t.alpha = Math.max(0, Math.min(1, reverse ? this.from : this.to));
  }
}

export class ScaleAnimation extends Animation {
  static luaType = 'Scale';
  constructor(world, group, name) { super(world, group, name); this.fromS = [1, 1]; this.toS = [1, 1]; }
  SetScaleFrom(x, y) { this.fromS = [num(x, 1), num(y, num(x, 1))]; }
  GetScaleFrom() { return multi(...this.fromS); }
  SetScaleTo(x, y) { this.toS = [num(x, 1), num(y, num(x, 1))]; }
  GetScaleTo() { return multi(...this.toS); }
  SetFromScale(x, y) { this.SetScaleFrom(x, y); }
  SetToScale(x, y) { this.SetScaleTo(x, y); }
  SetScale(x, y) { this.fromS = [1, 1]; this.toS = [num(x, 1), num(y, num(x, 1))]; }
  GetScale() { return multi(...this.toS); }
  contribute(e, p, target) {
    const sx = this.fromS[0] + (this.toS[0] - this.fromS[0]) * p;
    const sy = this.fromS[1] + (this.toS[1] - this.fromS[1]) * p;
    const [ox, oy] = this.originScreen(target);
    e.ops.push({ kind: 'scale', sx, sy, ox, oy });
  }
}
export class LineScaleAnimation extends ScaleAnimation { static luaType = 'LineScale'; }

export class TranslationAnimation extends Animation {
  static luaType = 'Translation';
  constructor(world, group, name) { super(world, group, name); this.offset = [0, 0]; }
  SetOffset(x, y) { this.offset = [num(x), num(y)]; }
  GetOffset() { return multi(...this.offset); }
  contribute(e, p, target) {
    const s = target.effectiveScale();
    e.ops.push({ kind: 'translate', dx: this.offset[0] * p * s, dy: this.offset[1] * p * s });
  }
}
export class LineTranslationAnimation extends TranslationAnimation { static luaType = 'LineTranslation'; }

export class RotationAnimation extends Animation {
  static luaType = 'Rotation';
  constructor(world, group, name) { super(world, group, name); this.degrees = 0; }
  SetDegrees(d) { this.degrees = num(d); }
  GetDegrees() { return this.degrees; }
  SetRadians(r) { this.degrees = num(r) * 180 / Math.PI; }
  GetRadians() { return this.degrees * Math.PI / 180; }
  contribute(e, p, target) {
    const [ox, oy] = this.originScreen(target);
    e.ops.push({ kind: 'rotate', deg: this.degrees * p, ox, oy });
  }
}

export class FlipBookAnimation extends Animation {
  static luaType = 'FlipBook';
  constructor(world, group, name) { super(world, group, name); this.rows = 1; this.cols = 1; this.frames = 0; this.fw = 0; this.fh = 0; }
  SetFlipBookRows(n) { this.rows = Math.max(1, num(n, 1)); }
  SetFlipBookColumns(n) { this.cols = Math.max(1, num(n, 1)); }
  SetFlipBookFrames(n) { this.frames = num(n); }
  SetFlipBookFrameWidth(w) { this.fw = num(w); }
  SetFlipBookFrameHeight(h) { this.fh = num(h); }
  GetFlipBookRows() { return this.rows; }
  GetFlipBookColumns() { return this.cols; }
  GetFlipBookFrames() { return this.frames; }
  contribute(e, p) {
    const n = this.frames > 0 ? this.frames : this.rows * this.cols;
    const f = Math.min(n - 1, Math.floor(p * n));
    const c = f % this.cols; const r = Math.floor(f / this.cols);
    e.flip = { l: c / this.cols, r: (c + 1) / this.cols, t: r / this.rows, b: (r + 1) / this.rows };
  }
}

export class VertexColorAnimation extends Animation {
  static luaType = 'VertexColor';
  constructor(world, group, name) { super(world, group, name); this.fromC = [1, 1, 1, 1]; this.toC = [1, 1, 1, 1]; }
  SetStartColor(c) { if (c) this.fromC = [num(c.r, 1), num(c.g, 1), num(c.b, 1), num(c.a, 1)]; }
  SetEndColor(c) { if (c) this.toC = [num(c.r, 1), num(c.g, 1), num(c.b, 1), num(c.a, 1)]; }
  contribute(e, p) { e.vertex = this.fromC.map((v, i) => v + (this.toC[i] - v) * p); }
}

export class TextureCoordTranslationAnimation extends Animation {
  static luaType = 'TextureCoordTranslation';
  constructor(world, group, name) { super(world, group, name); this.offset = [0, 0]; }
  SetOffset(x, y) { this.offset = [num(x), num(y)]; }
  GetOffset() { return multi(...this.offset); }
  contribute(e, p) { e.texShift = [this.offset[0] * p, this.offset[1] * p]; }
}

export class PathAnimation extends Animation { static luaType = 'Path'; }

const ANIM_TYPES = {
  animation: Animation, alpha: AlphaAnimation, scale: ScaleAnimation, linescale: LineScaleAnimation,
  translation: TranslationAnimation, linetranslation: LineTranslationAnimation, rotation: RotationAnimation,
  flipbook: FlipBookAnimation, vertexcolor: VertexColorAnimation, texturecoordtranslation: TextureCoordTranslationAnimation,
  path: PathAnimation,
};
export const ANIMATION_CLASSES = Object.values(ANIM_TYPES);

// ---- 2D affine helpers (screen units, y up). Matrix [a, b, c, d, e, f]: x' = a x + c y + e, y' = b x + d y + f
export const IDENTITY = [1, 0, 0, 1, 0, 0];
export function mul(m, n) { // m ∘ n (apply n first)
  return [
    m[0] * n[0] + m[2] * n[1], m[1] * n[0] + m[3] * n[1],
    m[0] * n[2] + m[2] * n[3], m[1] * n[2] + m[3] * n[3],
    m[0] * n[4] + m[2] * n[5] + m[4], m[1] * n[4] + m[3] * n[5] + m[5],
  ];
}
export function opsToMatrix(ops) {
  let m = IDENTITY;
  for (const op of ops) {
    let n;
    if (op.kind === 'translate') n = [1, 0, 0, 1, op.dx, op.dy];
    else if (op.kind === 'scale') n = [op.sx, 0, 0, op.sy, op.ox - op.sx * op.ox, op.oy - op.sy * op.oy];
    else if (op.kind === 'rotate') {
      const r = op.deg * Math.PI / 180; const c = Math.cos(r); const s = Math.sin(r);
      n = [c, s, -s, c, op.ox - c * op.ox + s * op.oy, op.oy - s * op.ox - c * op.oy];
    }
    if (n) m = mul(n, m);
  }
  return m;
}
export function applyMatrix(m, x, y) { return [m[0] * x + m[2] * y + m[4], m[1] * x + m[3] * y + m[5]]; }
