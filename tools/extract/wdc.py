# Copied from BiSpector tools/extract/wdc.py (read-only CASC tooling by the same author).
"""WDC3/WDC4/WDC5 DB2 reader driven by WoWDBDefs column definitions.

Handles: bitpacked/immediate/signed-immediate/common/pallet/pallet-array
compression, string tables (offset-relative), sparse (offset-map) tables with
inline strings, index data, copy tables, relationship (parent lookup) maps,
and encrypted sections (TactKeyLookup != 0) whose bytes are zero because the
TACT key is unknown.
"""
from __future__ import annotations

import struct
from dataclasses import dataclass, field

from dbd import DefField, Definition

FLAG_SPARSE = 0x1
FLAG_SECONDARY_KEY = 0x2
FLAG_INDEX = 0x4

CT_NONE, CT_IMMEDIATE, CT_COMMON, CT_PALLET, CT_PALLET_ARRAY, CT_SIGNED_IMMEDIATE = range(6)


@dataclass
class Section:
    tact_key: int
    file_offset: int
    num_records: int
    string_table_size: int
    offset_records_end: int
    index_data_size: int
    parent_lookup_size: int
    offset_map_count: int
    copy_table_count: int


@dataclass
class ColumnMeta:
    record_offset: int  # bits
    size: int           # bits
    additional_size: int
    ctype: int
    a: int
    b: int
    c: int


def read_bits(value: int, offset: int, width: int) -> int:
    """Extract ``width`` bits starting at bit ``offset`` (LSB-first)."""
    return (value >> offset) & ((1 << width) - 1)


def convert(raw: int, df: DefField, nbits: int | None = None) -> int | float:
    """Reinterpret raw unsigned bits as the DBD-declared type (like DBCD's Value32/64)."""
    if df.type == "float":
        return struct.unpack("<f", struct.pack("<I", raw & 0xFFFFFFFF))[0]
    size = df.size or 32
    raw &= (1 << size) - 1
    if df.signed and raw >> (size - 1):
        raw -= 1 << size
    return raw


def sign_extend(v: int, width: int) -> int:
    if width and v >> (width - 1):
        return v - (1 << width)
    return v


@dataclass
class DB2:
    name: str
    magic: str
    layout_hash: int
    table_hash: int
    flags: int
    record_count: int
    fields_count: int
    record_size: int
    id_index: int
    min_id: int
    max_id: int
    definition: Definition
    rows: dict = field(default_factory=dict)
    sections: list = field(default_factory=list)
    encrypted_sections: list = field(default_factory=list)
    warnings: list = field(default_factory=list)


