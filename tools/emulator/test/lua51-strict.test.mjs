// Places where Lua 5.3 (Fengari) is more forgiving than WoW's Lua 5.1 and `luac5.1 -p` cannot help: the
// emulator must fail (or behave) like the client. Comparisons against a real 5.1 binary are in lua51-oracle.test.mjs.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { HERE, inlineWorld, noErrors } from './helpers.mjs';

const firstError = (w) => (w.getErrors()[0] || {}).message || '';

test('string escapes \\x, \\z and \\u{} are load errors (5.1 would silently read them as x, z, u)', () => {
  for (const [esc, src] of [['x', 'local s = "a\\x41"'], ['z', "local s = 'a\\z\n   b'"], ['u', 'local s = "\\u{48}"']]) {
    const w = inlineWorld(`local ok = 1\n${src}\n`);
    const msg = firstError(w);
    assert.match(msg, new RegExp(`Main\\.lua:2: string escape '\\\\${esc}'`), `\\${esc}: ${msg}`);
  }
  // Escaped backslashes, long strings and comments are fine.
  const w = inlineWorld('local a = "creature\\\\zombie\\\\x.m2"\nlocal b = [[\\x41]]\n-- "\\x41"\nOUT = a .. b');
  assert.deepEqual(w.getErrors(), []);
  assert.equal(w.lua('return OUT')[0], 'creature\\zombie\\x.m2\\x41');
  // loadstring and /run go through the same check.
  assert.match(String(w.lua('return select(2, loadstring([[return "\\x41"]]))')[0]), /string escape '\\x'/);
});

test('xpcall passes extra arguments (the client does, Blizzard_SharedXMLBase/FunctionUtil.lua relies on it)', (t) => {
  const w = inlineWorld('A, B, C = xpcall(function(x, y) return x + y end, function(e) return e end, 2, 3)');
  noErrors(t, w);
  assert.deepEqual(w.lua('return A, B, C'), [true, 5, undefined]);
});

test('__len, __pairs and __ipairs on tables are refused; __index still works', (t) => {
  for (const mm of ['__len', '__pairs', '__ipairs']) {
    const w = inlineWorld(`local t = setmetatable({}, { ${mm} = function() end })`);
    assert.match(firstError(w), new RegExp(`Main\\.lua:1: metamethod ${mm} does not work on tables`));
  }
  const w = inlineWorld('local P = setmetatable({}, { __index = { 1, 2, 3 } })\nN = 0 for _ in ipairs(P) do N = N + 1 end\nV = P[2]');
  noErrors(t, w);
  assert.deepEqual(w.lua('return N, V'), [0, 2]); // 5.1 ipairs is raw: a proxy table has no array part
});

// Lua 5.2+/5.3 additions, plus what the client removes from stock 5.1 (os, io, require). Whether the client
// keeps 5.1's load(func) is unconfirmed (no ui-source use), so it is not asserted here.
test('Lua 5.2+/5.3 library names and client-removed libraries are absent; WoW globals date/time are present', (t) => {
  const w = inlineWorld('');
  noErrors(t, w);
  const names = ['table.pack', 'table.unpack', 'table.move', 'math.type', 'math.tointeger', 'string.pack', 'utf8', 'rawlen', 'os', 'require', 'io'];
  for (const n of names) assert.equal(w.lua(`return type(${n})`)[0], 'nil', n);
  assert.deepEqual(w.lua('return type(date), type(time), type(time()), type(unpack), type(loadstring)'), ['function', 'function', 'number', 'function', 'function']);
});

test('string.format of inf/nan with %f prints inf/nan (not JavaScript "Infinity")', (t) => {
  const w = inlineWorld('');
  noErrors(t, w);
  assert.deepEqual(w.lua('return string.format("%.1f|%5.2f|%f", 1/0, -1/0, 0/0)'), ['inf| -inf|nan']);
});

// Per-function limits of Lua 5.1 (200 locals, 60 upvalues, 250 registers, 200 C levels). Fengari (5.3) allows
// 255 upvalues, so the emulator cannot catch these: scripts/test.sh compiles every addon file with luac5.1, which
// does. This test proves that guard works.
const repoLuac = path.resolve(HERE, '..', '..', '..', '_scratch', 'lua', process.platform === 'win32' ? 'luac5.1.exe' : 'luac5.1');
const luac = [repoLuac, 'luac5.1'].find((b) => !spawnSync(b, ['-v']).error);
test('luac5.1 -p (scripts/test.sh) rejects code over the 5.1 per-function limits', { skip: luac ? false : 'no luac5.1 (scripts/setup-lua.sh)' }, () => {
  const cases = {
    locals: `local function f()\n${Array.from({ length: 201 }, (_, i) => `local v${i} = ${i}`).join('\n')}\nend\n`,
    upvalues: `${Array.from({ length: 61 }, (_, i) => `local u${i} = ${i}`).join('\n')}\nlocal function g() return ${Array.from({ length: 61 }, (_, i) => `u${i}`).join(' + ')} end\n`,
    registers: `local x = f(${Array.from({ length: 260 }, (_, i) => `g${i}`).join(', ')})\n`,
    nesting: `local x = ${'('.repeat(210)}1${')'.repeat(210)}\n`,
  };
  const dir = fs.mkdtempSync(path.join(fs.realpathSync(process.env.TEMP || process.env.TMPDIR || '/tmp'), 'pp-luac-'));
  try {
    for (const [name, src] of Object.entries(cases)) {
      const f = path.join(dir, `${name}.lua`);
      fs.writeFileSync(f, src);
      const r = spawnSync(luac, ['-p', f], { encoding: 'utf8' });
      assert.notEqual(r.status, 0, `${name}: luac5.1 accepted it`);
      assert.match(r.stderr, /more than 200 local|more than 60 upvalues|too complex|too many syntax levels/, `${name}: ${r.stderr}`);
    }
    // A 5000-entry table constructor is fine in 5.1 (constructors flush every 50 items).
    const big = path.join(dir, 'big.lua');
    fs.writeFileSync(big, `local t = {${Array.from({ length: 5000 }, (_, i) => `{a=${i},b="x${i}"}`).join(',')}}\n`);
    assert.equal(spawnSync(luac, ['-p', big]).status, 0);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});
