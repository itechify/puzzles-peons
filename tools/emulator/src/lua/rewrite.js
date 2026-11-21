// Source rewriting so Fengari (Lua 5.3, 32-bit integers) behaves like WoW's Lua 5.1 (all numbers are doubles).
//
// 1. Integer numeric literals become float literals (`16807` -> `16807.0`, `0xFF` -> `255.0`). Together with
//    LUA_COMPAT_FLOATSTRING (tostring(3.0) == "3") and float-returning math wrappers in the prelude, arithmetic
//    no longer wraps at 2^31 and integral values still print without ".0".
// 2. Syntax that Lua 5.3 accepts but WoW's Lua 5.1 rejects is reported as a load error:
//    `//`, `&`, `|`, `~` (bitwise), `<<`, `>>`, `goto`, `::label::`, and the string escapes `\x..`, `\z`, `\u{..}`
//    (5.1 does not reject those: it silently drops the backslash, so "\x41" is "x41". Flagging them is stricter).
// Line numbers are preserved (only same-line insertions).

export function rewriteLuaSource(src) {
  const out = [];
  const problems = [];
  let i = 0; let line = 1; let last = 0;
  const n = src.length;
  const flush = (to) => { if (to > last) out.push(src.slice(last, to)); last = to; };
  const isDigit = (c) => c >= '0' && c <= '9';
  const isHex = (c) => /[0-9a-fA-F]/.test(c);
  const isIdStart = (c) => /[A-Za-z_]/.test(c);
  const isId = (c) => /[A-Za-z0-9_]/.test(c);
  const countLines = (a, b) => { for (let k = a; k < b; k++) if (src.charCodeAt(k) === 10) line++; };

  const longBracketLevel = (pos) => {
    // at '[' : returns level if it is [=*[ else -1
    let k = pos + 1; let lvl = 0;
    while (src[k] === '=') { lvl++; k++; }
    return src[k] === '[' ? lvl : -1;
  };
  const skipLong = (pos, lvl) => {
    const close = ']' + '='.repeat(lvl) + ']';
    const end = src.indexOf(close, pos);
    const stop = end < 0 ? n : end + close.length;
    countLines(pos, stop);
    return stop;
  };

  // Skip a leading shebang line
  if (src.startsWith('#')) { while (i < n && src[i] !== '\n') i++; }

  while (i < n) {
    const c = src[i];
    if (c === '\n') { line++; i++; continue; }
    if (c === '-' && src[i + 1] === '-') {
      if (src[i + 2] === '[') {
        const lvl = longBracketLevel(i + 2);
        if (lvl >= 0) { i = skipLong(i + 2, lvl); continue; }
      }
      while (i < n && src[i] !== '\n') i++;
      continue;
    }
    if (c === '[') {
      const lvl = longBracketLevel(i);
      if (lvl >= 0) { i = skipLong(i, lvl); continue; }
      i++; continue;
    }
    if (c === '"' || c === "'") {
      i++;
      while (i < n && src[i] !== c) {
        if (src[i] === '\\') {
          const e = src[i + 1];
          if (e === '\n') line++;
          else if (e === 'x' || e === 'z' || e === 'u') {
            problems.push({ line, message: `string escape '\\${e}' is Lua 5.2+; WoW's Lua 5.1 drops the backslash ("\\${e}" reads as "${e}")` });
          }
          i += 2; continue;
        }
        if (src[i] === '\n') { line++; break; } // unfinished string; let the parser complain
        i++;
      }
      i++;
      continue;
    }
    if (isIdStart(c)) {
      const s = i;
      while (i < n && isId(src[i])) i++;
      const word = src.slice(s, i);
      if (word === 'goto') problems.push({ line, message: "'goto' is Lua 5.2+ and does not exist in WoW's Lua 5.1" });
      continue;
    }
    if (isDigit(c) || (c === '.' && isDigit(src[i + 1] || ''))) {
      const s = i;
      let isFloat = false;
      if (c === '0' && (src[i + 1] === 'x' || src[i + 1] === 'X')) {
        i += 2;
        while (i < n && (isHex(src[i]) || src[i] === '.')) { if (src[i] === '.') isFloat = true; i++; }
        if (src[i] === 'p' || src[i] === 'P') {
          isFloat = true; i++;
          if (src[i] === '+' || src[i] === '-') i++;
          while (i < n && isDigit(src[i])) i++;
        }
        if (!isFloat) {
          flush(s);
          const v = parseInt(src.slice(s + 2, i), 16);
          out.push(Number.isFinite(v) ? `${v}.0` : src.slice(s, i));
          last = i;
        }
        continue;
      }
      while (i < n && (isDigit(src[i]) || src[i] === '.')) {
        if (src[i] === '.') {
          if (src[i + 1] === '.') break; // `1..x` concat (unusual but legal with a space in 5.1)
          isFloat = true;
        }
        i++;
      }
      if (src[i] === 'e' || src[i] === 'E') {
        isFloat = true; i++;
        if (src[i] === '+' || src[i] === '-') i++;
        while (i < n && isDigit(src[i])) i++;
      }
      if (!isFloat && !isIdStart(src[i] || ' ')) {
        flush(i);
        out.push('.0');
      }
      continue;
    }
    // operators
    if (c === '/' && src[i + 1] === '/') { problems.push({ line, message: "floor division '//' is Lua 5.3; use math.floor(a / b) (WoW runs Lua 5.1)" }); i += 2; continue; }
    if (c === '&') { problems.push({ line, message: "bitwise '&' is Lua 5.3; use bit.band (WoW runs Lua 5.1)" }); i++; continue; }
    if (c === '|') { problems.push({ line, message: "bitwise '|' is Lua 5.3; use bit.bor (WoW runs Lua 5.1)" }); i++; continue; }
    if (c === '<' && src[i + 1] === '<') { problems.push({ line, message: "shift '<<' is Lua 5.3; use bit.lshift (WoW runs Lua 5.1)" }); i += 2; continue; }
    if (c === '>' && src[i + 1] === '>') { problems.push({ line, message: "shift '>>' is Lua 5.3; use bit.rshift (WoW runs Lua 5.1)" }); i += 2; continue; }
    if (c === '~' && src[i + 1] !== '=') { problems.push({ line, message: "bitwise '~' is Lua 5.3 (WoW runs Lua 5.1)" }); i++; continue; }
    if (c === '~') { i += 2; continue; }
    if (c === ':' && src[i + 1] === ':') { problems.push({ line, message: "'::label::' is Lua 5.2+ (WoW runs Lua 5.1)" }); i += 2; continue; }
    i++;
  }
  flush(n);
  return { code: out.join(''), problems };
}
