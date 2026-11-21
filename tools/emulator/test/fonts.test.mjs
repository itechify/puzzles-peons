// Font objects from the client's XML, text metrics from the client's TTFs (skipped when not extracted), the
// approximate fallback, and the text-fit audit.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { inlineWorld, noErrors } from './helpers.mjs';
import { CLIENT_FONTS_DIR, loadClientFontMetrics } from '../src/node/index.js';
import { createMeasurer } from '../src/core/fontmetrics.js';
import { approxTextWidth } from '../src/core/text.js';

const haveFonts = fs.existsSync(path.join(CLIENT_FONTS_DIR, 'frizqt__.ttf'));
const noFonts = haveFonts ? false : 'client fonts not extracted (python -I tools/extract/export_fonts.py)';

test('font objects come from the client XML (file, height, flags, shadow, colour)', (t) => {
  const w = inlineWorld('return');
  noErrors(t, w);
  const get = (n) => w.lua(`local p, s, f = ${n}:GetFont(); local x, y = ${n}:GetShadowOffset(); local r, g, b = ${n}:GetTextColor()
    return p, s, f, x, y, string.format("%.2f,%.2f,%.2f", r, g, b)`);
  assert.deepEqual(get('GameFontNormal'), ['Fonts\\FRIZQT__.TTF', 12, '', 1, -1, '1.00,0.82,0.00']);
  assert.deepEqual(get('GameFontHighlightSmall'), ['Fonts\\FRIZQT__.TTF', 10, '', 1, -1, '1.00,1.00,1.00']);
  assert.deepEqual(get('GameFontNormalHuge'), ['Fonts\\FRIZQT__.TTF', 20, '', 1, -1, '1.00,0.82,0.00']);
  assert.deepEqual(get('NumberFontNormal'), ['Fonts\\ARIALN.TTF', 14, 'OUTLINE', 0, 0, '1.00,1.00,1.00']);
  assert.deepEqual(get('GameFontDisable'), ['Fonts\\FRIZQT__.TTF', 12, '', 1, -1, '0.50,0.50,0.50']);
});

test('client font metrics: advance widths from FRIZQT__.TTF and ARIALN.TTF', { skip: noFonts }, () => {
  const m = createMeasurer(loadClientFontMetrics());
  assert.equal(m.source, 'client-fonts');
  // FRIZQT__ is 1000 units per em: "Hello World" advances 5627 units; ARIALN (2048/em) 8678.
  assert.ok(Math.abs(m('Hello World', 12, 'friz') - 67.524) < 1e-6);
  assert.ok(Math.abs(m('Hello World', 12, 'narrow') - 12 * 8678 / 2048) < 1e-6);
  // Kerning is off by default; on, "AV" closes up (FRIZQT__ kerns A-V by -79 units).
  const k = createMeasurer(loadClientFontMetrics(), { kerning: true });
  assert.ok(Math.abs((m('AV', 10, 'friz') - k('AV', 10, 'friz')) - 0.79) < 1e-6);
  // Unknown families and missing tables fall back to the approximation.
  assert.equal(createMeasurer({})('Hello', 12, 'friz'), approxTextWidth('Hello', 12, 'friz'));
});

test('GetStringWidth uses the client font; fonts: "approx" forces the old table', { skip: noFonts }, (t) => {
  const lua = 'FS = UIParent:CreateFontString(nil, "OVERLAY", "GameFontNormal"); FS:SetText("Hello World"); FS:SetPoint("CENTER")';
  const real = inlineWorld(lua, { fonts: 'client' });
  noErrors(t, real);
  assert.ok(Math.abs(real.lua('return FS:GetStringWidth()')[0] - 67.524) < 1e-6);
  const approx = inlineWorld(lua, { fonts: 'approx' });
  assert.ok(Math.abs(approx.lua('return FS:GetStringWidth()')[0] - approxTextWidth('Hello World', 12, 'friz')) < 1e-6);
});

test('textFit flags cut-off, overflowing and tight strings', (t) => {
  // A fixed measurer so the test does not depend on extracted fonts: every character is 0.5 em.
  const measureText = (s, size) => [...s].length * 0.5 * size;
  const w = inlineWorld(`
    F = CreateFrame("Frame", nil, UIParent); F:SetSize(100, 40); F:SetPoint("CENTER")
    local function fs(text) local s = F:CreateFontString(nil, "OVERLAY", "GameFontNormal"); s:SetText(text); return s end
    A = fs("abcdefghijkl"); A:SetPoint("TOPLEFT"); A:SetSize(60, 12); A:SetWordWrap(false)  -- 72 wide in 60
    B = fs("abc def ghi"); B:SetPoint("TOPLEFT", 0, -14); B:SetSize(40, 12)               -- wraps to 3 lines in 1
    C = fs("abcdefghijklmnopqrst"); C:SetPoint("BOTTOMLEFT")                              -- 120 wide, parent 100
    D = fs("abcdefghij"); D:SetPoint("BOTTOMLEFT", 0, 14); D:SetSize(61, 12)               -- 60 in 61: tight
    E = fs("abc def"); E:SetPoint("TOPRIGHT"); E:SetWidth(30); E:SetMaxLines(1)            -- 2 lines, max 1
    G = fs("ok"); G:SetPoint("TOPRIGHT", 0, -20); G:SetSize(30, 12)                       -- fits
    H = fs("aaaa bbbb cccc"); H:SetPoint("BOTTOMRIGHT"); H:SetSize(54.5, 24)               -- 2 lines; 3 if 5% wider
    local function button(label, y)
      local b = CreateFrame("Button", nil, UIParent); b:SetSize(60, 20); b:SetPoint("TOP", 0, y)
      b:SetNormalFontObject("GameFontNormal"); b:SetText(label)
    end
    button("abcdefghijklmn", -10)  -- 84 wide on a 60 button
    button("klmnopqrst", -40)      -- 60 on 60: fits, past the edges if 5% wider
  `, { measureText });
  noErrors(t, w);
  const got = w.textFit().map((f) => `${f.kind}${f.axis ? '/' + f.axis : ''}:${f.text}`).sort();
  assert.deepEqual(got, [
    'height:abc def', 'height:abc def ghi', 'outside:abcdefghijklmn', 'outside:abcdefghijklmnopqrst',
    'tight/height:aaaa bbbb cccc', 'tight/parent:klmnopqrst', 'tight/width:abcdefghij', 'width:abcdefghijkl',
  ]);
  const a = w.textFit().find((f) => f.text === 'abcdefghijkl');
  assert.equal(a.marginal, false); // 72 in 60 is cut whatever the calibration
});
