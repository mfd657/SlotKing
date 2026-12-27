"""Enchant extraction helpers for tools/update_data.py.

wowtbc.gg spec JSON already includes:
  - pageContext.enchantsData: catalog (item/formula id, effect = WoW enchant ID,
    effect text, reagents, slots)
  - bisList.<phase>.enchants: per-slot recommended {id, name}

Wowhead Forever publishes recommendations on separate
  /forever/guide/classes/<class>/<spec>/enchants-consumables-* pages.
Those tables use spell/item IDs that often differ from wowtbc.gg item IDs, so
recommendations are resolved onto the catalog by ID first, then by name.
"""

from __future__ import annotations

import hashlib
import json
import re
from typing import Any, Callable

SLOT_ORDER = [
    "HEAD", "NECK", "SHOULDER", "BACK", "CHEST", "WRIST",
    "HANDS", "WAIST", "LEGS", "FEET", "FINGER", "TRINKET",
    "MAINHAND", "OFFHAND", "RANGED",
]

WTBC_ENCHANT_SLOT = {
    "head": "HEAD",
    "neck": "NECK",
    "shoulder": "SHOULDER",
    "shoulders": "SHOULDER",
    "back": "BACK",
    "cloak": "BACK",
    "chest": "CHEST",
    "wrist": "WRIST",
    "wrists": "WRIST",
    "hands": "HANDS",
    "gloves": "HANDS",
    "waist": "WAIST",
    "legs": "LEGS",
    "feet": "FEET",
    "boots": "FEET",
    "weapon": "MAINHAND",
    "main hand": "MAINHAND",
    "mainhand": "MAINHAND",
    "off hand": "OFFHAND",
    "offhand": "OFFHAND",
    "off-hand": "OFFHAND",
    "ranged": "RANGED",
}

WH_SLOT_ALIASES = {
    "head": "HEAD",
    "helm": "HEAD",
    "neck": "NECK",
    "necklace": "NECK",
    "shoulder": "SHOULDER",
    "shoulders": "SHOULDER",
    "back": "BACK",
    "cloak": "BACK",
    "chest": "CHEST",
    "wrist": "WRIST",
    "wrists": "WRIST",
    "bracer": "WRIST",
    "bracers": "WRIST",
    "hands": "HANDS",
    "hand": "HANDS",
    "gloves": "HANDS",
    "glove": "HANDS",
    "waist": "WAIST",
    "legs": "LEGS",
    "leg": "LEGS",
    "feet": "FEET",
    "boots": "FEET",
    "boot": "FEET",
    "weapon": "MAINHAND",
    "weapons": "MAINHAND",
    "1h weapon": "MAINHAND",
    "1h weapons": "MAINHAND",
    "one-handed weapon": "MAINHAND",
    "one-handed weapons": "MAINHAND",
    "one handed weapons": "MAINHAND",
    "2h weapon": "MAINHAND",
    "2h weapons": "MAINHAND",
    "two-handed weapon": "MAINHAND",
    "two-handed weapons": "MAINHAND",
    "two handed weapons": "MAINHAND",
    "weapon (dw)": "MAINHAND",
    "weapon (2h)": "MAINHAND",
    "off-hand": "OFFHAND",
    "off hand": "OFFHAND",
    "offhand": "OFFHAND",
    "shield": "OFFHAND",
    "shields": "OFFHAND",
    "ranged": "RANGED",
    "scope": "RANGED",
}

