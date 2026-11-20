// Compares emulator numeric/string/stdlib semantics against the repo's real Lua 5.1 interpreter (skipped if absent).
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { HERE, inlineWorld, noErrors } from './helpers.mjs';

const repoLua = path.resolve(HERE, '..', '..', '..', '_scratch', 'lua', process.platform === 'win32' ? 'lua5.1.exe' : 'lua5.1');

function runReal(probe) {
  for (const bin of [repoLua, 'lua5.1']) {
    const r = spawnSync(bin, ['-'], { input: probe, encoding: 'utf8' });
    // The repo's Lua 5.1.5 build links the legacy MSVC CRT, which prints 3-digit exponents (1e+014). The modern
    // client's CRT prints 1e+14, which is what the emulator does, so normalize.
    if (!r.error && r.status === 0) {
      return r.stdout.replace(/\r/g, '').trimEnd().split('\n').map((l) => l.replace(/e([+-])0(\d\d)\b/g, 'e$1$2'));
    }
  }
  return null;
}

for (const [file, what] of [['numeric-probe.lua', 'numeric semantics'], ['stdlib-probe.lua', 'stdlib leniency (format, rep, ipairs, select, log, ...)']]) {
  const probe = fs.readFileSync(path.join(HERE, 'lua', file), 'utf8');
  const real = runReal(probe);
  test(`${what} match real Lua 5.1`, { skip: real ? false : 'no Lua 5.1 binary (scripts/setup-lua.sh)' }, (t) => {
    const w = inlineWorld(probe);
    noErrors(t, w);
    const emu = w.getChat().map((m) => m.text);
    assert.deepEqual(emu, real);
  });
}
