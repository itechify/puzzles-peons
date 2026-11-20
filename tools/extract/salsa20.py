# Copied from BiSpector tools/extract/salsa20.py (read-only CASC tooling by the same author).
"""Pure-Python Salsa20 (16- and 32-byte keys) and ARC4 stream ciphers.

Used only to decrypt BLTE 'E' chunks with publicly known TACT keys.
"""
from __future__ import annotations

import struct

_M = 0xFFFFFFFF


def _rotl(v, c):
    return ((v << c) & _M) | (v >> (32 - c))


def _core(state):
    x = list(state)
    for _ in range(10):
        # column round
        x[4] ^= _rotl((x[0] + x[12]) & _M, 7); x[8] ^= _rotl((x[4] + x[0]) & _M, 9)
        x[12] ^= _rotl((x[8] + x[4]) & _M, 13); x[0] ^= _rotl((x[12] + x[8]) & _M, 18)
        x[9] ^= _rotl((x[5] + x[1]) & _M, 7); x[13] ^= _rotl((x[9] + x[5]) & _M, 9)
        x[1] ^= _rotl((x[13] + x[9]) & _M, 13); x[5] ^= _rotl((x[1] + x[13]) & _M, 18)
        x[14] ^= _rotl((x[10] + x[6]) & _M, 7); x[2] ^= _rotl((x[14] + x[10]) & _M, 9)
        x[6] ^= _rotl((x[2] + x[14]) & _M, 13); x[10] ^= _rotl((x[6] + x[2]) & _M, 18)
        x[3] ^= _rotl((x[15] + x[11]) & _M, 7); x[7] ^= _rotl((x[3] + x[15]) & _M, 9)
        x[11] ^= _rotl((x[7] + x[3]) & _M, 13); x[15] ^= _rotl((x[11] + x[7]) & _M, 18)
        # row round
        x[1] ^= _rotl((x[0] + x[3]) & _M, 7); x[2] ^= _rotl((x[1] + x[0]) & _M, 9)
        x[3] ^= _rotl((x[2] + x[1]) & _M, 13); x[0] ^= _rotl((x[3] + x[2]) & _M, 18)
        x[6] ^= _rotl((x[5] + x[4]) & _M, 7); x[7] ^= _rotl((x[6] + x[5]) & _M, 9)
        x[4] ^= _rotl((x[7] + x[6]) & _M, 13); x[5] ^= _rotl((x[4] + x[7]) & _M, 18)
        x[11] ^= _rotl((x[10] + x[9]) & _M, 7); x[8] ^= _rotl((x[11] + x[10]) & _M, 9)
        x[9] ^= _rotl((x[8] + x[11]) & _M, 13); x[10] ^= _rotl((x[9] + x[8]) & _M, 18)
        x[12] ^= _rotl((x[15] + x[14]) & _M, 7); x[13] ^= _rotl((x[12] + x[15]) & _M, 9)
        x[14] ^= _rotl((x[13] + x[12]) & _M, 13); x[15] ^= _rotl((x[14] + x[13]) & _M, 18)
    return struct.pack("<16I", *[(x[i] + state[i]) & _M for i in range(16)])


def salsa20_xor(data: bytes, key: bytes, nonce: bytes) -> bytes:
    if len(key) == 16:
        const = b"expand 16-byte k"
        k1, k2 = key, key
    elif len(key) == 32:
        const = b"expand 32-byte k"
        k1, k2 = key[:16], key[16:]
    else:
        raise ValueError("Salsa20 key must be 16 or 32 bytes")
    c = struct.unpack("<4I", const)
    a = struct.unpack("<4I", k1)
    b = struct.unpack("<4I", k2)
    n = struct.unpack("<2I", nonce[:8])
    out = bytearray(len(data))
    for blk in range((len(data) + 63) // 64):
        state = [c[0], a[0], a[1], a[2], a[3], c[1], n[0], n[1],
                 blk & _M, (blk >> 32) & _M, c[2], b[0], b[1], b[2], b[3], c[3]]
        ks = _core(state)
        off = blk * 64
        seg = data[off:off + 64]
        out[off:off + len(seg)] = bytes(x ^ y for x, y in zip(seg, ks))
    return bytes(out)


def arc4_xor(data: bytes, key: bytes) -> bytes:
    s = list(range(256))
    j = 0
    for i in range(256):
        j = (j + s[i] + key[i % len(key)]) & 0xFF
        s[i], s[j] = s[j], s[i]
    i = j = 0
    out = bytearray(len(data))
    for n, ch in enumerate(data):
        i = (i + 1) & 0xFF
        j = (j + s[i]) & 0xFF
        s[i], s[j] = s[j], s[i]
        out[n] = ch ^ s[(s[i] + s[j]) & 0xFF]
    return bytes(out)