# Spec -> Wowhead Forever enchant guide path (class/spec/page).
WH_ENCHANT_PATH: dict[tuple[str, str], str] = {
    ("WARRIOR", "Arms"): "warrior/arms/enchants-consumables-pve-dps",
    ("WARRIOR", "Fury"): "warrior/fury/enchants-consumables-pve-dps",
    ("WARRIOR", "Protection"): "warrior/protection/enchants-consumables-pve-tank",
    ("PALADIN", "Holy"): "paladin/holy/enchants-consumables-pve-healer",
    ("PALADIN", "Protection"): "paladin/protection/enchants-consumables-pve-tank",
    ("PALADIN", "Retribution"): "paladin/retribution/enchants-consumables-pve-dps",
    ("PALADIN", "Shockadin"): "paladin/retribution/enchants-consumables-pve-dps",
    ("HUNTER", "BeastMastery"): "hunter/beast-mastery/enchants-consumables-pve-dps",
    ("HUNTER", "Marksmanship"): "hunter/marksmanship/enchants-consumables-pve-dps",
    ("HUNTER", "Survival"): "hunter/survival/enchants-consumables-pve-dps",
    ("HUNTER", "SurvivalMelee"): "hunter/survival/enchants-consumables-pve-dps",
    ("ROGUE", "Assassination"): "rogue/assassination/enchants-consumables-pve-dps",
    ("ROGUE", "Combat"): "rogue/combat/enchants-consumables-pve-dps",
    ("ROGUE", "Subtlety"): "rogue/subtlety/enchants-consumables-pve-dps",
    ("PRIEST", "Discipline"): "priest/discipline/enchants-consumables-pve-healer",
    ("PRIEST", "Holy"): "priest/holy/enchants-consumables-pve-healer",
    ("PRIEST", "Shadow"): "priest/shadow/enchants-consumables-pve-dps",
    ("SHAMAN", "Elemental"): "shaman/elemental/enchants-consumables-pve-dps",
    ("SHAMAN", "Enhancement"): "shaman/enhancement/enchants-consumables-pve-dps",
    ("SHAMAN", "Restoration"): "shaman/restoration/enchants-consumables-pve-healer",
    ("MAGE", "Arcane"): "mage/arcane/enchants-consumables-pve-dps",
    ("MAGE", "Fire"): "mage/fire/enchants-consumables-pve-dps",
    ("MAGE", "Frost"): "mage/frost/enchants-consumables-pve-dps",
    ("WARLOCK", "Affliction"): "warlock/affliction/enchants-consumables-pve-dps",
    ("WARLOCK", "Demonology"): "warlock/demonology/enchants-consumables-pve-dps",
    ("WARLOCK", "Destruction"): "warlock/destruction/enchants-consumables-pve-dps",
    ("DRUID", "Balance"): "druid/balance/enchants-consumables-pve-dps",
    ("DRUID", "FeralDPS"): "druid/feral/enchants-consumables-pve-dps",
    ("DRUID", "FeralTank"): "druid/feral/enchants-consumables-pve-tank",
    ("DRUID", "Restoration"): "druid/restoration/enchants-consumables-pve-healer",
}

# Classic/Forever item-link enchant IDs for catalog gaps (spell/item id -> effect).
# wowtbc.gg's catalog is preferred; this fills Wowhead-only recommendations.
FALLBACK_ENCHANT_IDS: dict[str, int] = {
    "enchant gloves - healing power": 2617,
    "enchant weapon - lifestealing": 1898,
    "life steal": 1898,
    "lifestealing": 1898,
}

FALLBACK_ENCHANT_BY_ID: dict[int, dict[str, Any]] = {
    20004: {"name": "Enchant Weapon - Lifestealing", "enchantId": 1898},
    25079: {"name": "Enchant Gloves - Healing Power", "enchantId": 2617},
}

ENCHANT_NAME_HINTS = (
    "enchant", "arcanum", "scope", "armor kit", "mantle of the dawn",
    "shield spike", "counterweight", "weapon chain", "fiery blaze",
    "ice guard", "shadow guard", "wolfshead",
)

# Fix the accidental syntax - I'll rewrite this dict properly below if needed.

RANK_WORDS = (
    "minor", "lesser", "greater", "superior", "major", "mighty", "excellent",
)

WEAPON_BUDGET_1H = (
    "Enchant Weapon - Strength",
    "Enchant Weapon - Agility",
    "Enchant Weapon - Superior Striking",
)
WEAPON_BUDGET_2H = (
    "Enchant 2H Weapon - Strength",
    "Enchant 2H Weapon - Agility",
    "Enchant 2H Weapon - Superior Impact",
)


