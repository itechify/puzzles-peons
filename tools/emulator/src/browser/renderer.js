// Flat DOM renderer: every drawable (texture, font string, backdrop, template skin, model placeholder) is one
// absolutely positioned element inside the stage. Geometry comes from the core's anchor solver; z-order is
// computed per frame from strata / frame level / draw layer / sublevel, like the client.
import { Texture, MaskTexture, FontString, LAYERS, STRATA, fontFamilyKey } from '../core/regions.js';
import { Frame, Button, CheckButton, StatusBar, Slider, EditBox, Cooldown, ModelBase, ModelScene, GameTooltip } from '../core/frames.js';
import { parseMarkup } from '../core/text.js';
import { mul, IDENTITY } from '../core/animation.js';

// "WoW <family>" faces are the client's own TTFs, registered by main.js when the build embedded them.
export const FONT_CSS = {
  friz: '"WoW friz", "Friz Quadrata TT", "Friz Quadrata", "Palatino Linotype", "Book Antiqua", Palatino, Georgia, serif',
  narrow: '"WoW narrow", "Arial Narrow", "Roboto Condensed", "Liberation Sans Narrow", Arial, sans-serif',
  morpheus: '"WoW morpheus", "Morpheus", "Cinzel", "Trajan Pro", "Times New Roman", serif',
  skurri: '"WoW skurri", "Skurri", "Cinzel", Georgia, serif',
};

