# Copied from BiSpector tools/extract/casc.py (read-only CASC tooling by the same author).
"""Read-only local CASC reader for a modern WoW install.

Chain: .build.info -> build config -> encoding (CKey -> EKey) -> local .idx
(EKey -> data.### offset) -> BLTE decode.  Root (MFST) maps FileDataID -> CKey.

Everything under the game folder is opened read-only and closed right away.
"""
from __future__ import annotations

import bisect
import hashlib
import os
import struct
import zlib
from array import array
from dataclasses import dataclass, field
from itertools import accumulate

from salsa20 import salsa20_xor, arc4_xor

# Root locale flags.
LOCALE_ENUS = 0x2
# Root content flags.
CF_NO_NAME_HASH = 0x10000000
CF_LOW_VIOLENCE = 0x80
CF_ENCRYPTED = 0x8000000


class MissingKeyError(Exception):
    """A BLTE chunk is encrypted with a TACT key we do not have."""


@dataclass
class BlteResult:
    data: bytes
    # (chunk_index, decoded_offset, decoded_size, key_name_hex) for chunks we
    # could not decrypt.  Their bytes are zero-filled in ``data``.
    missing_key_chunks: list = field(default_factory=list)
    # (chunk_index, key_name_hex) for chunks decrypted with a known key.
    decrypted_chunks: list = field(default_factory=list)


def load_tact_keys(path: str | None) -> dict[int, bytes]:
    """Parse wowdev/TACTKeys WoW.txt lines: ``KEYNAME KEY [...]``."""
    keys: dict[int, bytes] = {}
    if not path or not os.path.exists(path):
        return keys
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            parts = line.split()
            if len(parts) < 2 or len(parts[0]) != 16 or len(parts[1]) != 32:
                continue
            try:
                keys[int(parts[0], 16)] = bytes.fromhex(parts[1])
            except ValueError:
                continue
    return keys


def blte_decode(buf: bytes, tact_keys: dict[int, bytes] | None = None,
                ekey: bytes | None = None) -> BlteResult:
    """Decode a BLTE stream.  Supports N, Z, E (Salsa20/ARC4) and F modes.

    Chunks encrypted with unknown keys are zero-filled with the expected
    decoded size and reported in ``missing_key_chunks``.
    """
    tact_keys = tact_keys or {}
    if buf[:4] != b"BLTE":
        raise ValueError("not a BLTE stream")
    header_size = struct.unpack_from(">I", buf, 4)[0]
    chunks = []  # (comp_size, decomp_size or None)
    if header_size == 0:
        chunks.append((len(buf) - 8, None))
        pos = 8
    else:
        flags = buf[8]
        count = int.from_bytes(buf[9:12], "big")
        if flags not in (0x0F, 0x10):
            raise ValueError(f"unknown BLTE table flags {flags:#x}")
        entry = 24 if flags == 0x0F else 40
        p = 12
        for _ in range(count):
            comp, decomp = struct.unpack_from(">II", buf, p)
            chunks.append((comp, decomp))
            p += entry
        pos = header_size
    out = []
    res = BlteResult(b"")
    out_len = 0
    for idx, (comp, decomp) in enumerate(chunks):
        chunk = buf[pos:pos + comp]
        pos += comp
        try:
            data = _decode_chunk(chunk, idx, tact_keys, res)
        except MissingKeyError as exc:
            size = decomp if decomp is not None else 0
            res.missing_key_chunks.append((idx, out_len, size, str(exc)))
            data = b"\0" * size
        out.append(data)
        out_len += len(data)
    res.data = b"".join(out)
    return res


def _decode_chunk(chunk: bytes, idx: int, keys: dict[int, bytes], res: BlteResult) -> bytes:
    mode = chunk[:1]
    if mode == b"N":
        return chunk[1:]
    if mode == b"Z":
        return zlib.decompress(chunk[1:])
    if mode == b"F":
        return blte_decode(chunk[1:], keys).data
    if mode == b"E":
        p = 1
        key_len = chunk[p]; p += 1
        key_name = int.from_bytes(chunk[p:p + key_len], "little"); p += key_len
        iv_len = chunk[p]; p += 1
        iv = bytearray(chunk[p:p + iv_len]); p += iv_len
        etype = chunk[p:p + 1]; p += 1
        key = keys.get(key_name)
        name_hex = f"{key_name:016X}"
        if key is None:
            raise MissingKeyError(name_hex)
        for i in range(4):
            iv[i] ^= (idx >> (i * 8)) & 0xFF
        if etype == b"S":
            plain = salsa20_xor(chunk[p:], key, bytes(iv).ljust(8, b"\0"))
        elif etype == b"A":
            plain = arc4_xor(chunk[p:], key + bytes(iv))
        else:
            raise ValueError(f"unknown encryption type {etype!r}")
        res.decrypted_chunks.append((idx, name_hex))
        return _decode_chunk(plain, idx, keys, res)
    raise ValueError(f"unknown BLTE chunk mode {mode!r}")


