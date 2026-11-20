// TOC parsing.

export function parseToc(text) {
  const meta = {};
  const files = [];
  for (const raw of text.split(/\r?\n/)) {
    const line = raw.trim();
    if (!line) continue;
    const m = /^##\s*([^:]+?)\s*:\s*(.*)$/.exec(line);
    if (m) { meta[m[1]] = m[2].trim(); continue; }
    if (line.startsWith('#')) continue;
    // strip client-side load conditions like "File.lua [AllowLoadGameType mainline]"
    const file = line.replace(/\s+\[.*\]\s*$/, '').replace(/\\/g, '/');
    files.push(file);
  }
  const sv = (meta.SavedVariables || '').split(',').map((s) => s.trim()).filter(Boolean);
  const svpc = (meta.SavedVariablesPerCharacter || '').split(',').map((s) => s.trim()).filter(Boolean);
  return { meta, files, savedVariables: sv, savedVariablesPerCharacter: svpc };
}
