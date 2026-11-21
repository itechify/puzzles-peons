// Texture path resolution.
//
// Client art:  "Interface\\Icons\\INV_Misc_Head_Murloc_01.blp" -> key "interface/icons/inv_misc_head_murloc_01"
//              -> client-art/<key>.png (exported from the client by tools/extract).
// File IDs:    123456 -> client-art/fileid/123456.png, or client-art/fileids.json { "123456": "<key>" }.
// Atlases:     SetAtlas("name") -> client-art/atlas/<name lowercased>.png if exported, else a labelled box.
// Addon media: "Interface\\AddOns\\<Addon>\\Media\\x.tga" -> <addon dir>/Media/x.png if a PNG twin exists.
//
// The manifest maps keys to URLs. It is built by build.mjs (browser, relative URLs) or node/index.js (file paths).

export function normalizeTexturePath(path) {
  return String(path).toLowerCase().replace(/\\/g, '/').replace(/\/+/g, '/').replace(/\.(blp|tga|png|jpg|jpeg)$/, '');
}

const WHITE = new Set([
  'interface/buttons/white8x8', 'interface/chatframe/chatframebackground', 'interface/tooltips/ui-tooltip-background',
  'interface/buttons/whitedot', 'interface/addons/whiteflat',
]);

export class Media {
  /**
   * @param {object} manifest { client: {key: url}, addon: {relKey: url}, fileIds: {id: key}, atlas: {name: url} }
   * @param {string} addonName
   */
  constructor(manifest, addonName) {
    this.manifest = manifest || { client: {}, addon: {}, fileIds: {}, atlas: {} };
    this.addonPrefix = `interface/addons/${String(addonName || '').toLowerCase()}/`;
    this.missing = new Map(); // key -> count
  }

  /** Returns { key, url, solid, missing }. */
  resolve(pathOrId) {
    const m = this.manifest;
    if (typeof pathOrId === 'number') {
      const id = String(pathOrId);
      const key = (m.fileIds && m.fileIds[id]) || null;
      if (key) return this.resolve(key);
      const url = m.client[`fileid/${id}`];
      if (url) return { key: `fileid/${id}`, url };
      return this.miss(`fileid:${id}`);
    }
    const key = normalizeTexturePath(pathOrId);
    if (WHITE.has(key)) return { key, url: null, solid: true };
    if (key.startsWith(this.addonPrefix)) {
      const rel = key.slice(this.addonPrefix.length);
      const url = m.addon[rel];
      if (url) return { key, url };
      return this.miss(key);
    }
    const url = m.client[key];
    if (url) return { key, url };
    return this.miss(key);
  }

  resolveAtlas(name) {
    const key = String(name).toLowerCase();
    const url = this.manifest.atlas && this.manifest.atlas[key];
    if (url) return { key: `atlas:${key}`, url };
    this.missing.set(`atlas:${key}`, (this.missing.get(`atlas:${key}`) || 0) + 1);
    return { key: `atlas:${key}`, url: null, missing: true, atlas: name };
  }

  miss(key) {
    this.missing.set(key, (this.missing.get(key) || 0) + 1);
    return { key, url: null, missing: true };
  }
}