def _norm_name(name: str) -> str:
    s = (name or "").strip().lower()
    s = s.replace("formula:", "").strip()
    s = re.sub(r"\s+", " ", s)
    return s


def _family_key(name: str) -> str:
    s = _norm_name(name)
    s = re.sub(r"\b(" + "|".join(RANK_WORDS) + r")\b", " ", s)
    s = re.sub(r"\s+", " ", s).strip(" -")
    return s


def _looks_like_enchant(name: str) -> bool:
    low = _norm_name(name)
    return any(h in low for h in ENCHANT_NAME_HINTS)


def format_materials(reagents: Any, source: str = "") -> str:
    parts: list[str] = []
    if isinstance(reagents, list):
        for r in reagents:
            if not isinstance(r, dict):
                continue
            name = (r.get("name") or "").strip()
            if not name:
                continue
            count = r.get("count")
            if isinstance(count, int) and count > 0:
                parts.append(f"{count}x {name}")
            else:
                parts.append(name)
    if parts:
        return ", ".join(parts)
    return (source or "").strip()


def catalog_entry_from_wtbc(raw: dict[str, Any]) -> dict[str, Any] | None:
    iid = raw.get("id")
    if not isinstance(iid, int):
        return None
    effect = raw.get("effect")
    enchant_id = int(effect) if isinstance(effect, int) else None
    slots = []
    for s in raw.get("slots") or []:
        canon = WTBC_ENCHANT_SLOT.get(str(s).lower())
        if canon and canon not in slots:
            slots.append(canon)
        # weapon catalog slots
        low = str(s).lower()
        if low in ("two-hand", "one-hand", "main hand") and "MAINHAND" not in slots:
            slots.append("MAINHAND")
        if low in ("off hand", "held in off-hand") and "OFFHAND" not in slots:
            slots.append("OFFHAND")
    name = (raw.get("name") or f"Enchant {iid}").strip()
    text = (raw.get("text") or "").strip()
    source = (raw.get("source") or raw.get("source_type") or "").strip()
    return {
        "id": iid,
        "name": name,
        "enchantId": enchant_id,
        "enchantIds": [enchant_id] if enchant_id else [],
        "text": text,
        "materials": format_materials(raw.get("reagents"), source),
        "source": source,
        "slots": slots,
        "icon": raw.get("icon") or "",
    }