def parse_kv_config(text: str) -> dict[str, list[str]]:
    out = {}
    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        k, v = line.split("=", 1)
        out[k.strip()] = v.split()
    return out


def parse_build_info(path: str) -> list[dict[str, str]]:
    with open(path, encoding="utf-8") as fh:
        lines = [ln.rstrip("\r\n") for ln in fh if ln.strip()]
    cols = [c.split("!")[0] for c in lines[0].split("|")]
    return [dict(zip(cols, ln.split("|"))) for ln in lines[1:]]


class LocalIndex:
    """EKey -> (archive, offset, size) via Data/data/*.idx (version 7)."""

    ENTRY = 18

    def __init__(self, data_dir: str):
        self.data_dir = data_dir
        best: dict[int, tuple[int, str]] = {}
        for name in os.listdir(data_dir):
            if name.endswith(".idx") and len(name) == 14:
                bucket = int(name[:2], 16)
                ver = int(name[2:10], 16)
                if bucket not in best or ver > best[bucket][0]:
                    best[bucket] = (ver, name)
        self.files = {b: os.path.join(data_dir, n) for b, (_, n) in best.items()}
        self._cache: dict[int, tuple[list, bytes]] = {}

    @staticmethod
    def bucket_of(ekey: bytes) -> int:
        x = 0
        for b in ekey[:9]:
            x ^= b
        return (x & 0xF) ^ (x >> 4)

    def _load(self, bucket: int):
        if bucket in self._cache:
            return self._cache[bucket]
        with open(self.files[bucket], "rb") as fh:
            raw = fh.read()
        (hdr_size,) = struct.unpack_from("<I", raw, 0)
        version, _bucket, _extra, size_len, off_len, key_len, off_bits = struct.unpack_from(
            "<HBBBBBB", raw, 8)
        if version != 7 or (size_len, off_len, key_len) != (4, 5, 9):
            raise ValueError(f"unexpected idx header in {self.files[bucket]}")
        pos = (8 + hdr_size + 0x0F) & ~0x0F
        block_size = struct.unpack_from("<I", raw, pos)[0]
        start = pos + 8
        entries = raw[start:start + block_size]
        n = len(entries) // self.ENTRY
        keys = [entries[i * 18:i * 18 + 9] for i in range(n)]
        # Files are sorted by key in practice; sort defensively and keep order map.
        order = sorted(range(n), key=keys.__getitem__)
        skeys = [keys[i] for i in order]
        self._cache[bucket] = (skeys, entries, order, off_bits)
        return self._cache[bucket]

    def lookup(self, ekey: bytes):
        skeys, entries, order, off_bits = self._load(self.bucket_of(ekey))
        k = ekey[:9]
        i = bisect.bisect_left(skeys, k)
        if i == len(skeys) or skeys[i] != k:
            return None
        e = order[i] * 18
        loc = int.from_bytes(entries[e + 9:e + 14], "big")
        size = struct.unpack_from("<I", entries, e + 14)[0]
        archive = loc >> off_bits
        offset = loc & ((1 << off_bits) - 1)
        return archive, offset, size


class Encoding:
    """CKey -> EKey lookups over the encoding file's CE pages (lazy per page)."""

    def __init__(self, raw: bytes):
        if raw[:2] != b"EN":
            raise ValueError("bad encoding magic")
        (self.version, self.ckey_size, self.ekey_size, ce_page_kb, _es_page_kb,
         ce_count, _es_count, _unk, espec_size) = struct.unpack_from(">BBBHHIIBI", raw, 2)
        pos = 22 + espec_size
        self.page_first = []
        for i in range(ce_count):
            self.page_first.append(raw[pos:pos + 16])
            pos += 32
        self.page_size = ce_page_kb * 1024
        self.pages_start = pos
        self.raw = raw

    def ekeys(self, ckey: bytes) -> list[bytes] | None:
        i = bisect.bisect_right(self.page_first, ckey) - 1
        if i < 0:
            return None
        p = self.pages_start + i * self.page_size
        end = p + self.page_size
        raw = self.raw
        while p < end:
            kc = raw[p]
            if kc == 0:
                break
            ck = raw[p + 6:p + 22]
            if ck == ckey:
                return [raw[p + 22 + j * 16:p + 38 + j * 16] for j in range(kc)]
            p += 22 + kc * 16
        return None

    def decoded_size(self, ckey: bytes) -> int | None:
        i = bisect.bisect_right(self.page_first, ckey) - 1
        p = self.pages_start + i * self.page_size
        end = p + self.page_size
        raw = self.raw
        while p < end:
            kc = raw[p]
            if kc == 0:
                break
            if raw[p + 6:p + 22] == ckey:
                return int.from_bytes(raw[p + 1:p + 6], "big")
            p += 22 + kc * 16
        return None


