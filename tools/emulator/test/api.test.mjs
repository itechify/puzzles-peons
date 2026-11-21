import { test } from 'node:test';
import assert from 'node:assert/strict';
import { inlineWorld, noErrors } from './helpers.mjs';

const close = (a, b, eps = 1e-6) => Math.abs(a - b) <= eps;

test('anchor math: UIParent scale 0.64 and 1.0, nested SetScale, GetCursorPosition', (t) => {
  for (const uiScale of [0.64, 1.0]) {
    const w = inlineWorld(`
      P = CreateFrame("Frame", "P", UIParent)
      P:SetSize(200, 100)
      P:SetPoint("BOTTOMLEFT", 100, 50)
      C = CreateFrame("Frame", "C", P)
      C:SetScale(2)
      C:SetSize(10, 10)
      C:SetPoint("TOPRIGHT", P, "TOPRIGHT", -5, -5)
      T = C:CreateTexture()
      T:SetPoint("TOPLEFT", 1, -1)
      T:SetPoint("BOTTOMRIGHT", -1, 1)
      S = CreateFrame("Frame", "S", P)
      S:SetPoint("LEFT", P, "LEFT")
      S:SetPoint("RIGHT", P, "CENTER")
      S:SetHeight(20)
    `, { uiScale });
    noErrors(t, w);
    const g = (e) => w.lua(`return ${e}`);
    const [sw, sh] = g('GetScreenWidth(), GetScreenHeight()');
    assert.ok(close(sh, 768 / uiScale) && close(sw, (768 * 16 / 9) / uiScale), `screen ${sw}x${sh}`);
    assert.ok(close(g('UIParent:GetEffectiveScale()')[0], uiScale));
    assert.deepEqual(g('P:GetLeft(), P:GetBottom(), P:GetWidth(), P:GetHeight()'), [100, 50, 200, 100]);
    // C: scale 2 -> its own coordinate space is half of P's. P's TOPRIGHT in P units = (300, 150) -> C units (150, 75).
    const [cl, cb, cw, ch] = g('C:GetLeft(), C:GetBottom(), C:GetWidth(), C:GetHeight()');
    assert.ok(close(cl, 150 - 5 - 10) && close(cb, 75 - 5 - 10) && close(cw, 10) && close(ch, 10), `C rect ${cl},${cb} ${cw}x${ch}`);
    assert.ok(close(g('C:GetEffectiveScale()')[0], 2 * uiScale));
    const [tl, tb, tw] = g('T:GetLeft(), T:GetBottom(), T:GetWidth()');
    assert.ok(close(tl, cl + 1) && close(tb, cb + 1) && close(tw, 8));
    assert.deepEqual(g('S:GetLeft(), S:GetWidth()'), [100, 100]);
    // GetCursorPosition = UIParent coords * UIParent effective scale
    w.mouseMove(150, 80);
    const [x, y] = g('GetCursorPosition()');
    assert.ok(close(x, 150 * uiScale) && close(y, 80 * uiScale));
    assert.equal(g('P:IsMouseOver()')[0], true);
    assert.equal(g('C:IsMouseOver()')[0], false);
    // child of C at C's center, in UIParent units
    const cr = w.uiRect(w.getFrame('C'));
    assert.ok(close(cr.width, 20) && close(cr.right, 300 - 10), `C in UIParent units ${JSON.stringify(cr)}`);
  }
});

test('anchor errors match the client: self anchor, dependency loop, bad point', (t) => {
  const w = inlineWorld(`
    A = CreateFrame("Frame", "A", UIParent)
    B = CreateFrame("Frame", "B", UIParent)
    B:SetPoint("TOP", A, "BOTTOM")
    ok1, e1 = pcall(function() A:SetPoint("CENTER", A) end)
    ok2, e2 = pcall(function() A:SetPoint("TOP", B, "BOTTOM") end)
    ok3, e3 = pcall(function() A:SetPoint("MIDDLE") end)
  `);
  noErrors(t, w);
  const [ok1, e1, ok2, e2, ok3, e3] = w.lua('return ok1, e1, ok2, e2, ok3, e3');
  assert.equal(ok1, false); assert.match(e1, /Main\.lua:5: .*Cannot anchor to itself/);
  assert.equal(ok2, false); assert.match(e2, /dependent on it/);
  assert.equal(ok3, false); assert.match(e3, /Invalid point 'MIDDLE'/);
});

