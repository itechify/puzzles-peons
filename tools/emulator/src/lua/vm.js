// Thin Lua <-> JS bridge on top of Fengari.
//
// Conventions:
// - Every emulated widget is a JS object with a `_luaRef` registry reference to its Lua table. The Lua table
//   holds the JS object as light userdata at key [0] (like WoW's frame[0] userdata) and has the widget's
//   method table as __index. Converting a Lua table with [0] back to JS yields the JS object.
// - JS functions exposed to Lua receive converted arguments (nil -> undefined) and may return a single value,
//   `multi(...)` for multiple returns, or undefined for none. Throwing an `ApiError` raises a Lua error whose
//   message is prefixed with the calling Lua location, like luaL_error.
// - Every call from JS into Lua is protected (pcall + traceback). Errors go to `onError` and never throw.

import { rewriteLuaSource } from './rewrite.js';

export class Multi {
  constructor(values) { this.values = values; }
}
export const multi = (...values) => new Multi(values);

/** An error caused by Lua code misusing an API. Its message becomes the Lua error message. */
export class ApiError extends Error {}

export class LuaFunction {
  constructor(vm, ref) { this.vm = vm; this.ref = ref; }
  call(args, label) { return this.vm.call(this, args || [], label); }
}

export class LuaVM {
  constructor(fengari, { onError, onNativeError } = {}) {
    this.fengari = fengari;
    const { lua, lauxlib, lualib } = fengari;
    this.lua = lua; this.lauxlib = lauxlib;
    this.onError = onError || ((e) => console.error(e.message));
    this.onNativeError = onNativeError || (() => {});
    const L = this.L = lauxlib.luaL_newstate();
    lualib.luaL_openlibs(L);
    this._strCache = new Map();
    this.REG = lua.LUA_REGISTRYINDEX;

    lua.lua_atnativeerror(L, (L2) => {
      const e = lua.lua_touserdata(L2, -1);
      let msg;
      if (e instanceof ApiError) msg = e.message;
      else {
        msg = `[emulator JS error] ${e && e.message ? e.message : String(e)}`;
        this.onNativeError(e);
      }
      lua.lua_pushstring(L2, this.ls(msg));
      return 1;
    });

    // Message handler used for every protected call: message + traceback, with hints for missing APIs.
    lua.lua_pushcfunction(L, (L2) => {
      let msg = lua.lua_tojsstring(L2, 1);
      if (msg === null) {
        lauxlib.luaL_tolstring(L2, 1);
        msg = lua.lua_tojsstring(L2, -1);
        lua.lua_pop(L2, 1);
      }
      msg = decorateMissingApi(msg);
      lauxlib.luaL_traceback(L2, L2, this.ls(msg), 1);
      return 1;
    });
    this.tracebackRef = lauxlib.luaL_ref(L, this.REG);
  }

  ls(s) {
    // to_luastring with a small cache for short, frequently pushed strings (method names, event names)
    if (s.length < 40) {
      let v = this._strCache.get(s);
      if (!v) { v = this.fengari.to_luastring(s); if (this._strCache.size < 5000) this._strCache.set(s, v); }
      return v;
    }
    return this.fengari.to_luastring(s);
  }

  // ---------------------------------------------------------------- conversion
  toJS(idx, depth = 0) {
    const { lua } = this; const L = this.L;
    switch (lua.lua_type(L, idx)) {
      case lua.LUA_TNONE:
      case lua.LUA_TNIL: return undefined;
      case lua.LUA_TBOOLEAN: return lua.lua_toboolean(L, idx);
      case lua.LUA_TNUMBER: return lua.lua_tonumber(L, idx);
      case lua.LUA_TSTRING: return lua.lua_tojsstring(L, idx);
      case lua.LUA_TTABLE: {
        lua.lua_rawgeti(L, idx, 0);
        if (lua.lua_type(L, -1) === lua.LUA_TLIGHTUSERDATA) {
          const obj = lua.lua_touserdata(L, -1);
          lua.lua_pop(L, 1);
          return obj;
        }
        lua.lua_pop(L, 1);
        if (depth > 12) return {};
        return this.tableToJS(idx, depth);
      }
      case lua.LUA_TFUNCTION: {
        lua.lua_pushvalue(L, idx);
        return new LuaFunction(this, this.lauxlib.luaL_ref(L, this.REG));
      }
      case lua.LUA_TLIGHTUSERDATA: return lua.lua_touserdata(L, idx);
      default: return null;
    }
  }