class EnchantCatalog:
    def __init__(self) -> None:
        self.by_id: dict[int, dict[str, Any]] = {}
        self.by_name: dict[str, dict[str, Any]] = {}

    def add(self, entry: dict[str, Any]) -> None:
        iid = entry.get("id")
        if isinstance(iid, int):
            prev = self.by_id.get(iid)
            if prev is None or (not prev.get("enchantId") and entry.get("enchantId")):
                self.by_id[iid] = entry
        name = _norm_name(entry.get("name") or "")
        if name:
            prev = self.by_name.get(name)
            if prev is None or (not prev.get("enchantId") and entry.get("enchantId")):
                self.by_name[name] = entry

    def merge_wtbc_list(self, rows: Any) -> None:
        if not isinstance(rows, list):
            return
        for raw in rows:
            if isinstance(raw, dict):
                entry = catalog_entry_from_wtbc(raw)
                if entry:
                    self.add(entry)

    def resolve(self, obj_id: int | None, name: str | None) -> dict[str, Any] | None:
        if isinstance(obj_id, int) and obj_id in self.by_id:
            return self.by_id[obj_id]
        key = _norm_name(name or "")
        if key and key in self.by_name:
            return self.by_name[key]
        if key:
            # Wowhead sometimes prefixes Formula:
            if key.startswith("formula "):
                key2 = key[len("formula "):].strip(" :-")
                if key2 in self.by_name:
                    return self.by_name[key2]
        return None

    def ensure_fallback(self, obj_id: int | None, name: str, text: str = "", materials: str = "") -> dict[str, Any] | None:
        found = self.resolve(obj_id, name)
        if found:
            return found
        by_id = FALLBACK_ENCHANT_BY_ID.get(obj_id) if isinstance(obj_id, int) else None
        if by_id:
            name = by_id.get("name") or name
        if not _looks_like_enchant(name or ""):
            return None
        key = _norm_name(name)
        enchant_id = (by_id or {}).get("enchantId") or FALLBACK_ENCHANT_IDS.get(key)
        if isinstance(obj_id, int):
            iid = obj_id
        else:
            digest = hashlib.md5(key.encode("utf-8")).hexdigest()
            iid = 900000000 + (int(digest[:8], 16) % 100000000)
        entry = {
            "id": iid,
            "name": name or f"Enchant {iid}",
            "enchantId": enchant_id,
            "enchantIds": [enchant_id] if enchant_id else [],
            "text": text,
            "materials": materials,
            "source": "",
            "slots": [],
            "icon": "",
        }
        self.add(entry)
        return entry

    def budget_alts(self, bis: dict[str, Any], slot: str, limit: int = 3) -> list[int]:
        bis_id = bis.get("id")
        family = _family_key(bis.get("name") or "")
        same_family: list[dict[str, Any]] = []
        weapon_budget: list[dict[str, Any]] = []
        bis_name = bis.get("name") or ""
        bis_slots = bis.get("slots") or []
        two_hand = "2H" in bis_name or "Two-Hand" in bis_name or (
            "MAINHAND" in bis_slots and "OFFHAND" not in bis_slots and "Weapon" in bis_name
        )
        budget_names = WEAPON_BUDGET_2H if two_hand else WEAPON_BUDGET_1H
        for entry in self.by_id.values():
            if entry.get("id") == bis_id:
                continue
            slots = entry.get("slots") or []
            if slot not in slots and not (
                slot in ("MAINHAND", "OFFHAND") and ("MAINHAND" in slots or "OFFHAND" in slots)
            ):
                continue
            if family and _family_key(entry.get("name") or "") == family:
                same_family.append(entry)
            if slot in ("MAINHAND", "OFFHAND") and entry.get("name") in budget_names:
                weapon_budget.append(entry)
        picked: list[int] = []
        for group in (same_family, weapon_budget):
            for entry in sorted(group, key=lambda e: (e.get("name") or "", e.get("id") or 0)):
                iid = entry.get("id")
                if isinstance(iid, int) and iid not in picked and iid != bis_id:
                    picked.append(iid)
                if len(picked) >= limit:
                    return picked
        return picked


def parse_wtbc_enchants(raw_json: str, catalog: EnchantCatalog) -> dict[str, dict[str, dict[str, Any]]]:
    """Return {phase_id: {slot: {id, alts}}} for one wowtbc spec JSON."""
    data = json.loads(raw_json)
    ctx = data["result"]["pageContext"]
    catalog.merge_wtbc_list(ctx.get("enchantsData"))
    bis_list = ctx.get("bisList") or {}
    phase_keys = [
        ("pre-raid", "pre_raid"),
        ("pre-raid-realistic", "pre_raid_realistic"),
        ("t1", "phase1"),
    ]
    out: dict[str, dict[str, dict[str, Any]]] = {}
    for raw_key, phase_id in phase_keys:
        p_obj = bis_list.get(raw_key)
        if not isinstance(p_obj, dict):
            continue
        ench = p_obj.get("enchants")
        if not isinstance(ench, dict):
            continue
        slot_map: dict[str, dict[str, Any]] = {}
        for raw_slot, rec in ench.items():
            canon = WTBC_ENCHANT_SLOT.get(str(raw_slot).lower())
            if not canon or not isinstance(rec, dict):
                continue
            rid = rec.get("id")
            name = rec.get("name") or ""
            entry = catalog.resolve(rid if isinstance(rid, int) else None, name)
            if not entry:
                entry = catalog.ensure_fallback(rid if isinstance(rid, int) else None, name or f"Enchant {rid}")
            alts = catalog.budget_alts(entry, canon)[:3]
            slot_map[canon] = {"id": entry["id"], "alts": alts}
        if slot_map:
            out[phase_id] = slot_map
    return out