test('C_Timer: After, NewTimer:Cancel, NewTicker iterations, After(0) inside a callback runs next frame', (t) => {
  const w = inlineWorld(`
    log = {}
    local function add(s) log[#log + 1] = s end
    C_Timer.After(0.5, function() add("after") end)
    local timer = C_Timer.NewTimer(0.3, function() add("cancelled!") end)
    timer:Cancel()
    C_Timer.NewTicker(0.1, function(self) add("tick") end, 3)
    C_Timer.After(0, function() add("zero") C_Timer.After(0, function() add("zero2") end) end)
    function Count(s) local n = 0 for _, v in ipairs(log) do if v == s then n = n + 1 end end return n end
  `);
  const count = (s) => w.lua(`return Count("${s}")`)[0];
  w.advance(w.frameMs);
  assert.equal(count('zero'), 1); assert.equal(count('zero2'), 0);
  w.advance(w.frameMs);
  assert.equal(count('zero2'), 1);
  w.advance(400);
  assert.equal(count('after'), 0);
  assert.equal(count('tick'), 3);
  w.advance(100);
  assert.equal(count('after'), 1);
  w.advance(1000);
  assert.equal(count('tick'), 3);
  assert.equal(count('cancelled!'), 0);
  noErrors(t, w);
});

test('OnUpdate elapsed sums to advanced time and only runs while visible', (t) => {
  const w = inlineWorld(`
    total = 0 calls = 0
    F = CreateFrame("Frame", "F", UIParent)
    F:SetScript("OnUpdate", function(self, elapsed) total = total + elapsed calls = calls + 1 end)
  `);
  w.advance(1000);
  const [total, calls] = w.lua('return total, calls');
  assert.ok(close(total, 1, 1e-9), `total ${total}`);
  assert.equal(calls, 60);
  w.lua('F:Hide()');
  w.advance(500);
  assert.equal(w.lua('return calls')[0], 60);
  assert.ok(close(w.lua('return GetTime()')[0] - 1000, 1.5, 1e-9));
  noErrors(t, w);
});

test('animation: translation + scale effects, looping and SetToFinalAlpha', (t) => {
  const w = inlineWorld(`
    F = CreateFrame("Frame", "F", UIParent)
    F:SetSize(100, 100) F:SetPoint("CENTER")
    G = F:CreateAnimationGroup()
    local tr = G:CreateAnimation("Translation") tr:SetOffset(50, 0) tr:SetDuration(1)
    local a = G:CreateAnimation("Alpha") a:SetFromAlpha(1) a:SetToAlpha(0) a:SetDuration(1)
    G:SetToFinalAlpha(true)
    loops = 0
    H = F:CreateAnimationGroup() H:SetLooping("REPEAT")
    local s = H:CreateAnimation("Scale") s:SetScaleFrom(1, 1) s:SetScaleTo(2, 2) s:SetDuration(0.5)
    H:SetScript("OnLoop", function() loops = loops + 1 end)
  `);
  const F = w.getFrame('F');
  w.lua('G:Play()');
  w.advance(500);
  const e = w.animEffects.get(F);
  const s = F.effectiveScale();
  assert.ok(close(e.matrix[4], 25 * s, 1e-6), `translate x ${e.matrix[4]}`);
  assert.ok(close(e.alpha, 0.5, 0.02));
  assert.ok(close(w.lua('return F:GetLeft()')[0], w.lua('return (GetScreenWidth() - 100) / 2')[0]), 'animations do not move the layout rect');
  w.advance(600);
  assert.equal(w.lua('return G:IsPlaying(), F:GetAlpha()').join(','), 'false,0');
  w.lua('H:Play()');
  w.advance(1100);
  assert.equal(w.lua('return loops')[0], 2);
  assert.equal(w.lua('return H:IsPlaying()')[0], true);
  noErrors(t, w);
});

