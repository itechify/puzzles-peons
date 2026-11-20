import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createWorld, memoryStore } from '../src/node/index.js';

export const HERE = path.dirname(fileURLToPath(import.meta.url));
export const FIXTURE = path.join(HERE, '..', 'fixtures', 'grid');

export function fixtureWorld(opts = {}) {
  return createWorld({ toc: FIXTURE, store: opts.store || memoryStore(), ...opts });
}

/** Builds a world around inline Lua (one file). */
export function inlineWorld(lua, opts = {}) {
  return createWorld({
    addon: {
      name: 'Inline',
      toc: '## Interface: 16001\n## SavedVariables: InlineDB\nMain.lua\n',
      files: { 'Main.lua': lua },
    },
    store: opts.store || memoryStore(),
    ...opts,
  });
}

export function noErrors(t, world) {
  const errs = world.getErrors();
  if (errs.length) t.assert.fail(`Lua errors:\n${errs.map((e) => `${e.message}\n${e.stack}`).join('\n\n')}`);
}

/** Center of fixture board cell (r, c) in UIParent coordinates. */
export function cellCenter(world, r, c) {
  const b = world.uiRect(world.getFrame('GridFixtureBoard'));
  const scale = world.getFrame('GridFixtureBoard').GetEffectiveScale() / world.UIParent.GetEffectiveScale();
  const cell = 48 * scale;
  return [b.left + (c - 0.5) * cell, b.top - (r - 0.5) * cell];
}