def _strip_markup_text(cell: str) -> str:
    s = re.sub(r"\[/?[^\]]+\]", " ", cell or "")
    s = s.replace("—", "-").replace("–", "-")
    return re.sub(r"\s+", " ", s).strip()


def _ids_in_cell(cell: str) -> list[tuple[str, int]]:
    found: list[tuple[str, int]] = []
    for m in re.finditer(r"\[(spell|item)=(\d+)[^\]]*\]", cell or "", re.I):
        found.append((m.group(1).lower(), int(m.group(2))))
    return found


def _gatherer_name(gatherer: dict, kind: str, obj_id: int) -> str:
    gtype = 6 if kind == "spell" else 3
    info = gatherer.get(gtype, {}).get(str(obj_id), {})
    return (info.get("name_enus") or info.get("name") or "").strip()


def _canon_wh_slot(label: str) -> str | None:
    slots = _slots_from_label(label)
    return slots[0] if slots else None


def _slots_from_label(label: str) -> list[str]:
    text = _strip_markup_text(label).lower()
    text = text.replace(":", " ").strip()
    if not text:
        return []
    if text in WH_SLOT_ALIASES:
        return [WH_SLOT_ALIASES[text]]
    # Combined labels: "Head and Legs", "Chest and Feet", "Chest, Legs, Hands or Feet"
    parts = re.split(r"\s*(?:,|/| and | or )\s*", text)
    out: list[str] = []
    for part in parts:
        part = part.strip()
        if not part:
            continue
        canon = WH_SLOT_ALIASES.get(part)
        if not canon:
            for alias, mapped in WH_SLOT_ALIASES.items():
                if part.startswith(alias):
                    canon = mapped
                    break
        if canon and canon not in out:
            out.append(canon)
    if out:
        return out
    for alias, canon in WH_SLOT_ALIASES.items():
        if text.startswith(alias):
            return [canon]
    return []


def _is_blank_enchant_cell(cell: str) -> bool:
    text = _strip_markup_text(cell)
    return text in ("", "-", "--", "n/a", "none")


def _prefer_ids_for_spec(
    cell: str,
    ids: list[tuple[str, int]],
    spec_key: str,
) -> list[tuple[str, int]]:
    """Retribution tables mix Shockadin lines; pick the matching build."""
    if spec_key not in ("Shockadin", "Retribution") or not ids:
        return ids
    # Split cell on <br>-like markup leftovers by walking original tags.
    chunks = re.split(r"\[br\]|\n", cell or "", flags=re.I)
    if len(chunks) <= 1:
        # Fall back to whole-cell Shockadin markers near each id.
        preferred: list[tuple[str, int]] = []
        other: list[tuple[str, int]] = []
        for kind, oid in ids:
            # Find a window around the id
            m = re.search(rf"\[(?:spell|item)={oid}[^\]]*\](.{{0,80}})", cell or "", re.I | re.S)
            window = (m.group(0) if m else "") + (m.group(1) if m else "")
            is_shock = "shockadin" in window.lower()
            if spec_key == "Shockadin":
                (preferred if is_shock else other).append((kind, oid))
            else:
                (other if is_shock else preferred).append((kind, oid))
        return preferred or other or ids

    preferred = []
    other = []
    for chunk in chunks:
        chunk_ids = _ids_in_cell(chunk)
        if not chunk_ids:
            continue
        is_shock = "shockadin" in chunk.lower()
        if spec_key == "Shockadin":
            (preferred if is_shock else other).extend(chunk_ids)
        else:
            (other if is_shock else preferred).extend(chunk_ids)
    return preferred or other or ids


