// Lets `node --test tools/emulator/test/` work: Node resolves the directory to this file, which loads every
// *.test.mjs next to it. (You can also run a single file: node --test tools/emulator/test/api.test.mjs)
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const dir = path.dirname(fileURLToPath(import.meta.url));
for (const f of fs.readdirSync(dir).filter((n) => n.endsWith('.test.mjs')).sort()) {
  await import(new URL(f, import.meta.url));
}