  tableToJS(idx, depth) {
    const { lua } = this; const L = this.L;
    const abs = lua.lua_absindex(L, idx);
    const out = {};
    lua.lua_pushnil(L);
    while (lua.lua_next(L, abs) !== 0) {
      const kt = lua.lua_type(L, -2);
      let key;
      if (kt === lua.LUA_TSTRING) key = lua.lua_tojsstring(L, -2);
      else if (kt === lua.LUA_TNUMBER) key = lua.lua_tonumber(L, -2);
      else if (kt === lua.LUA_TBOOLEAN) key = String(lua.lua_toboolean(L, -2));
      // Nested functions are dropped: converting them would leak registry refs (e.g. ColorMixin methods).
      if (key !== undefined && lua.lua_type(L, -1) !== lua.LUA_TFUNCTION) out[key] = this.toJS(-1, depth + 1);
      lua.lua_pop(L, 1);
    }
    return out;
  }

  push(v) {
    const { lua } = this; const L = this.L;
    if (v === undefined || v === null) { lua.lua_pushnil(L); return; }
    switch (typeof v) {
      case 'number': lua.lua_pushnumber(L, v); return; // always a float: 5.1-like numbers
      case 'string': lua.lua_pushstring(L, this.ls(v)); return;
      case 'boolean': lua.lua_pushboolean(L, v); return;
      case 'function': this.pushFunction(v); return;
      default: break;
    }
    if (v._luaRef !== undefined) { lua.lua_rawgeti(L, this.REG, v._luaRef); return; }
    if (v instanceof LuaFunction) { lua.lua_rawgeti(L, this.REG, v.ref); return; }
    if (Array.isArray(v)) {
      lua.lua_createtable(L, v.length, 0);
      for (let i = 0; i < v.length; i++) { this.push(v[i]); lua.lua_rawseti(L, -2, i + 1); }
      return;
    }
    lua.lua_createtable(L, 0, 4);
    for (const k of Object.keys(v)) {
      const n = Number(k);
      if (Number.isInteger(n) && String(n) === k) lua.lua_pushnumber(L, n); else lua.lua_pushstring(L, this.ls(k));
      this.push(v[k]);
      lua.lua_rawset(L, -3);
    }
  }

  /** Wrap a JS function as a Lua C function. fn receives converted args. */
  pushFunction(fn, name) {
    this.lua.lua_pushcfunction(this.L, this.wrap(fn, name, 1));
  }

  wrap(fn, name, firstArg) {
    const { lua } = this;
    return (L) => {
      let result; let err;
      try {
        const n = lua.lua_gettop(L);
        const args = new Array(Math.max(0, n - firstArg + 1));
        for (let i = firstArg; i <= n; i++) args[i - firstArg] = this.toJS(i);
        result = fn(...args);
      } catch (e) {
        if (isLuaThrow(e)) throw e;
        err = e;
      }
      if (err) return this.raise(err);
      return this.pushResults(result);
    };
  }

  pushResults(result) {
    if (result === undefined) return 0;
    if (result instanceof Multi) {
      for (const v of result.values) this.push(v);
      return result.values.length;
    }
    this.push(result);
    return 1;
  }