@dataclass
class RootBlock:
    content_flags: int
    locale_flags: int
    fdids: array
    ckeys: bytes
    name_hashes: bytes | None


class Root:
    """Modern MFST root. Keeps compact per-block arrays."""

    def __init__(self, raw: bytes):
        self.blocks: list[RootBlock] = []
        pos = 0
        version = 0
        if raw[:4] == b"TSFM":
            hdr_or_total = struct.unpack_from("<I", raw, 4)[0]
            if hdr_or_total == 0x18:  # 10.1.7+ header with explicit size/version
                header_size, version, _total, _named = struct.unpack_from("<IIII", raw, 4)
                pos = header_size
            else:
                version = 1
                pos = 12
        else:
            raise ValueError("legacy (pre-8.2) root not supported")
        self.version = version
        n = len(raw)
        while pos < n:
            count = struct.unpack_from("<I", raw, pos)[0]
            if version >= 2:
                locale, u1, u2 = struct.unpack_from("<III", raw, pos + 4)
                u3 = raw[pos + 16]
                content = u1 | u2 | (u3 << 17)
                pos += 17
            else:
                content, locale = struct.unpack_from("<II", raw, pos + 4)
                pos += 12
            deltas = array("i")
            deltas.frombytes(raw[pos:pos + 4 * count])
            pos += 4 * count
            fd = array("I")
            if count:
                fd = array("I", accumulate(deltas, lambda a, d: a + 1 + d))
            ckeys = raw[pos:pos + 16 * count]
            pos += 16 * count
            nh = None
            if not (content & CF_NO_NAME_HASH):
                nh = raw[pos:pos + 8 * count]
                pos += 8 * count
            self.blocks.append(RootBlock(content, locale, fd, ckeys, nh))
        self._index = None

    def _build_index(self):
        # fdid -> list of (block_idx, row) for all blocks; built lazily.
        idx: dict[int, list] = {}
        for bi, b in enumerate(self.blocks):
            for row, f in enumerate(b.fdids):
                idx.setdefault(f, []).append((bi, row))
        self._index = idx

    def entries(self, fdid: int):
        if self._index is None:
            self._build_index()
        out = []
        for bi, row in self._index.get(fdid, []):
            b = self.blocks[bi]
            nh = None
            if b.name_hashes is not None:
                nh = struct.unpack_from("<Q", b.name_hashes, row * 8)[0]
            out.append((b.content_flags, b.locale_flags, b.ckeys[row * 16:row * 16 + 16], nh))
        return out

    def resolve(self, fdid: int, locale: int = LOCALE_ENUS):
        """Pick the best CKey for a FileDataID (prefer enUS, non-low-violence)."""
        cands = self.entries(fdid)
        if not cands:
            return None
        def score(e):
            cf, lf, _, _ = e
            return ((lf & locale) != 0, not (cf & CF_LOW_VIOLENCE))
        return max(cands, key=score)

    def all_fdids(self):
        if self._index is None:
            self._build_index()
        return self._index.keys()


def jenkins_name_hash(path: str) -> int:
    """Root name hash: lookup3 hashlittle2 over upper-cased, backslash path."""
    s = path.replace("/", "\\").upper().encode("ascii")
    pc, pb = hashlittle2(s, 0, 0)
    return (pc << 32) | pb


def _rot(x, k):
    return ((x << k) | (x >> (32 - k))) & 0xFFFFFFFF


