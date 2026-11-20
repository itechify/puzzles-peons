# Copied from BiSpector tools/extract/tables.py (read-only CASC tooling by the same author).
"""Table registry (name -> FileDataID, verified against the wowdev community
listfile, release 202611141741) and a loader that ties CASC + DBD + WDC together."""
from __future__ import annotations

import os
import struct
import urllib.request

from dbd import select_definition
from wdc import parse_db2

TABLES = {
    "ItemSparse": 1572924,
    "Item": 841626,
    "ItemEffect": 969941,
    "ItemXItemEffect": 3177687,
    "ItemSet": 1343609,
    "ItemSetSpell": 1314689,
    "SpellName": 1990283,
    "Spell": 1140089,
    "SpellEffect": 1140088,
    "SpellMisc": 1003144,
    "SpellAuraOptions": 1139952,
    "SpellItemEnchantment": 1362771,
    "JournalInstance": 1237438,
    "JournalEncounter": 1240336,
    "JournalEncounterItem": 1344467,
    "DungeonEncounter": 1347279,
    "Map": 1349477,
    "ItemBonus": 959070,
    "ItemRandomSuffix": 1237592,
    "ItemRandomProperties": 1237441,
    "ItemLimitCategory": 1237440,
    "ItemNameDescription": 1332559,
    "RandPropPoints": 1310245,
    "ItemArmorQuality": 1283021,
    "ItemArmorShield": 1277741,
    "ItemArmorTotal": 1283022,
    "ItemDamageOneHand": 1277743,
    "ItemDamageOneHandCaster": 1277739,
    "ItemDamageTwoHand": 1277738,
    "ItemDamageTwoHandCaster": 1277742,
    "ItemDamageAmmo": 1277740,
    "ItemDamageRanged": 6156256,
    "ItemDamageThrown": 6156257,
    "ItemDamageWand": 6156258,
    "ArmorLocation": 1284818,
    "SpellDuration": 1137828,
    "SpellProcsPerMinute": 1133526,
    "ChrClasses": 1361031,
    "ChrRaces": 1305311,
    "Faction": 1361972,
    "SkillLine": 1240935,
    "SkillLineAbility": 1266278,
    "SpellReagents": 841946,
    "SpellLearnSpell": 1001907,
    "ManifestInterfaceData": 1375801,
    "GlobalStrings": 1394440,
    # talent_hit.py: Forever's trait-tree talents and their per-rank curves
    "SpellClassOptions": 979663,
    "Talent": 1369062,
    "TraitTree": 4420305,
    "TraitNode": 4420297,
    "TraitNodeEntry": 4420298,
    "TraitNodeXTraitNodeEntry": 4420304,
    "TraitDefinition": 4420327,
    "TraitDefinitionEffectPoints": 4536895,
    "Curve": 892585,
    "CurvePoint": 892586,
}

DBD_URL = "https://raw.githubusercontent.com/wowdev/WoWDBDefs/master/definitions/{}.dbd"


def layout_hash_of(raw: bytes) -> int:
    off = 4 + (4 + 128 if raw[:4] == b"WDC5" else 0) + 20
    return struct.unpack_from("<I", raw, off)[0]


def dbd_text(name: str, dbd_dir: str, fetch: bool = True) -> str:
    path = os.path.join(dbd_dir, f"{name}.dbd")
    if not os.path.exists(path):
        if not fetch:
            raise FileNotFoundError(path)
        os.makedirs(dbd_dir, exist_ok=True)
        with urllib.request.urlopen(DBD_URL.format(name), timeout=60) as r:
            data = r.read()
        with open(path, "wb") as fh:
            fh.write(data)
    with open(path, encoding="utf-8") as fh:
        return fh.read()


class TableLoader:
    def __init__(self, casc, dbd_dir: str, log=print):
        self.casc = casc
        self.dbd_dir = dbd_dir
        self.log = log
        self.cache = {}
        self.status = {}  # name -> dict(info)

    def load(self, name: str):
        if name in self.cache:
            return self.cache[name]
        fdid = TABLES[name]
        info = {"fdid": fdid}
        self.status[name] = info
        try:
            res = self.casc.read_fdid(fdid)
        except Exception as exc:  # noqa: BLE001
            info["error"] = f"casc: {exc}"
            self.log(f"[table] {name}: {info['error']}")
            self.cache[name] = None
            return None
        raw = res.data
        info["bytes"] = len(raw)
        info["missing_key_chunks"] = [c[3] for c in res.missing_key_chunks]
        lh = layout_hash_of(raw)
        info["layout_hash"] = f"{lh:08X}"
        info["magic"] = raw[:4].decode("ascii", "replace")
        try:
            definition, how = select_definition(dbd_text(name, self.dbd_dir), lh, self.casc.version)
        except Exception as exc:  # noqa: BLE001
            definition, how = None, f"dbd error: {exc}"
        info["definition"] = how
        if definition is None:
            info["error"] = how
            self.log(f"[table] {name}: {how}")
            self.cache[name] = None
            return None
        try:
            db = parse_db2(raw, definition, name, known_keys=set(self.casc.tact_keys))
        except Exception as exc:  # noqa: BLE001
            info["error"] = f"parse: {exc}"
            self.log(f"[table] {name}: {info['error']}")
            self.cache[name] = None
            return None
        info["records"] = db.record_count
        info["rows"] = len(db.rows)
        info["table_hash"] = db.table_hash
        info["encrypted_sections"] = db.encrypted_sections
        info["warnings"] = db.warnings[:20]
        info["warning_count"] = len(db.warnings)
        self.log(f"[table] {name}: {len(db.rows)} rows ({how})")
        self.cache[name] = db
        return db