def parse_wowhead_enchant_guide(
    html: str,
    gatherer: dict,
    markup: str,
    catalog: EnchantCatalog,
    spec_key: str,
    warn: Callable[[str], None],
    guide_url: str,
) -> dict[str, dict[str, Any]]:
    # Isolate the first Enchants heading block.
    block = markup
    hm = re.search(
        r"\[h2[^\]]*\][^\[]*Enchant[^\[]*\[/h2\](.*?)(?:\[h2|\Z)",
        markup,
        re.S | re.I,
    )
    if hm:
        block = hm.group(1)
    # Prefer a Level 60 / raiding tab when the guide splits Leveling vs max level.
    tab_blocks = []
    for tm in re.finditer(r'\[tab(?:\s+name=("[^"]*"|[^\s\]]+))?(?:\s[^\]]*)?\](.*?)(?=\[tab(?:\s|\])|\[/tabs\]|\Z)', block, re.S | re.I):
        tname = (tm.group(1) or "").strip('"')
        tab_blocks.append((tname, tm.group(2)))
    search_block = block
    if tab_blocks:
        preferred = None
        for tname, content in tab_blocks:
            low = tname.lower()
            if any(k in low for k in ("level 60", "lvl 60", "raiding", "end game", "endgame", "phase 1", "bis")):
                preferred = content
                break
        if preferred is None:
            # Skip a pure leveling tab when another tab exists.
            non_level = [c for n, c in tab_blocks if "leveling" not in n.lower() and "levelling" not in n.lower()]
            preferred = non_level[0] if non_level else tab_blocks[0][1]
        search_block = preferred

    tables = []
    for m in re.finditer(r"\[table[^\]]*\]", search_block):
        rest = search_block[m.end():]
        end = re.search(r"\[/table\]|\[table|\[h[2-5]\b", rest)
        tables.append(rest[:end.start()] if end else rest)
    if not tables:
        warn(f"Wowhead enchant guide {guide_url} has no enchant table")
        return {}

    rows = re.findall(r"\[tr([^\]]*)\](.*?)\[/tr\]", tables[0], re.S)
    if len(rows) < 2:
        warn(f"Wowhead enchant guide {guide_url} enchant table has no data rows")
        return {}

    header_cells = [
        _strip_markup_text(c).lower()
        for c in re.findall(r"\[td[^\]]*\](.*?)\[/td\]", rows[0][1], re.S)
    ]
    slot_idx = 0
    best_idx = 1
    alt_idx = None
    type_idx = None
    for i, h in enumerate(header_cells):
        if h in ("slot",):
            slot_idx = i
        elif h in ("best", "enchants", "enchant"):
            best_idx = i
        elif h in ("alternatives", "alternative", "budget", "budget / alt"):
            alt_idx = i
        elif h in ("type",):
            type_idx = i
    if best_idx >= len(header_cells):
        best_idx = 1 if len(header_cells) > 1 else 0

    recs: dict[str, dict[str, Any]] = {}
    last_slot_label = ""
    for _attrs, row in rows[1:]:
        tds = re.findall(r"\[td[^\]]*\](.*?)\[/td\]", row, re.S)
        if not tds:
            continue
        # rowspan: slot cell omitted on continuation rows
        if slot_idx < len(tds) and _canon_wh_slot(tds[slot_idx]):
            last_slot_label = tds[slot_idx]
            slot_label = tds[slot_idx]
            best_cell = tds[best_idx] if best_idx < len(tds) else ""
            alt_cell = tds[alt_idx] if alt_idx is not None and alt_idx < len(tds) else ""
        elif last_slot_label:
            slot_label = last_slot_label
            # continuation rows often drop the slot cell
            if type_idx is not None and len(tds) >= 2:
                best_cell = tds[best_idx - 1] if best_idx > 0 and (best_idx - 1) < len(tds) else tds[-1]
                alt_cell = tds[alt_idx - 1] if alt_idx and (alt_idx - 1) < len(tds) else ""
            else:
                best_cell = tds[0] if not _canon_wh_slot(tds[0]) else (tds[1] if len(tds) > 1 else "")
                alt_cell = tds[2] if len(tds) > 2 else ""
        else:
            continue

        raw_label = _strip_markup_text(slot_label)
        slot_keys = _slots_from_label(slot_label)
        canon = slot_keys[0] if slot_keys else None
        if not canon:
            continue
        if _is_blank_enchant_cell(best_cell) and not _ids_in_cell(best_cell):
            continue

        best_ids = _prefer_ids_for_spec(best_cell, _ids_in_cell(best_cell), spec_key)
        alt_ids = _ids_in_cell(alt_cell)
        if not best_ids:
            continue

        # Dual-wield weapon rows: MH / OH
        label_low = raw_label.lower()
        if "weapon (dw)" in label_low or (
            canon == "MAINHAND" and re.search(r"\bMH\b", best_cell) and re.search(r"\bOH\b", best_cell)
        ):
            mh = best_ids[0]
            oh = best_ids[1] if len(best_ids) > 1 else None
            _store_wh_rec(recs, "MAINHAND", mh, best_ids[2:] + alt_ids, gatherer, catalog, spec_key)
            if oh:
                _store_wh_rec(recs, "OFFHAND", oh, alt_ids, gatherer, catalog, spec_key)
            continue

        # Prefer 1H over 2H when both rows exist: skip 2H if MAINHAND already filled,
        # but keep 2H as an alt.
        if canon == "MAINHAND" and ("2h" in label_low or "two-hand" in label_low or "two handed" in label_low):
            if "MAINHAND" in recs:
                extra = _resolve_wh_id(best_ids[0], gatherer, catalog)
                if extra and extra["id"] not in recs["MAINHAND"].setdefault("alts", []):
                    recs["MAINHAND"]["alts"].append(extra["id"])
                continue

        primary = best_ids[0]
        extras = best_ids[1:] + alt_ids
        for slot_key in slot_keys:
            _store_wh_rec(recs, slot_key, primary, extras, gatherer, catalog, spec_key)
        # Plural "Weapons" on dual-wield specs also applies to the off-hand.
        if canon == "MAINHAND" and raw_label.lower() in ("weapons", "weapon") and "OFFHAND" not in recs:
            if spec_key in ("Fury", "Assassination", "Combat", "Subtlety", "Enhancement", "SurvivalMelee"):
                _store_wh_rec(recs, "OFFHAND", primary, extras, gatherer, catalog, spec_key)

        # Survival melee: if this is the DW row we already handled; if 2H-only spec
        # Survival uses DW as primary via Weapon (DW) appearing first.

    if spec_key == "SurvivalMelee":
        # Prefer dual-wield recommendations already applied when the DW row exists.
        pass

    if not recs:
        warn(f"Wowhead enchant guide {guide_url} (spec={spec_key}) produced no slot recommendations")
    return recs