const H_UNITS = 768;
const css = (c, a = 1) => `rgba(${Math.round(c[0] * 255)},${Math.round(c[1] * 255)},${Math.round(c[2] * 255)},${(c[3] ?? 1) * a})`;
const esc = (s) => s.replace(/[&<>"]/g, (ch) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[ch]));
const isCircleMask = (m) => m.tex && m.tex.kind === 'file' && typeof m.tex.path === 'string' && /tempportraitalphamask|circlemask|circle/i.test(m.tex.path);

function hashColor(str) {
  let h = 0;
  for (const ch of str) h = (h * 31 + ch.charCodeAt(0)) >>> 0;
  return `hsl(${h % 360} 45% 38%)`;
}

export class DomRenderer {
  constructor(world, stage) {
    this.world = world;
    this.stage = stage;
    this.els = new Map(); // key -> { el, inner, sig }
    this.inspect = false;
    this.inspectOverlay = document.createElement('div');
    this.inspectOverlay.className = 'emu-inspect-layer';
    this.highlightEl = document.createElement('div');
    this.highlightEl.className = 'emu-inspect-hover';
  }

  setWorld(world) { this.world = world; this.reset(); }

  reset() {
    for (const { el } of this.els.values()) el.remove();
    this.els.clear();
  }

  get k() { return this.world.screen.height / H_UNITS; }

  /** element for key, creating it on demand */
  get(key, cls, withInner = false) {
    let e = this.els.get(key);
    if (!e) {
      const el = document.createElement('div');
      el.className = cls;
      let inner = null;
      if (withInner) { inner = document.createElement('div'); inner.className = 'emu-inner'; el.appendChild(inner); }
      this.stage.appendChild(el);
      e = { el, inner, sig: '', isig: '', html: null, used: 0 };
      this.els.set(key, e);
    }
    return e;
  }

  render() {
    const w = this.world;
    const k = this.k;
    const frameCount = (this.renderCount = (this.renderCount || 0) + 1);
    const matCache = new Map();
    const alphaCache = new Map();
    const draws = [];
    const effects = w.animEffects;

    const frameMatrix = (f) => {
      if (!f) return null;
      if (matCache.has(f)) return matCache.get(f);
      const pm = frameMatrix(f.parent);
      const e = effects.get(f);
      let m = pm;
      if (e && e.matrix) m = pm ? mul(pm, e.matrix) : e.matrix;
      matCache.set(f, m);
      return m;
    };
    const alphaOf = (r) => {
      if (alphaCache.has(r)) return alphaCache.get(r);
      const e = effects.get(r);
      let a = e && e.alpha !== null && e.alpha !== undefined ? e.alpha : r.alpha;
      if (r.parent && !r.ignoreParentAlpha) a *= alphaOf(r.parent);
      alphaCache.set(r, a);
      return a;
    };

    for (const f of w.frames) {
      if (!f.isVisible()) continue;
      const fr = f.rect();
      const strata = STRATA.indexOf(f.getStrata());
      const level = f.getLevel();
      const base = { frame: f, strata, level };
      const focus = w.mouseFocus === f || f.lockedHighlight;
      if (fr) {
        if (f.backdrop) draws.push({ ...base, kind: 'backdrop', obj: f, layer: -2, sub: 0, id: f.id, rect: fr });
        if (f.skin) draws.push({ ...base, kind: 'skin', obj: f, layer: -1, sub: 0, id: f.id, rect: fr });
        if (f instanceof ModelBase || f instanceof ModelScene) draws.push({ ...base, kind: 'model', obj: f, layer: 2, sub: -9, id: f.id, rect: fr });
        if (f instanceof Cooldown && f.progress() !== null) draws.push({ ...base, kind: 'cooldown', obj: f, layer: 3, sub: 9, id: f.id, rect: fr });
        if (f instanceof EditBox) draws.push({ ...base, kind: 'editbox', obj: f, layer: 3, sub: 8, id: f.id, rect: fr });
      }
      for (const r of f.regions) {
        if (!r.shown || r instanceof MaskTexture) continue;
        if (f.disabledLayers.has(r.drawLayer)) continue;
        if (r.drawLayer === 'HIGHLIGHT') {
          if (!focus) continue;
          if (f instanceof Button && !f.enabled) continue;
        }
        if (r.buttonStateKind && f.stateTextureVisible && !f.stateTextureVisible(r)) continue;
        if (r instanceof Texture && !r.tex) continue;
        if (r instanceof FontString && r.text === '') continue;
        const rr = r.rect();
        if (!rr || rr.w <= 0 || rr.h <= 0) continue;
        draws.push({ ...base, kind: r instanceof FontString ? 'text' : 'texture', obj: r, layer: LAYERS[r.drawLayer], sub: r.subLevel, id: r.id, rect: rr });
      }
    }
    draws.sort((a, b) => a.strata - b.strata || a.level - b.level || a.frame.id - b.frame.id || a.layer - b.layer || a.sub - b.sub || a.id - b.id);

    const H = H_UNITS;
    let z = 1;
    for (const d of draws) {
      const key = `${d.kind}:${d.obj.id}`;
      const e = this.get(key, `emu-${d.kind}`, d.kind === 'texture');
      e.used = frameCount;
      const r = d.rect;
      const left = r.l * k; const top = (H - r.b - r.h) * k; const wd = r.w * k; const ht = r.h * k;
      // animation transform (ancestor frames + own effect)
      let m = frameMatrix(d.kind === 'texture' || d.kind === 'text' ? d.obj.parent : d.obj.parent);
      if (d.kind !== 'texture' && d.kind !== 'text') m = frameMatrix(d.obj);
      else {
        const own = effects.get(d.obj);
        if (own && own.matrix) m = m ? mul(m, own.matrix) : own.matrix;
      }
      let transform = 'none';
      if (m && m !== IDENTITY) {
        const [a, b, c, dd, ee, ff] = m;
        transform = `matrix(${a},${-b},${-c},${dd},${k * (c * H + ee)},${k * (H - dd * H - ff)})`;
      }
      const alpha = alphaOf(d.obj);
      const clip = this.clipFor(d.frame, d.kind === 'texture' || d.kind === 'text' ? d.frame : d.frame.parent, r, k, transform !== 'none');
      const sig = `${left.toFixed(2)},${top.toFixed(2)},${wd.toFixed(2)},${ht.toFixed(2)},${z},${alpha.toFixed(3)},${transform},${clip}`;
      if (sig !== e.sig) {
        e.sig = sig;
        const s = e.el.style;
        s.left = `${left}px`; s.top = `${top}px`; s.width = `${wd}px`; s.height = `${ht}px`;
        s.zIndex = String(z); s.opacity = String(Math.max(0, Math.min(1, alpha)));
        s.transform = transform; s.transformOrigin = `${-left}px ${-top}px`;
        s.clipPath = clip;
        s.display = '';
      }
      z++;
      if (d.kind === 'texture') this.drawTexture(e, d.obj, wd, ht, k);
      else if (d.kind === 'text') this.drawText(e, d.obj, k);
      else if (d.kind === 'backdrop') this.drawBackdrop(e, d.obj, k);
      else if (d.kind === 'skin') this.drawSkin(e, d.obj, k);
      else if (d.kind === 'model') this.drawModel(e, d.obj, k);
      else if (d.kind === 'cooldown') this.drawCooldown(e, d.obj);
      else if (d.kind === 'editbox') this.drawEditBox(e, d.obj, k);
      const nm = d.obj.name || (d.kind !== 'texture' && d.kind !== 'text' ? d.frame.name : null);
      if (nm && e.el.dataset.name !== nm) e.el.dataset.name = nm;
    }
    for (const [key, e] of this.els) {
      if (e.used !== frameCount) {
        if (e.used < frameCount - 600) { e.el.remove(); this.els.delete(key); } else if (e.el.style.display !== 'none') { e.el.style.display = 'none'; e.sig = null; } // re-show on reuse even if unchanged
      }
    }
    if (this.inspect) this.renderInspector(k);
  }

  /** clip-path for regions inside clipping ancestors (scroll frames / SetClipsChildren). */
  clipFor(frame, start, r, k, transformed) {
    if (transformed) return 'none';
    let box = null;
    for (let p = start; p; p = p.parent) {
      if (!p.clipsChildren) continue;
      const pr = p.rect(); if (!pr) continue;
      if (!box) box = { ...pr };
      else {
        const l = Math.max(box.l, pr.l); const b = Math.max(box.b, pr.b);
        const rr = Math.min(box.l + box.w, pr.l + pr.w); const t = Math.min(box.b + box.h, pr.b + pr.h);
        box = { l, b, w: rr - l, h: t - b };
      }
    }
    if (!box) return 'none';
    const top = (r.b + r.h) - (box.b + box.h);
    const right = (r.l + r.w) - (box.l + box.w);
    const bottom = box.b - r.b;
    const left = box.l - r.l;
    if (top <= 0 && right <= 0 && bottom <= 0 && left <= 0) return 'none';
    return `inset(${Math.max(0, top) * k}px ${Math.max(0, right) * k}px ${Math.max(0, bottom) * k}px ${Math.max(0, left) * k}px)`;
  }

  drawTexture(e, t, wd, ht) {
    const w = this.world;
    const eff = w.animEffects.get(t);
    let tc = t.texCoord;
    if (eff && eff.flip) { const f = eff.flip; tc = [f.l, f.t, f.l, f.b, f.r, f.t, f.r, f.b]; }
    const xs = [tc[0], tc[2], tc[4], tc[6]]; const ys = [tc[1], tc[3], tc[5], tc[7]];
    let l = Math.min(...xs); let rgt = Math.max(...xs); let tp = Math.min(...ys); let bt = Math.max(...ys);
    const flipX = tc[0] > tc[4]; const flipY = tc[1] > tc[3];
    if (eff && eff.texShift) { l += eff.texShift[0]; rgt += eff.texShift[0]; tp += eff.texShift[1]; bt += eff.texShift[1]; }
    // status bars crop their texture like the client instead of stretching it
    if (t.barOwner) {
      const f = t.barOwner.fraction();
      if (t.barOwner.orientation === 'VERTICAL') tp = bt - (bt - tp) * f; else rgt = l + (rgt - l) * f;
    }
    const vc = eff && eff.vertex ? eff.vertex : t.vertexColor;
    const tex = t.tex;
    const st = {};
    let tintFilter = null;
    let label = '';
    let url = null;
    if (tex.kind === 'color') {
      st.background = css([tex.color[0] * vc[0], tex.color[1] * vc[1], tex.color[2] * vc[2], tex.color[3] * vc[3]]);
      if (t.gradient) st.background = this.gradientCss(t.gradient, tex.color, vc);
    } else {
      const res = tex.kind === 'atlas' ? w.media.resolveAtlas(tex.atlas) : w.media.resolve(tex.path !== undefined ? tex.path : tex.fileId);
      if (res.solid) {
        st.background = t.gradient ? this.gradientCss(t.gradient, [1, 1, 1, 1], vc) : css(vc);
      } else if (res.url) {
        url = res.url;
        const bw = wd / Math.max(1e-6, rgt - l); const bh = ht / Math.max(1e-6, bt - tp);
        st.backgroundImage = `url("${url}")`;
        st.backgroundSize = `${bw}px ${bh}px`;
        st.backgroundPosition = `${-l * bw}px ${-tp * bh}px`;
        st.backgroundRepeat = t.horizTile || t.vertTile ? 'repeat' : 'no-repeat';
        // Vertex color (and a gradient's average color) multiplies the image through an inline SVG color
        // matrix. CSS mask-image would need a CORS fetch, which file:// pages fail.
        let tint = vc;
        if (t.gradient) tint = [0, 1, 2].map((i) => vc[i] * (t.gradient.min[i] + t.gradient.max[i]) / 2);
        if (tint[0] < 0.999 || tint[1] < 0.999 || tint[2] < 0.999) tintFilter = this.tintFilter(tint);
      } else {
        // visible placeholder for art that is not exported yet
        const name = tex.kind === 'atlas' ? `atlas: ${tex.atlas}` : String(tex.path ?? `fileID ${tex.fileId}`).split(/[\\/]/).pop();
        label = name;
        st.background = tex.kind === 'atlas'
          ? hashColor(tex.atlas)
          : 'repeating-conic-gradient(#b0379b 0% 25%, #2a0f28 0% 50%) 50% / 12px 12px';
      }
    }
    if (vc[3] < 0.999) st.opacity = String(vc[3]);
    const filters = [];
    if (t.desaturation > 0) filters.push(`grayscale(${t.desaturation})`);
    if (tintFilter) filters.push(tintFilter);
    if (filters.length) st.filter = filters.join(' ');
    const tr = [];
    if (t.rotation) tr.push(`rotate(${-t.rotation}rad)`);
    if (flipX || flipY) tr.push(`scale(${flipX ? -1 : 1},${flipY ? -1 : 1})`);
    if (tr.length) st.transform = tr.join(' ');
    if (t.masks.some(isCircleMask)) st.borderRadius = '50%';
    else if (t.masks.length) {
      // other masks: clip to the mask's rect
      const tr0 = t.rect(); const mr = t.masks[0].rect();
      if (tr0 && mr) {
        const k = this.k;
        const top = (tr0.b + tr0.h) - (mr.b + mr.h); const right = (tr0.l + tr0.w) - (mr.l + mr.w);
        st.clipPath = `inset(${Math.max(0, top) * k}px ${Math.max(0, right) * k}px ${Math.max(0, mr.b - tr0.b) * k}px ${Math.max(0, mr.l - tr0.l) * k}px)`;
      }
    }
    const blend = t.blendMode === 'ADD' ? 'plus-lighter' : t.blendMode === 'MOD' ? 'multiply' : '';
    const sig = JSON.stringify(st) + label + blend;
    if (sig !== e.isig) {
      e.isig = sig;
      e.inner.removeAttribute('style');
      Object.assign(e.inner.style, st);
      e.el.style.mixBlendMode = blend;
      e.inner.textContent = label;
      e.inner.classList.toggle('emu-missing', !!label);
    }
  }

  /** filter: url(#id) for an feColorMatrix that multiplies RGB by `c` (created once per color). */
  tintFilter(c) {
    const key = c.slice(0, 3).map((v) => Math.round(v * 255)).join('-');
    const id = `emu-tint-${key}`;
    if (!this.tints) {
      this.tints = new Set();
      const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
      svg.setAttribute('width', '0'); svg.setAttribute('height', '0');
      svg.style.position = 'absolute';
      document.body.appendChild(svg);
      this.tintSvg = svg;
    }
    if (!this.tints.has(id)) {
      this.tints.add(id);
      const [r, g, b] = key.split('-').map((v) => Number(v) / 255);
      const f = document.createElementNS('http://www.w3.org/2000/svg', 'filter');
      f.setAttribute('id', id);
      f.setAttribute('color-interpolation-filters', 'sRGB');
      const m = document.createElementNS('http://www.w3.org/2000/svg', 'feColorMatrix');
      m.setAttribute('type', 'matrix');
      m.setAttribute('values', `${r} 0 0 0 0  0 ${g} 0 0 0  0 0 ${b} 0 0  0 0 0 1 0`);
      f.appendChild(m);
      this.tintSvg.appendChild(f);
    }
    return `url(#${id})`;
  }

  gradientCss(g, base, vc) {
    const c = (col) => css([base[0] * col[0] * vc[0], base[1] * col[1] * vc[1], base[2] * col[2] * vc[2], base[3] * col[3] * vc[3]]);
    return g.orientation === 'HORIZONTAL' ? `linear-gradient(to right, ${c(g.min)}, ${c(g.max)})` : `linear-gradient(to top, ${c(g.min)}, ${c(g.max)})`;
  }

  fontCss(f, scale, k) {
    const fam = FONT_CSS[fontFamilyKey(f.path)] || FONT_CSS.friz;
    const px = f.size * scale * k;
    const shadows = [];
    const o = Math.max(1, px / 14);
    if (/THICK/i.test(f.flags)) for (const [x, y] of [[-2, 0], [2, 0], [0, -2], [0, 2], [-1.5, -1.5], [1.5, 1.5], [-1.5, 1.5], [1.5, -1.5]]) shadows.push(`${x * o}px ${y * o}px 0 #000`);
    else if (/OUTLINE/i.test(f.flags)) for (const [x, y] of [[-1, 0], [1, 0], [0, -1], [0, 1], [-1, -1], [1, 1], [-1, 1], [1, -1]]) shadows.push(`${x * o}px ${y * o}px 0 #000`);
    if (f.shadowOffset && (f.shadowOffset[0] || f.shadowOffset[1]) && f.shadowColor[3] > 0) shadows.push(`${f.shadowOffset[0] * scale * k}px ${-f.shadowOffset[1] * scale * k}px 0 ${css(f.shadowColor)}`);
    return { fam, px, shadow: shadows.join(',') || 'none' };
  }

  markupHtml(text, baseColor, px) { return this.runsHtml(parseMarkup(text), px); }

  runsHtml(runs, px) {
    let html = '';
    for (const run of runs) {
      if (run.t === 'br') html += '<br>';
      else if (run.t === 'tex') {
        const size = (run.h || 0) > 0 ? run.h / 12 * px : px;
        const wsize = (run.w || 0) > 0 ? run.w / 12 * px : size;
        const res = run.atlas ? this.world.media.resolveAtlas(run.path) : this.world.media.resolve(/^\d+$/.test(run.path) ? Number(run.path) : run.path);
        html += res.url
          ? `<img class="emu-inline-tex" src="${esc(res.url)}" style="width:${wsize}px;height:${size}px">`
          : `<span class="emu-inline-tex emu-missing-inline" style="width:${wsize}px;height:${size}px" title="${esc(run.path)}"></span>`;
      } else {
        const col = run.color ? css(run.color) : null;
        html += col ? `<span style="color:${col}">${esc(run.s)}</span>` : esc(run.s);
      }
    }
    return html;
  }

  drawText(e, fs, k) {
    const f = fs.effFont();
    const scale = fs.effectiveScale();
    const { fam, px, shadow } = this.fontCss(f, scale, k);
    const vc = fs.vertexColor;
    const color = css([f.color[0] * vc[0], f.color[1] * vc[1], f.color[2] * vc[2], f.color[3] * vc[3]]);
    const wrap = fs.wordWrap && (fs.width > 0 || fs.points.length > 1);
    const jv = f.justifyV === 'TOP' ? 'flex-start' : f.justifyV === 'BOTTOM' ? 'flex-end' : 'center';
    const jh = f.justifyH === 'LEFT' ? 'left' : f.justifyH === 'RIGHT' ? 'right' : 'center';
    const sig = `${fam}|${px}|${shadow}|${color}|${wrap}|${jv}|${jh}|${f.spacing}`;
    if (sig !== e.isig) {
      e.isig = sig;
      const s = e.el.style;
      s.fontFamily = fam; s.fontSize = `${px}px`; s.lineHeight = `${px + f.spacing * scale * k}px`;
      s.textShadow = shadow; s.color = color; s.justifyContent = jv; s.textAlign = jh;
      s.whiteSpace = 'pre';
      e.el.classList.toggle('emu-wrap', wrap);
    }
    // Draw the core's own line breaks (the same metrics the headless checks use), not the browser's wrapping.
    const rr = fs.rect();
    const m = fs.measure(wrap && rr ? rr.w / scale : 0);
    const html = m.lineRuns.map((runs) => this.runsHtml(runs, px)).join('<br>');
    if (html !== e.html) { e.html = html; e.el.innerHTML = `<span class="emu-textline">${html}</span>`; }
  }

  drawBackdrop(e, f, k) {
    const b = f.backdrop; const info = b.info || {};
    const s = f.effectiveScale() * k;
    const ins = info.insets || {};
    const edge = (info.edgeSize || 0) * s;
    const media = this.world.media;
    const bg = info.bgFile ? media.resolve(info.bgFile) : null;
    const edgeRes = info.edgeFile ? media.resolve(info.edgeFile) : null;
    const sig = JSON.stringify([info, b.color, b.borderColor, s]);
    if (sig === e.isig) return;
    e.isig = sig;
    e.el.innerHTML = '';
    if (bg) {
      const d = document.createElement('div');
      d.className = 'emu-backdrop-bg';
      Object.assign(d.style, { left: `${(ins.left || 0) * s}px`, right: `${(ins.right || 0) * s}px`, top: `${(ins.top || 0) * s}px`, bottom: `${(ins.bottom || 0) * s}px` });
      if (bg.url) {
        Object.assign(d.style, { backgroundImage: `url("${bg.url}")`, backgroundColor: css([b.color[0], b.color[1], b.color[2], 1]), backgroundBlendMode: 'multiply', opacity: String(b.color[3]) });
        d.style.backgroundSize = info.tile ? `${(info.tileSize || 32) * s}px` : '100% 100%';
        d.style.backgroundRepeat = info.tile ? 'repeat' : 'no-repeat';
      } else d.style.background = css(b.color);
      e.el.appendChild(d);
    }
    if (edgeRes) {
      const d = document.createElement('div');
      d.className = 'emu-backdrop-edge';
      const thick = Math.max(1, edge * (/dialogbox/i.test(info.edgeFile) ? 0.3 : 0.18));
      const dialog = /dialogbox/i.test(info.edgeFile);
      Object.assign(d.style, {
        border: `${thick}px solid ${dialog ? css([0.75 * b.borderColor[0], 0.6 * b.borderColor[1], 0.3 * b.borderColor[2], b.borderColor[3]]) : css(b.borderColor)}`,
        borderRadius: `${Math.max(2, edge * 0.3)}px`,
        boxShadow: dialog ? `inset 0 0 0 ${thick * 0.5}px rgba(0,0,0,.6)` : 'none',
      });
      d.title = String(info.edgeFile);
      e.el.appendChild(d);
    }
  }

  drawSkin(e, f, k) {
    const s = f.effectiveScale() * k;
    let state = '';
    if (f instanceof Button) {
      state = !f.enabled ? 'disabled' : f.buttonState === 'PUSHED' ? 'pushed' : (this.world.mouseFocus === f || f.lockedHighlight) ? 'hover' : '';
      if (f instanceof CheckButton && f.checked) state += ' checked';
    }
    const sig = `${f.skin}|${state}|${s.toFixed(3)}`;
    if (sig === e.isig) return;
    e.isig = sig;
    e.el.className = `emu-skin emu-skin-${f.skin} ${state}`;
    e.el.style.setProperty('--s', String(s));
  }

  drawModel(e, f, k) {
    const label = f.placeholderLabel();
    const sig = `${label}|${k}`;
    if (sig === e.isig) return;
    e.isig = sig;
    e.el.innerHTML = `<div class="emu-model-label">${esc(label)}</div>`;
    e.el.style.fontSize = `${Math.max(9, 11 * f.effectiveScale() * k)}px`;
  }

  drawCooldown(e, f) {
    const p = f.progress();
    if (!e.el.firstChild) { const d = document.createElement('div'); d.className = 'emu-cooldown-swipe'; e.el.appendChild(d); }
    const remaining = (1 - p) * 360;
    // dark sector covers the remaining time, shrinking clockwise from 12 o'clock (reverse: the elapsed part)
    e.el.firstChild.style.background = !f.drawSwipe ? 'none' : f.reverse
      ? `conic-gradient(${css(f.swipeColor)} 0deg ${360 - remaining}deg, transparent ${360 - remaining}deg 360deg)`
      : `conic-gradient(transparent 0deg ${360 - remaining}deg, ${css(f.swipeColor)} ${360 - remaining}deg 360deg)`;
  }

  drawEditBox(e, f, k) {
    const font = f.font || (f.fontObject ? { path: f.fontObject.fontPath, size: f.fontObject.fontSize, flags: f.fontObject.fontFlags } : { path: null, size: 12, flags: '' });
    const color = f.textColor || (f.fontObject ? f.fontObject.textColor : [1, 1, 1, 1]);
    const s = f.effectiveScale() * k;
    const focused = f.hasFocus();
    const text = f.password ? '•'.repeat([...f.text].length) : f.text;
    const sig = `${text}|${focused}|${s}|${color}|${font.size}|${f.justifyH}|${f.textInsets}`;
    if (sig === e.isig) return;
    e.isig = sig;
    const [il, ir, it, ib] = f.textInsets;
    Object.assign(e.el.style, {
      fontFamily: FONT_CSS[fontFamilyKey(font.path)] || FONT_CSS.friz, fontSize: `${font.size * s}px`, color: css(color),
      padding: `${it * s}px ${ir * s}px ${ib * s}px ${il * s}px`, textAlign: (f.justifyH || 'LEFT').toLowerCase(),
      alignItems: f.multiLine ? 'flex-start' : 'center',
    });
    e.el.innerHTML = `<span>${esc(text)}</span>${focused ? '<span class="emu-caret"></span>' : ''}`;
  }

  // ---------------------------------------------------------------- inspector
  setInspect(on) {
    this.inspect = on;
    if (on) { this.stage.appendChild(this.inspectOverlay); this.stage.appendChild(this.highlightEl); } else { this.inspectOverlay.remove(); this.highlightEl.remove(); }
  }

  renderInspector(k) {
    const w = this.world;
    const H = H_UNITS;
    const boxes = [];
    for (const f of w.frames) {
      if (!f.isVisible() || f === w.UIParent || f === w.WorldFrame) continue;
      const r = f.rect(); if (!r) continue;
      boxes.push(`<div class="emu-inspect-box${f.mouseEnabled ? ' mouse' : ''}" style="left:${r.l * k}px;top:${(H - r.b - r.h) * k}px;width:${r.w * k}px;height:${r.h * k}px"></div>`);
    }
    const html = boxes.join('');
    if (html !== this.lastInspectHtml) { this.lastInspectHtml = html; this.inspectOverlay.innerHTML = html; }
    const target = this.inspectTarget();
    if (target) {
      const r = target.rect();
      Object.assign(this.highlightEl.style, { display: '', left: `${r.l * k}px`, top: `${(H - r.b - r.h) * k}px`, width: `${r.w * k}px`, height: `${r.h * k}px` });
      this.highlightEl.dataset.label = `${target.debugName()} (${target.objectType})`;
    } else this.highlightEl.style.display = 'none';
  }

  /** Top-most visible frame under the cursor regardless of mouse enabling. */
  inspectTarget() {
    const w = this.world;
    return w.hitTest((f) => f !== w.UIParent && f !== w.WorldFrame);
  }

  describe(f) {
    const w = this.world;
    if (!f) return null;
    const r = w.uiRect(f);
    const fmt = (n) => (Math.round(n * 100) / 100).toString();
    const pts = f.points.map((p) => `${p.point} → ${p.rel ? p.rel.debugName() : '(screen)'}:${p.relPoint} ${fmt(p.x)},${fmt(p.y)}`);
    const scripts = [...new Set([...Object.keys(f.scripts), ...Object.keys(f.hooks)])];
    const regions = f.regions.filter((x) => !(x instanceof MaskTexture)).map((x) => (x instanceof FontString ? `FontString "${x.plainText().slice(0, 40)}"` : `Texture ${x.tex ? (x.tex.kind === 'color' ? 'color' : x.tex.kind === 'atlas' ? `atlas ${x.tex.atlas}` : String(x.tex.path ?? x.tex.fileId)) : '(none)'}`));
    return {
      name: f.debugName(), type: f.objectType,
      rect: r ? `${fmt(r.left)}, ${fmt(r.bottom)}  ${fmt(r.width)} × ${fmt(r.height)} (UIParent units)` : 'no rect',
      own: f.rect() ? `${fmt(f.GetLeft())}, ${fmt(f.GetBottom())} (own units, scale ${fmt(f.effectiveScale())})` : '',
      strata: `${f.getStrata()} / level ${f.getLevel()}`,
      alpha: fmt(f.effectiveAlpha()), mouse: f.mouseEnabled, keyboard: f.keyboardEnabled,
      points: pts, scripts, regions, children: f.children.length,
    };
  }
}
