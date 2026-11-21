// JS value -> SavedVariables Lua text (for seeding createWorld({ savedVariables: { DB: {...} } })).
export function jsToLua(v, indent = '') {
  if (v === null || v === undefined) return 'nil';
  if (typeof v === 'number') return Number.isFinite(v) ? (Number.isInteger(v) ? String(v) : v.toPrecision(17).replace(/\.?0+$/, '')) : (Number.isNaN(v) ? '0/0' : (v > 0 ? 'math.huge' : '-math.huge'));
  if (typeof v === 'boolean') return String(v);
  if (typeof v === 'string') return JSON.stringify(v).replace(/\\u([0-9a-f]{4})/gi, (m, h) => `\\${parseInt(h, 16)}`);
  const inner = `${indent}\t`;
  const parts = [];
  if (Array.isArray(v)) v.forEach((x, i) => parts.push(`${inner}[${i + 1}] = ${jsToLua(x, inner)},`));
  else for (const [k, x] of Object.entries(v)) {
    const key = /^-?\d+(\.\d+)?$/.test(k) ? `[${k}]` : `[${JSON.stringify(k)}]`;
    parts.push(`${inner}${key} = ${jsToLua(x, inner)},`);
  }
  return `{\n${parts.join('\n')}\n${indent}}`;
}
export function jsToLuaAssignments(obj) {
  return `${Object.entries(obj).map(([k, v]) => `${k} = ${jsToLua(v)}`).join('\n')}\n`;
}