def _resolve_wh_id(pair: tuple[str, int], gatherer: dict, catalog: EnchantCatalog) -> dict[str, Any] | None:
    kind, oid = pair
    name = _gatherer_name(gatherer, kind, oid)
    # Arcanum items Use: spell=<formula id>
    entry = catalog.resolve(oid, name)
    if entry:
        return entry
    if name:
        return catalog.ensure_fallback(oid, name)
    fallback = catalog.ensure_fallback(oid, "")
    return fallback


def _store_wh_rec(
    recs: dict[str, dict[str, Any]],
    slot: str,
    primary: tuple[str, int],
    extras: list[tuple[str, int]],
    gatherer: dict,
    catalog: EnchantCatalog,
    spec_key: str,
) -> None:
    entry = _resolve_wh_id(primary, gatherer, catalog)
    if not entry:
        return
    alts: list[int] = []
    for pair in extras:
        alt = _resolve_wh_id(pair, gatherer, catalog)
        if alt and alt["id"] != entry["id"] and alt["id"] not in alts:
            alts.append(alt["id"])
    if not alts:
        alts = catalog.budget_alts(entry, slot)
    alts = alts[:3]
    if slot not in recs:
        recs[slot] = {"id": entry["id"], "alts": alts}
    else:
        # Keep first recommendation; fold later ones into alts.
        if entry["id"] != recs[slot]["id"] and entry["id"] not in recs[slot]["alts"]:
            recs[slot]["alts"].append(entry["id"])
        for a in alts:
            if a != recs[slot]["id"] and a not in recs[slot]["alts"]:
                recs[slot]["alts"].append(a)
        recs[slot]["alts"] = recs[slot]["alts"][:3]