def parse_db2(data: bytes, definition: Definition, name: str = "?",
              known_keys: set | None = None) -> DB2:
    """Parse a DB2.  ``known_keys``: TACT key names (ints) we could decrypt with;
    sections encrypted with any other key are treated as unreadable when their
    record bytes are all zero (the BLTE layer zero-fills them)."""
    magic = data[:4].decode("ascii", "replace")
    if magic not in ("WDC3", "WDC4", "WDC5"):
        raise ValueError(f"{name}: unsupported DB2 magic {magic}")
    pos = 4
    if magic == "WDC5":
        pos += 4 + 128  # schema version + schema string
    (rec_count, fields_count, rec_size, st_size, table_hash, layout_hash, min_id, max_id,
     _locale, flags, id_index, total_fields, _packed_off, _lookup_cols, colmeta_size,
     common_size, pallet_size, section_count) = struct.unpack_from("<4I2I3iHH7i", data, pos)
    pos += 4 * 4 + 2 * 4 + 3 * 4 + 4 + 7 * 4
    db = DB2(name, magic, layout_hash, table_hash, flags, rec_count, fields_count, rec_size,
             id_index, min_id, max_id, definition)
    sections = []
    for _ in range(section_count):
        sections.append(Section(*struct.unpack_from("<Q8i", data, pos)))
        pos += 40
    db.sections = sections
    if section_count == 0 or rec_count == 0:
        return db  # header-only (empty) table
    field_meta = [struct.unpack_from("<hh", data, pos + 4 * i) for i in range(fields_count)]
    pos += 4 * fields_count
    col_meta = []
    for i in range(fields_count):
        col_meta.append(ColumnMeta(*struct.unpack_from("<HHIIiii", data, pos)))
        pos += 24
    if section_count == 0 or rec_count == 0:
        return db

    pallet: list[list[int] | None] = [None] * fields_count
    for want in (CT_PALLET, CT_PALLET_ARRAY):
        for i, cm in enumerate(col_meta):
            if cm.ctype == want:
                n = cm.additional_size // 4
                pallet[i] = list(struct.unpack_from(f"<{n}I", data, pos))
                pos += cm.additional_size
    common: list[dict | None] = [None] * fields_count
    for i, cm in enumerate(col_meta):
        if cm.ctype == CT_COMMON:
            d = {}
            for j in range(cm.additional_size // 8):
                rid, val = struct.unpack_from("<iI", data, pos + j * 8)
                d[rid] = val
            common[i] = d
            pos += cm.additional_size
    encrypted_ids: dict[int, list[int]] = {}
    for si, s in enumerate(sections):
        if s.tact_key == 0:
            continue
        (n,) = struct.unpack_from("<i", data, pos)
        pos += 4
        encrypted_ids[si] = list(struct.unpack_from(f"<{n}i", data, pos))
        pos += 4 * n

    # Map physical fields to DBD fields.
    phys = [f for f in definition.fields if not f.noninline]
    if len(phys) != fields_count:
        raise ValueError(f"{name}: DBD has {len(phys)} inline fields, file has {fields_count}")
    rel_field = next((f for f in definition.fields if f.noninline and f.relation), None)
    id_field = next((f for f in definition.fields if f.is_id), None)
    id_name = id_field.name if id_field else "ID"

    sparse = bool(flags & FLAG_SPARSE)
    # Concatenate all section record data + string tables (virtual layout used by offsets).
    string_parts = []
    for s in sections:
        if not sparse:
            st_start = s.file_offset + s.num_records * rec_size
            string_parts.append(data[st_start:st_start + s.string_table_size])
    string_table = b"".join(string_parts)

    def get_string(off: int) -> str:
        if off < 0 or off >= len(string_table):
            return ""
        end = string_table.find(b"\0", off)
        return string_table[off:end].decode("utf-8", "replace")

    rows = db.rows
    global_index = 0
    for si, s in enumerate(sections):
        p = s.file_offset
        if not sparse:
            rec_bytes = data[p:p + s.num_records * rec_size]
            p += s.num_records * rec_size + s.string_table_size
        else:
            rec_bytes = data[p:s.offset_records_end]
            p = s.offset_records_end
        key_known = known_keys is not None and s.tact_key in known_keys
        zero_records = s.tact_key != 0 and not key_known and not any(rec_bytes)
        index_data = list(struct.unpack_from(f"<{s.index_data_size // 4}i", data, p))
        p += s.index_data_size
        copies = []
        for j in range(s.copy_table_count):
            copies.append(struct.unpack_from("<ii", data, p + 8 * j))
        p += 8 * s.copy_table_count
        sparse_entries = []
        if s.offset_map_count:
            for j in range(s.offset_map_count):
                sparse_entries.append(struct.unpack_from("<IH", data, p + 6 * j))
            p += 6 * s.offset_map_count
        if s.offset_map_count and flags & FLAG_SECONDARY_KEY:
            index_data = list(struct.unpack_from(f"<{s.offset_map_count}i", data, p))
            p += 4 * s.offset_map_count
        refs = {}
        if s.parent_lookup_size:
            n, _mn, _mx = struct.unpack_from("<3i", data, p)
            for j in range(n):
                rid, ridx = struct.unpack_from("<ii", data, p + 12 + 8 * j)
                refs[ridx] = rid
            p += 12 + 8 * n
        if s.offset_map_count and not flags & FLAG_SECONDARY_KEY:
            index_data = list(struct.unpack_from(f"<{s.offset_map_count}i", data, p))
            p += 4 * s.offset_map_count

        if s.tact_key:
            info = {
                "section": si,
                "tact_key": f"{s.tact_key:016X}",
                "num_records": s.num_records,
                "decrypted": not zero_records,
                "key_known": key_known,
                "encrypted_ids": encrypted_ids.get(si, []),
            }
            nz_ids = [x for x in index_data if x]
            info["index_ids"] = nz_ids
            db.encrypted_sections.append(info)
            if zero_records:
                global_index += s.num_records
                continue
        if index_data and all(x == 0 for x in index_data):
            index_data = list(range(min_id + global_index, min_id + global_index + s.num_records))

        if not sparse:
            _read_dense(db, rec_bytes, s, index_data, refs, col_meta, field_meta, pallet, common,
                        phys, rel_field, id_name, id_index, rec_size, rec_count, global_index,
                        get_string)
        else:
            _read_sparse(db, rec_bytes, s, index_data, refs, sparse_entries, field_meta,
                         col_meta, phys, rel_field, id_name, id_index)
        for dst, src in copies:
            if dst != src and src in rows:
                r = dict(rows[src])
                r[id_name] = dst
                rows[dst] = r
        global_index += s.num_records
    return db


def _read_dense(db, rec_bytes, s, index_data, refs, col_meta, field_meta, pallet, common, phys,
                rel_field, id_name, id_index, rec_size, total_records, global_index, get_string):
    # Precompile extractors per field.
    plans = []
    for i, df in enumerate(phys):
        cm = col_meta[i]
        bits = 32 - field_meta[i][0]
        plans.append((i, df, cm, bits))
    has_index = bool(index_data) and s.index_data_size > 0
    for r in range(s.num_records):
        off = r * rec_size
        rec = int.from_bytes(rec_bytes[off:off + rec_size] + b"\0\0\0\0\0\0\0\0", "little")
        g = global_index + r
        rid = index_data[r] if has_index else None
        if rid is None:
            i, df, cm, bits = plans[id_index]
            rid = _field_value(rec, df, cm, bits, None, pallet[i], common[i])
        row = {id_name: rid}
        for i, df, cm, bits in plans:
            if i == id_index and not has_index:
                continue
            if df.is_string:
                width = bits if bits > 0 else cm.a
                n = max(1, cm.size // 32) if df.array > 1 else 1
                vals = []
                for k in range(n):
                    bo = cm.record_offset + k * 32
                    v = sign_extend(read_bits(rec, bo, 32), 32)
                    soff = g * rec_size + (bo >> 3) + v - total_records * rec_size
                    vals.append(get_string(soff) if v else "")
                row[df.name] = vals if df.array > 1 else vals[0]
                continue
            val = _field_value(rec, df, cm, bits, rid, pallet[i], common[i], array=df.array)
            row[df.name] = val
        if rel_field is not None:
            row[rel_field.name] = refs.get(r, 0)
        db.rows[rid] = row


def _field_value(rec, df, cm, bits, rid, pal, com, array=1):
    ct = cm.ctype
    if ct == CT_NONE:
        width = bits if bits > 0 else cm.b
        if array > 1 or (cm.size and width and cm.size // width > 1):
            n = cm.size // width
            vals = [convert(read_bits(rec, cm.record_offset + k * width, width), df)
                    for k in range(n)]
            return vals
        return convert(read_bits(rec, cm.record_offset, width), df)
    if ct == CT_IMMEDIATE:
        return convert(read_bits(rec, cm.record_offset, cm.b), df)
    if ct == CT_SIGNED_IMMEDIATE:
        v = sign_extend(read_bits(rec, cm.record_offset, cm.b), cm.b)
        return convert(v & 0xFFFFFFFFFFFFFFFF, df)
    if ct == CT_COMMON:
        v = com.get(rid, cm.a & 0xFFFFFFFF) if com is not None else cm.a & 0xFFFFFFFF
        return convert(v, df)
    if ct == CT_PALLET:
        idx = read_bits(rec, cm.record_offset, cm.b)
        return convert(pal[idx], df)
    if ct == CT_PALLET_ARRAY:
        card = cm.c
        idx = read_bits(rec, cm.record_offset, cm.b)
        vals = [convert(pal[idx * card + k], df) for k in range(card)]
        return vals if card > 1 or array > 1 else vals[0]
    raise ValueError(f"unknown compression {ct}")


def _read_sparse(db, rec_bytes, s, index_data, refs, sparse_entries, field_meta, col_meta, phys,
                 rel_field, id_name, id_index):
    pos = 0
    for r in range(s.num_records):
        size = sparse_entries[r][1] if sparse_entries else None
        start = pos
        rid = index_data[r] if index_data else None
        row = {}
        p = start
        for i, df in enumerate(phys):
            if col_meta[i].ctype not in (CT_NONE,):
                raise ValueError(f"{db.name}: compressed field {df.name} in sparse table")
            n = df.array
            vals = []
            for _ in range(n):
                if df.is_string:
                    end = rec_bytes.find(b"\0", p)
                    vals.append(rec_bytes[p:end].decode("utf-8", "replace"))
                    p = end + 1
                else:
                    nbytes = (32 - field_meta[i][0]) // 8
                    raw = int.from_bytes(rec_bytes[p:p + nbytes], "little")
                    p += nbytes
                    vals.append(convert(raw, df))
            row[df.name] = vals if n > 1 else vals[0]
        if rid is None:
            rid = row[phys[id_index].name]
        row = {id_name: rid, **row}
        if rel_field is not None:
            row[rel_field.name] = refs.get(r, 0)
        if size is not None:
            if not (size - 4 < p - start <= size):  # records are padded to 4 bytes
                db.warnings.append(f"record {rid}: parsed {p - start} bytes, expected {size}")
            pos = start + size
        else:
            pos = p
        db.rows[rid] = row