test('visibility scripts, mouse enter/leave, click registration and drag start/stop', (t) => {
  const w = inlineWorld(`
    ev = {}
    local function add(s) ev[#ev + 1] = s end
    P = CreateFrame("Frame", "P", UIParent)
    P:SetSize(300, 300) P:SetPoint("CENTER")
    K = CreateFrame("Frame", "K", P)
    K:SetScript("OnShow", function() add("K:OnShow") end)
    K:SetScript("OnHide", function() add("K:OnHide") end)
    B = CreateFrame("Button", "B", P)
    B:SetSize(50, 20) B:SetPoint("CENTER")
    B:RegisterForClicks("AnyUp")
    B:RegisterForDrag("LeftButton")
    B:SetScript("OnEnter", function() add("enter") end)
    B:SetScript("OnLeave", function() add("leave") end)
    B:SetScript("OnClick", function(_, btn, down) add("click:" .. btn .. ":" .. tostring(down)) end)
    B:SetScript("OnDragStart", function() add("dragstart") end)
    B:SetScript("OnDragStop", function() add("dragstop") end)
    function Ev() return table.concat(ev, ",") end
  `);
  const ev = () => w.lua('return Ev()')[0];
  w.lua('P:Hide() P:Show()');
  assert.equal(ev(), 'K:OnHide,K:OnShow');
  w.lua('ev = {}');
  w.clickFrame('B', 'RightButton');
  assert.equal(ev(), 'enter,click:RightButton:false');
  w.lua('ev = {}');
  const [x, y] = w.centerOf('B');
  w.mouseDown(x, y);
  w.mouseMove(x + 10, y);
  w.mouseUp(x + 10, y);
  assert.equal(ev(), 'dragstart,dragstop', 'no OnClick after a drag');
  w.lua('ev = {}');
  w.mouseMove(0, 0);
  assert.equal(ev(), 'leave');
  w.lua('B:Disable() ev = {}');
  w.clickFrame('B');
  assert.equal(ev(), '', 'disabled buttons do not click or run motion scripts');
  noErrors(t, w);
});

test('client-like errors are reported with file:line and tracebacks, without crashing', (t) => {
  const w = inlineWorld(`
    local f = CreateFrame("Frame", nil, UIParent)
    local fs = f:CreateFontString(nil, "ARTWORK")
    local ok, err = pcall(fs.SetText, fs, "hi")
    FontErr = err
    f:SetScript("OnUpdate", function() NotARealApi() end)
    ok2, err2 = pcall(function() f:SetBackdrop({}) end)
  `);
  assert.match(w.lua('return FontErr')[0], /Font not set/);
  assert.match(w.lua('return err2')[0], /method 'SetBackdrop'/);
  w.advance(w.frameMs); w.advance(w.frameMs);
  const errs = w.getErrors();
  assert.equal(errs.length, 1);
  assert.match(errs[0].message, /Main\.lua:6: attempt to call a nil value \(global 'NotARealApi'\).*emulator/);
  assert.match(errs[0].stack, /stack traceback/);
  assert.equal(errs[0].count, 2);
  assert.ok(w.getMissingGlobals().some((g) => g.name === 'NotARealApi'));
});

test('Lua 5.3-only syntax and library functions are rejected like WoW Lua 5.1', (t) => {
  const w = inlineWorld('local x = 7 // 2\n');
  assert.match(w.getErrors()[0].message, /Main\.lua:1: floor division/);
  const w2 = inlineWorld('X = table.unpack == nil and unpack ~= nil and math.type == nil and utf8 == nil and os == nil and type(date) == "function"\n');
  noErrors(t, w2);
  assert.equal(w2.lua('return X')[0], true);
});