def hashlittle2(data: bytes, pc: int, pb: int):
    M = 0xFFFFFFFF
    length = len(data)
    a = b = c = (0xDEADBEEF + length + pc) & M
    c = (c + pb) & M
    k = data
    i = 0
    while length > 12:
        a = (a + int.from_bytes(k[i:i + 4], "little")) & M
        b = (b + int.from_bytes(k[i + 4:i + 8], "little")) & M
        c = (c + int.from_bytes(k[i + 8:i + 12], "little")) & M
        a = (a - c) & M; a ^= _rot(c, 4); c = (c + b) & M
        b = (b - a) & M; b ^= _rot(a, 6); a = (a + c) & M
        c = (c - b) & M; c ^= _rot(b, 8); b = (b + a) & M
        a = (a - c) & M; a ^= _rot(c, 16); c = (c + b) & M
        b = (b - a) & M; b ^= _rot(a, 19); a = (a + c) & M
        c = (c - b) & M; c ^= _rot(b, 4); b = (b + a) & M
        length -= 12
        i += 12
    if length == 0:
        return c, b
    tail = k[i:i + length] + b"\0" * (12 - length)
    a = (a + int.from_bytes(tail[0:4], "little")) & M
    b = (b + int.from_bytes(tail[4:8], "little")) & M
    c = (c + int.from_bytes(tail[8:12], "little")) & M
    c ^= b; c = (c - _rot(b, 14)) & M
    a ^= c; a = (a - _rot(c, 11)) & M
    b ^= a; b = (b - _rot(a, 25)) & M
    c ^= b; c = (c - _rot(b, 16)) & M
    a ^= c; a = (a - _rot(c, 4)) & M
    b ^= a; b = (b - _rot(a, 14)) & M
    c ^= b; c = (c - _rot(b, 24)) & M
    return c, b


class CASC:
    def __init__(self, game_dir: str, product: str = "wowf", tact_keys_path: str | None = None,
                 log=print):
        self.game_dir = game_dir
        self.log = log
        rows = parse_build_info(os.path.join(game_dir, ".build.info"))
        row = next((r for r in rows if r.get("Product") == product), None)
        if row is None:
            raise ValueError(f"product {product} not in .build.info")
        self.build_info = row
        self.version = row["Version"]
        self.data_root = os.path.join(game_dir, "Data")
        bk = row["Build Key"]
        with open(os.path.join(self.data_root, "config", bk[:2], bk[2:4], bk), encoding="utf-8") as fh:
            self.build_config = parse_kv_config(fh.read())
        self.tact_keys = load_tact_keys(tact_keys_path)
        self.index = LocalIndex(os.path.join(self.data_root, "data"))
        self.encryption_events: list[dict] = []
        enc_ekey = bytes.fromhex(self.build_config["encoding"][1])
        self.log(f"[casc] {product} {self.version}: reading encoding ...")
        self.encoding = Encoding(self.read_ekey(enc_ekey).data)
        root_ckey = bytes.fromhex(self.build_config["root"][0])
        self.log("[casc] reading root ...")
        self.root = Root(self.read_ckey(root_ckey).data)
        self.log(f"[casc] root v{self.root.version}: {len(self.root.blocks)} blocks")

    def read_ekey(self, ekey: bytes) -> BlteResult:
        loc = self.index.lookup(ekey)
        if loc is None:
            raise FileNotFoundError(f"ekey {ekey.hex()} not in local indices")
        archive, offset, size = loc
        path = os.path.join(self.data_root, "data", f"data.{archive:03d}")
        with open(path, "rb") as fh:
            fh.seek(offset)
            blob = fh.read(size)
        # 0x1E-byte local header: reversed ekey(16), size(4), flags(2), checksums(8)
        stored_key = blob[:16][::-1]
        if stored_key[:9] != ekey[:9]:
            raise ValueError(f"archive header key mismatch for {ekey.hex()}")
        return blte_decode(blob[0x1E:], self.tact_keys, ekey)

    def read_ckey(self, ckey: bytes) -> BlteResult:
        eks = self.encoding.ekeys(ckey)
        if not eks:
            raise FileNotFoundError(f"ckey {ckey.hex()} not in encoding")
        last = None
        for ek in eks:
            try:
                return self.read_ekey(ek)
            except FileNotFoundError as exc:
                last = exc
        raise last

    def read_fdid(self, fdid: int, verify_md5: bool = True) -> BlteResult:
        ent = self.root.resolve(fdid)
        if ent is None:
            raise FileNotFoundError(f"FileDataID {fdid} not in root")
        content_flags, _locale, ckey, _nh = ent
        res = self.read_ckey(ckey)
        if res.missing_key_chunks or res.decrypted_chunks:
            self.encryption_events.append({
                "fdid": fdid,
                "missing": [(c[0], c[1], c[2], c[3]) for c in res.missing_key_chunks],
                "decrypted": res.decrypted_chunks,
                "root_encrypted_flag": bool(content_flags & CF_ENCRYPTED),
            })
        if verify_md5 and not res.missing_key_chunks:
            if hashlib.md5(res.data).digest() != ckey:
                raise ValueError(f"MD5 mismatch for FileDataID {fdid}")
        return res

    def name_hash_of(self, fdid: int):
        ent = self.root.resolve(fdid)
        return None if ent is None else ent[3]