  raise(err) {
    const { lua, lauxlib } = this; const L = this.L;
    let msg;
    if (err instanceof ApiError) msg = err.message;
    else {
      msg = `[emulator JS error] ${err && err.message ? err.message : String(err)}`;
      this.onNativeError(err);
    }
    lauxlib.luaL_where(L, 1);
    lua.lua_pushstring(L, this.ls(msg));
    lua.lua_concat(L, 2);
    return lua.lua_error(L);
  }

  // ---------------------------------------------------------------- globals & tables
  setGlobal(name, value) {
    this.push(value);
    this.lua.lua_setglobal(this.L, this.ls(name));
  }

  getGlobal(name) {
    this.lua.lua_getglobal(this.L, this.ls(name));
    const v = this.toJS(-1);
    this.lua.lua_pop(this.L, 1);
    return v;
  }

  /** Read a global without creating function refs or deep-copying (for type checks). */
  globalType(name) {
    this.lua.lua_getglobal(this.L, this.ls(name));
    const t = this.lua.lua_type(this.L, -1);
    this.lua.lua_pop(this.L, 1);
    return t;
  }

  /** Creates a Lua table of C functions from { name: fn }; returns a registry ref. */
  makeFunctionTable(fns) {
    const { lua, lauxlib } = this; const L = this.L;
    lua.lua_createtable(L, 0, Object.keys(fns).length);
    for (const [k, fn] of Object.entries(fns)) {
      lua.lua_pushcfunction(L, this.wrap(fn, k, 1));
      lua.lua_setfield(L, -2, this.ls(k));
    }
    return lauxlib.luaL_ref(L, this.REG);
  }

  /** Method table: functions receive (self, ...args) where self is resolved from the Lua table at arg 1. */
  makeMethodTable(className, methodNames, resolveSelf) {
    const { lua, lauxlib } = this; const L = this.L;
    lua.lua_createtable(L, 0, methodNames.length);
    for (const name of methodNames) {
      const fn = (L2) => {
        let result; let err;
        try {
          const self = this.toJS(1);
          const obj = resolveSelf(self);
          if (!obj) throw new ApiError(`Usage: ${className}:${name}(...) called on a non-${className} object (did you use '.' instead of ':'?)`);
          const n = lua.lua_gettop(L2);
          const args = new Array(Math.max(0, n - 1));
          for (let i = 2; i <= n; i++) args[i - 2] = this.toJS(i);
          result = obj[name](...args);
        } catch (e) {
          if (isLuaThrow(e)) throw e;
          err = e;
        }
        if (err) return this.raise(err);
        return this.pushResults(result);
      };
      lua.lua_pushcfunction(L, fn);
      lua.lua_setfield(L, -2, this.ls(name));
    }
    return lauxlib.luaL_ref(L, this.REG);
  }

  /** Creates the Lua table for a JS object: { [0] = lightuserdata } with metatable { __index = methods }. */
  bindObject(obj, metaRef) {
    const { lua, lauxlib } = this; const L = this.L;
    lua.lua_createtable(L, 0, 2);
    lua.lua_pushlightuserdata(L, obj);
    lua.lua_rawseti(L, -2, 0);
    lua.lua_rawgeti(L, this.REG, metaRef);
    lua.lua_setmetatable(L, -2);
    obj._luaRef = lauxlib.luaL_ref(L, this.REG);
    return obj._luaRef;
  }

  /** Set obj.key = value on a bound object's Lua table (rawset). */
  setField(obj, key, value) {
    const { lua } = this; const L = this.L;
    lua.lua_rawgeti(L, this.REG, obj._luaRef);
    lua.lua_pushstring(L, this.ls(key));
    this.push(value);
    lua.lua_rawset(L, -3);
    lua.lua_pop(L, 1);
  }

  getField(obj, key) {
    const { lua } = this; const L = this.L;
    lua.lua_rawgeti(L, this.REG, obj._luaRef);
    lua.lua_pushstring(L, this.ls(key));
    lua.lua_rawget(L, -2);
    const v = this.toJS(-1);
    lua.lua_pop(L, 2);
    return v;
  }