def lua_str(s: str) -> str:
    s = (s or "").replace("\\", "\\\\").replace('"', '\\"').replace("\r", " ").replace("\n", " ")
    s = re.sub(r"\s+", " ", s).strip()
    return f'"{s}"'


def write_enchants_lua(path, catalog: EnchantCatalog) -> None:
    lines = [
        "-- Auto-generated by tools/update_data.py — enchant catalog (do not edit by hand).",
        "-- id is the formula/item/spell id from the source guides; enchantId is the",
        "-- permanent enchant ID stored on item links (item:itemId:enchantId:...).",
        "local _, ns = ...",
        "ns.Data = ns.Data or {}",
        "",
        "ns.Data.Enchants = {",
    ]
    for iid in sorted(catalog.by_id):
        e = catalog.by_id[iid]
        ids = [int(x) for x in (e.get("enchantIds") or []) if isinstance(x, int)]
        if e.get("enchantId") and e["enchantId"] not in ids:
            ids.insert(0, int(e["enchantId"]))
        id_list = "{ " + ", ".join(str(x) for x in ids) + " }" if ids else "{}"
        slots = e.get("slots") or []
        slot_list = "{ " + ", ".join(lua_str(s) for s in slots) + " }" if slots else "{}"
        lines.append(
            "    [{iid}] = {{ name = {name}, enchantId = {eid}, enchantIds = {ids}, "
            "text = {text}, materials = {mats}, source = {src}, slots = {slots} }},".format(
                iid=iid,
                name=lua_str(e.get("name") or f"Enchant {iid}"),
                eid=int(e["enchantId"]) if e.get("enchantId") else "nil",
                ids=id_list,
                text=lua_str(e.get("text") or ""),
                mats=lua_str(e.get("materials") or ""),
                src=lua_str(e.get("source") or ""),
                slots=slot_list,
            )
        )
    lines.append("}")
    lines.append("")
    path.write_text("\n".join(lines), encoding="utf-8")


def write_enchant_recs_lua(path, recs: dict[str, dict[str, dict[str, dict[str, dict[str, Any]]]]], class_order: list[str]) -> None:
    lines = [
        "-- Auto-generated by tools/update_data.py — BiS enchant recommendations.",
        "-- recs[CLASS][spec][source][phase][slot] = { id = <catalog id>, alts = { ... } }",
        "local _, ns = ...",
        "ns.Data = ns.Data or {}",
        "",
        "ns.Data.EnchantRecs = {",
    ]
    for cls in class_order:
        specs = recs.get(cls) or {}
        if not specs:
            continue
        lines.append(f"    [{lua_str(cls)}] = {{")
        for spec_key in specs:
            by_source = specs[spec_key]
            lines.append(f"        [{lua_str(spec_key)}] = {{")
            for src_id in ("wowtbc", "wowhead"):
                phases = by_source.get(src_id)
                if not phases:
                    continue
                lines.append(f"            [{lua_str(src_id)}] = {{")
                for phase_id, slots in phases.items():
                    lines.append(f"                [{lua_str(phase_id)}] = {{")
                    for slot in SLOT_ORDER:
                        rec = slots.get(slot)
                        if not rec:
                            continue
                        alts = rec.get("alts") or []
                        alt_txt = "{ " + ", ".join(str(int(a)) for a in alts) + " }" if alts else "{}"
                        lines.append(
                            f"                    [{lua_str(slot)}] = {{ id = {int(rec['id'])}, alts = {alt_txt} }},"
                        )
                    lines.append("                },")
                lines.append("            },")
            lines.append("        },")
        lines.append("    },")
    lines.append("}")
    lines.append("")
    path.write_text("\n".join(lines), encoding="utf-8")