  release(fn) {
    if (fn instanceof LuaFunction && fn.ref !== undefined) {
      this.lauxlib.luaL_unref(this.L, this.REG, fn.ref);
      fn.ref = undefined;
    }
  }

  // ---------------------------------------------------------------- running code
  /** Compile Lua source (after 5.1 rewriting). Returns { fn } or { error }. */
  load(source, chunkname, { rewrite = true } = {}) {
    const { lua, lauxlib } = this; const L = this.L;
    let code = source;
    let lint = [];
    if (rewrite) {
      const r = rewriteLuaSource(source);
      code = r.code; lint = r.problems;
    }
    if (lint.length) {
      return { error: lint.map((p) => `${chunkname.replace(/^@/, '')}:${p.line}: ${p.message}`).join('\n') };
    }
    const status = lauxlib.luaL_loadbuffer(L, this.fengari.to_luastring(code), null, this.fengari.to_luastring(chunkname));
    if (status !== lua.LUA_OK) {
      const msg = lua.lua_tojsstring(L, -1);
      lua.lua_pop(L, 1);
      return { error: msg };
    }
    return { fn: new LuaFunction(this, lauxlib.luaL_ref(L, this.REG)) };
  }

  /**
   * Protected call. Returns an array of results, or undefined if the call errored (error reported via onError).
   * `label` describes the context (e.g. "OnUpdate of MyFrame") for the error log.
   */
  call(fn, args, label) {
    const { lua } = this; const L = this.L;
    if (!fn || fn.ref === undefined) return undefined;
    const top = lua.lua_gettop(L);
    // Room for the handler, the function and every argument (a chat event carries 17).
    lua.lua_checkstack(L, args.length + 4);
    lua.lua_rawgeti(L, this.REG, this.tracebackRef);
    lua.lua_rawgeti(L, this.REG, fn.ref);
    for (const a of args) this.push(a);
    const status = lua.lua_pcall(L, args.length, lua.LUA_MULTRET, top + 1);
    if (status !== lua.LUA_OK) {
      const full = lua.lua_tojsstring(L, -1) || '(non-string error)';
      lua.lua_settop(L, top);
      const cut = full.indexOf('\nstack traceback:');
      this.onError({
        message: cut >= 0 ? full.slice(0, cut) : full,
        stack: cut >= 0 ? full.slice(cut + 1) : '',
        label,
      });
      return undefined;
    }
    const n = lua.lua_gettop(L) - top - 1;
    const out = new Array(n);
    for (let i = 0; i < n; i++) out[i] = this.toJS(top + 2 + i);
    lua.lua_settop(L, top);
    return out;
  }

  /** Compile + run a chunk. Returns results or undefined on error (reported). */
  run(source, chunkname, args = [], opts) {
    const r = this.load(source, chunkname, opts);
    if (r.error) {
      this.onError({ message: r.error, stack: '', label: `loading ${chunkname.replace(/^[@=]/, '')}` });
      return undefined;
    }
    const out = this.call(r.fn, args, `running ${chunkname.replace(/^[@=]/, '')}`);
    this.release(r.fn);
    return out;
  }
}

function isLuaThrow(e) {
  // Fengari throws its internal longjmp record (a plain object with a numeric status), never an Error.
  return e !== null && typeof e === 'object' && !(e instanceof Error) && typeof e.status === 'number';
}

const MISSING_RE = /attempt to (call|index) a nil value \((global|field|method) '([^']+)'\)/;
function decorateMissingApi(msg) {
  const m = MISSING_RE.exec(msg);
  if (!m) return msg;
  const [, , kind, name] = m;
  if (kind === 'global' && /^[A-Z]|^C_/.test(name)) {
    return `${msg} [emulator: global '${name}' is not defined here. If it is a WoW API, the emulator does not implement it yet]`;
  }
  if (kind === 'method') {
    return `${msg} [emulator: method '${name}' is missing on this object. If it is a WoW widget method, the emulator does not implement it yet]`;
  }
  return msg;
}
