#!/usr/bin/env python3
"""
SlotKing offline data generator (all classes & specs).

Fetches every WoW: Forever BiS list from wowtbc.gg (primary) and every Wowhead
Forever BiS guide (secondary) and writes the Lua data files under
addon/SlotKing/Data/:
  - Sources.lua              (SourceOrder = { "wowtbc", "wowhead" })
  - ItemLocations.lua        (deduplicated item metadata keyed by itemID)
  - LastUpdated.lua          (per-spec "BIS List Last Updated" dates per source)
  - Rankings_<CLASS>.lua     (one file per class, all specs of that class)
  - Enchants.lua             (enchant catalog: names, effect text, materials, enchant IDs)
  - EnchantRecs.lua          (per class/spec/source/phase/slot BiS enchant recommendations)

Usage:
  python3 tools/update_data.py              # fetch (uses cache if < 12h old)
  python3 tools/update_data.py --refresh    # ignore cache, re-download everything
  python3 tools/update_data.py --offline    # only use cached pages
"""

from __future__ import annotations

import datetime
import hashlib
import json
import os
import re
import sys
import time
import urllib.request
from pathlib import Path
from typing import Any

from enchants import (
    WH_ENCHANT_PATH,
    EnchantCatalog,
    parse_wowhead_enchant_guide,
    parse_wtbc_enchants,
    write_enchant_recs_lua,
    write_enchants_lua,
)

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))
DATA_DIR = SCRIPT_DIR.parent / "addon" / "SlotKing" / "Data"
CACHE_DIR = SCRIPT_DIR.parent / "cache"
CACHE_MAX_AGE = 12 * 3600

WTBC_INDEX = "https://wowtbc.gg/warcraftforever/bis-list/"
WTBC_PAGE = "https://wowtbc.gg/warcraftforever/bis-list/{slug}/"
WTBC_JSON = "https://wowtbc.gg/page-data/warcraftforever/bis-list/{slug}/page-data.json"
WH_INDEX = "https://www.wowhead.com/forever/guides"
WH_GUIDE = "https://www.wowhead.com/forever/guide/classes/{cls}/{spec}/{page}"

UA = "Mozilla/5.0 (X11; Linux x86_64) SlotKing-Updater/1.0"

CLASS_ORDER = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"]

# Canonical spec keys (must match ns.CLASSES in Constants.lua).
# slug on wowtbc.gg  ->  (CLASS, specKey)
WTBC_SLUG_TO_SPEC = {
    "arms-warrior": ("WARRIOR", "Arms"),
    "fury-warrior": ("WARRIOR", "Fury"),
    "protection-warrior": ("WARRIOR", "Protection"),
    "holy-paladin": ("PALADIN", "Holy"),
    "protection-paladin": ("PALADIN", "Protection"),
    "retribution-paladin": ("PALADIN", "Retribution"),
    "shockadin-paladin": ("PALADIN", "Shockadin"),
    "beast-mastery-hunter": ("HUNTER", "BeastMastery"),
    "marksmanship-hunter": ("HUNTER", "Marksmanship"),
    "survival-hunter": ("HUNTER", "Survival"),
    "survival-melee-hunter": ("HUNTER", "SurvivalMelee"),
    "assassination-rogue": ("ROGUE", "Assassination"),
    "combat-rogue": ("ROGUE", "Combat"),
    "subtlety-rogue": ("ROGUE", "Subtlety"),
    "discipline-priest": ("PRIEST", "Discipline"),
    "holy-priest": ("PRIEST", "Holy"),
    "shadow-priest": ("PRIEST", "Shadow"),
    "elemental-shaman": ("SHAMAN", "Elemental"),
    "enhancement-shaman": ("SHAMAN", "Enhancement"),
    "restoration-shaman": ("SHAMAN", "Restoration"),
    "arcane-mage": ("MAGE", "Arcane"),
    "fire-mage": ("MAGE", "Fire"),
    "frost-mage": ("MAGE", "Frost"),
    "affliction-warlock": ("WARLOCK", "Affliction"),
    "demonology-warlock": ("WARLOCK", "Demonology"),
    "destruction-warlock": ("WARLOCK", "Destruction"),
    "balance-druid": ("DRUID", "Balance"),
    "feral-dps-druid": ("DRUID", "FeralDPS"),
    "feral-tank-druid": ("DRUID", "FeralTank"),
    "restoration-druid": ("DRUID", "Restoration"),
}

# Wowhead guide path "<class>/<spec>/<page>" -> list of (CLASS, specKey, tab selector)
# tab selector picks a tab inside each slot section when the guide splits builds.
WH_PATH_TO_SPEC: dict[str, list[tuple[str, str, str | None]]] = {
    "warrior/arms/bis-gear": [("WARRIOR", "Arms", None)],
    "warrior/fury/bis-gear": [("WARRIOR", "Fury", None)],
    "warrior/protection/bis-gear": [("WARRIOR", "Protection", None)],
    "paladin/holy/bis-gear": [("PALADIN", "Holy", None)],
    "paladin/protection/bis-gear": [("PALADIN", "Protection", None)],
    "paladin/retribution/bis-gear": [
        ("PALADIN", "Retribution", "Unsealed Wrath"),
        ("PALADIN", "Shockadin", "Shockadin"),
    ],
    "hunter/beast-mastery/bis-gear": [("HUNTER", "BeastMastery", None)],
    "hunter/marksmanship/bis-gear": [("HUNTER", "Marksmanship", None)],
    "hunter/survival/bis-gear": [
        # Wowhead renamed these tabs on Dec 23, 2026 ("Melee Weaving pre-BiS",
        # "Full Melee pre-BiS", "Full Melee P1 BiS"). There is no Phase 1 Melee
        # Weaving tab yet, so Survival uses the Melee Weaving pre-BiS list.
        ("HUNTER", "Survival", "Melee Weaving pre-BiS"),
        ("HUNTER", "SurvivalMelee", "Full Melee P1 BiS"),
    ],
    "rogue/assassination/bis-gear": [("ROGUE", "Assassination", None)],
    "rogue/combat/bis-gear": [("ROGUE", "Combat", None)],
    "rogue/subtlety/bis-gear": [("ROGUE", "Subtlety", None)],
    "priest/discipline/bis-gear": [("PRIEST", "Discipline", None)],
    "priest/holy/bis-gear": [("PRIEST", "Holy", None)],
    "priest/shadow/bis-gear": [("PRIEST", "Shadow", None)],
    "shaman/elemental/bis-gear": [("SHAMAN", "Elemental", None)],
    "shaman/enhancement/bis-gear": [("SHAMAN", "Enhancement", None)],
    "shaman/restoration/bis-gear": [("SHAMAN", "Restoration", None)],
    "mage/arcane/bis-gear": [("MAGE", "Arcane", None)],
    "mage/fire/bis-gear": [("MAGE", "Fire", None)],
    "mage/frost/bis-gear": [("MAGE", "Frost", None)],
    "warlock/affliction/bis-gear": [("WARLOCK", "Affliction", None)],
    "warlock/demonology/bis-gear": [("WARLOCK", "Demonology", None)],
    "warlock/destruction/bis-gear": [("WARLOCK", "Destruction", None)],
    "druid/balance/bis-gear": [("DRUID", "Balance", None)],
    "druid/feral/bis-gear-dps": [("DRUID", "FeralDPS", None)],
    "druid/feral/bis-gear-tank": [("DRUID", "FeralTank", None)],
    "druid/restoration/bis-gear": [("DRUID", "Restoration", None)],
}

SLOT_ORDER = [
    "HEAD", "NECK", "SHOULDER", "BACK", "CHEST", "WRIST",
    "HANDS", "WAIST", "LEGS", "FEET", "FINGER", "TRINKET",
    "MAINHAND", "OFFHAND", "RANGED",
]

WTBC_SLOT_TO_CANONICAL = {
    "head": "HEAD", "neck": "NECK", "shoulder": "SHOULDER", "back": "BACK",
    "chest": "CHEST", "wrist": "WRIST", "hands": "HANDS", "waist": "WAIST",
    "legs": "LEGS", "feet": "FEET",
    "finger": "FINGER", "finger 1": "FINGER", "finger 2": "FINGER",
    "trinket": "TRINKET", "trinket 1": "TRINKET", "trinket 2": "TRINKET",
    "weapon": "MAINHAND", "main hand": "MAINHAND",
    "off hand": "OFFHAND", "offhand": "OFFHAND",
    "ranged": "RANGED", "relic": "RANGED",
}

WTBC_PHASES = [
    ("pre-raid", "pre_raid", "Pre-Raid"),
    ("pre-raid-realistic", "pre_raid_realistic", "Pre-Raid (Realistic)"),
    ("t1", "phase1", "Phase 1 (T1)"),
]

RARITY_TO_QUALITY = {
    "poor": 0, "common": 1, "uncommon": 2, "rare": 3,
    "epic": 4, "legendary": 5, "artifact": 6, "heirloom": 7,
}

RANK_PRIORITY = {"BiS": 0, "Great": 1, "Good": 2, "Situational": 3, "Alt": 4, "Option": 5, "PvP": 6}

HORDE_HINTS = (
    "horde", "warsong outriders", "defilers", "frostwolf", "champion's",
    "legionnaire", "blood guard", "centurion", "warlord", "general's",
    "orgrimmar", "thunder bluff", "undercity",
)
ALLIANCE_HINTS = (
    "alliance", "silverwing sentinels", "league of arathor", "stormpike",
    "lieutenant commander", "knight-captain", "knight-lieutenant",
    "marshal", "grand marshal", "stormwind", "ironforge", "darnassus",
)

WARNINGS: list[str] = []


def warn(msg: str) -> None:
    WARNINGS.append(msg)
    print("  WARNING:", msg)


# -----------------------------------------------------------------------------
# Fetching with cache, throttling and retries
# -----------------------------------------------------------------------------

OFFLINE = False
REFRESH = False
_last_fetch = 0.0


def fetch_url(url: str, min_interval: float = 1.0) -> str:
    global _last_fetch
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    cache_file = CACHE_DIR / (hashlib.md5(url.encode()).hexdigest()[:12] + ".cache")
    if cache_file.exists() and not REFRESH:
        if OFFLINE or (time.time() - cache_file.stat().st_mtime) < CACHE_MAX_AGE:
            return cache_file.read_text(encoding="utf-8")
    if OFFLINE:
        raise RuntimeError(f"offline and no cache for {url}")

    last_err: Exception | None = None
    for attempt in range(4):
        wait = min_interval - (time.time() - _last_fetch)
        if wait > 0:
            time.sleep(wait)
        try:
            req = urllib.request.Request(url, headers={
                "User-Agent": UA,
                "Accept": "text/html,application/json,*/*;q=0.8",
            })
            with urllib.request.urlopen(req, timeout=40) as resp:
                body = resp.read().decode("utf-8", errors="replace")
            _last_fetch = time.time()
            cache_file.write_text(body, encoding="utf-8")
            return body
        except Exception as e:  # noqa: BLE001
            _last_fetch = time.time()
            last_err = e
            time.sleep(2.0 * (attempt + 1))
    if cache_file.exists():
        warn(f"fetch failed for {url} ({last_err}); using stale cache")
        return cache_file.read_text(encoding="utf-8")
    raise RuntimeError(f"failed to fetch {url}: {last_err}")


# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------

def lua_str(s: str) -> str:
    s = (s or "").replace("\\", "\\\\").replace('"', '\\"').replace("\r", " ").replace("\n", " ")
    s = re.sub(r"\s+", " ", s).strip()
    return f'"{s}"'


def detect_faction(text: str) -> str | None:
    low = (text or "").lower()
    is_h = any(h in low for h in HORDE_HINTS)
    is_a = any(a in low for a in ALLIANCE_HINTS)
    if is_h and not is_a:
        return "Horde"
    if is_a and not is_h:
        return "Alliance"
    return None


def normalize_rank(raw: str) -> str:
    r = (raw or "").strip().lower()
    if not r:
        return "Option"
    if r.startswith("near bis") or r.startswith("near-bis"):
        return "Great"
    if r.startswith("alternative bis"):
        return "Great"
    if "bis" in r and (r.startswith("bis") or r.startswith("pre")):
        return "BiS" if not r.startswith("pre") else "Great"
    if "bis" in r:
        return "BiS"
    if r.startswith("great") or r.startswith("amazing") or r.startswith("offensive great"):
        return "Great"
    if r.startswith("good"):
        return "Good"
    if r.startswith("situation") or "situational" in r:
        return "Situational"
    if r.startswith("alt"):
        return "Alt"
    if r.startswith("pvp"):
        return "PvP"
    if r.startswith("option") or r.startswith("okay") or r.startswith("bare") or r.startswith("budget"):
        return "Option"
    return "Option"


def sort_by_rank(entries: list[dict[str, Any]]) -> list[dict[str, Any]]:
    return sorted(entries, key=lambda e: RANK_PRIORITY.get(e["rank"], 5))


# -----------------------------------------------------------------------------
# Wowhead parsing
# -----------------------------------------------------------------------------

def parse_wowhead_gatherer(html: str) -> dict[int, dict[str, dict[str, Any]]]:
    gatherer: dict[int, dict[str, dict[str, Any]]] = {}
    decoder = json.JSONDecoder()
    for m in re.finditer(r"WH\.Gatherer\.addData\((\d+),\s*\d+,\s*", html):
        gtype = int(m.group(1))
        try:
            obj, _ = decoder.raw_decode(html, m.end())
        except json.JSONDecodeError:
            continue
        if isinstance(obj, dict):
            bucket = gatherer.setdefault(gtype, {})
            for k, v in obj.items():
                if isinstance(v, dict):
                    bucket[str(k)] = v
    return gatherer


def resolve_wh_markup(text: str, gatherer: dict[int, dict[str, dict[str, Any]]]) -> str:
    def lookup(gtype: int, obj_id: str, fallback_prefix: str) -> str:
        entry = gatherer.get(gtype, {}).get(str(obj_id), {})
        return entry.get("name_enus") or entry.get("name") or f"{fallback_prefix} #{obj_id}"

    s = text
    s = re.sub(r"\[money\s+currency=(\d+),(\d+)[^\]]*\]",
               lambda m: f"{m.group(2)} {lookup(17, m.group(1), 'Currency')}", s)
    s = re.sub(r"\[money=\d+\]", "gold", s)
    s = re.sub(r"\[currency=(\d+)[^\]]*\]", lambda m: lookup(17, m.group(1), "Currency"), s)
    s = re.sub(r"\[item=(\d+)[^\]]*\]", lambda m: lookup(3, m.group(1), "Item"), s)
    s = re.sub(r"\[itemset=(\d+)[^\]]*\]", "", s)
    s = re.sub(r"\[npc=(\d+)[^\]]*\]", lambda m: lookup(1, m.group(1), "NPC"), s)
    s = re.sub(r"\[object=(\d+)[^\]]*\]", lambda m: lookup(2, m.group(1), "Object"), s)
    s = re.sub(r"\[zone=(\d+)[^\]]*\]", lambda m: lookup(7, m.group(1), "Zone"), s)
    s = re.sub(r"\[quest=(\d+)[^\]]*\]", lambda m: f"Quest: {lookup(5, m.group(1), 'Quest')}", s)
    s = re.sub(r"\[spell=(\d+)[^\]]*\]", lambda m: lookup(6, m.group(1), "Crafted"), s)
    s = re.sub(r"\[skill=(\d+)[^\]]*\]", lambda m: lookup(15, m.group(1), "Profession"), s)
    s = re.sub(r"\[faction=(\d+)[^\]]*\]", lambda m: lookup(8, m.group(1), "Faction"), s)
    s = re.sub(r"\[icon name=side_(alliance|horde)[^\]]*\]\[/icon\]", lambda m: f" ({m.group(1).title()}) ", s, flags=re.I)
    s = re.sub(r"\[br\]", " / ", s, flags=re.I)
    s = re.sub(r"\[/?[a-zA-Z0-9_-]+(?:=[^\]]*)?(?:\s+[^\]]*)?\]", "", s)
    s = re.sub(r"\s+", " ", s).strip()
    return s


def wh_markup(html: str) -> str:
    m = re.search(r'WH\.markup\.printHtml\(("(?:\\.|[^"\\])*")', html)
    if not m:
        raise RuntimeError("Could not find WH.markup.printHtml(...) in Wowhead HTML")
    return json.loads(m.group(1))


def classify_wh_section(toc: str, heading: str) -> str | None:
    """Map a Wowhead h3 section to a canonical slot, using the visible heading
    (toc labels are sometimes wrong, e.g. Protection Paladin 'Shields' is toc='2H Weapons')."""
    h = (heading or "").lower()
    t = (toc or "").lower()
    text = h if h else t
    if any(k in text for k in ("shield", "offhand", "off-hand", "off hand")):
        return "OFFHAND"
    if any(k in text for k in ("libram", "idol", "totem", "relic", "wand", "ranged", "thrown", "bow", "gun")):
        return "RANGED"
    if "weapon" in text:
        return "MAINHAND"
    simple = {
        "head": "HEAD", "neck": "NECK", "shoulder": "SHOULDER", "shoulders": "SHOULDER",
        "back": "BACK", "cloak": "BACK", "chest": "CHEST", "wrist": "WRIST", "wrists": "WRIST",
        "hands": "HANDS", "waist": "WAIST", "legs": "LEGS", "feet": "FEET",
        "rings": "FINGER", "ring": "FINGER", "trinkets": "TRINKET", "trinket": "TRINKET",
    }
    return simple.get(t)


def split_tabs(body: str) -> list[tuple[str | None, str]]:
    """Split a section body into (tabName, content) pieces. Content before the first tab is (None, ...)."""
    tokens = list(re.finditer(r'\[tab(?:\s+name=("[^"]*"|[^\s\]]+))?(?:\s[^\]]*)?\]|\[/tab\]|\[/tabs\]', body))
    if not tokens:
        return [(None, body)]
    pieces: list[tuple[str | None, str]] = []
    pos = 0
    current: str | None = None
    for m in tokens:
        chunk = body[pos:m.start()]
        if chunk.strip():
            pieces.append((current, chunk))
        tok = m.group(0)
        if tok.startswith("[tab") and not tok.startswith("[tabs"):
            name = m.group(1)
            current = name.strip('"') if name else ""
        else:
            current = None
        pos = m.end()
    tail = body[pos:]
    if tail.strip():
        pieces.append((current, tail))
    return pieces


def parse_rank_table(tbl: str, gatherer: dict, items_meta: dict[int, dict[str, Any]]) -> list[dict[str, Any]]:
    rows = re.findall(r"\[tr([^\]]*)\](.*?)\[/tr\]", tbl, re.S)
    if not rows:
        return []
    header_cells = [re.sub(r"\[/?[^\]]+\]", "", c).strip().lower()
                    for c in re.findall(r"\[td[^\]]*\](.*?)\[/td\]", rows[0][1], re.S)]
    if not header_cells or header_cells[0] != "rank":
        return []
    out: list[dict[str, Any]] = []
    for attrs, row in rows[1:]:
        tds = re.findall(r"\[td[^\]]*\](.*?)\[/td\]", row, re.S)
        if len(tds) < 2:
            continue
        rank_raw = re.sub(r"\[/?[^\]]+\]", "", tds[0])
        rank_raw = rank_raw.strip().split("\n")[0].strip()
        rank = normalize_rank(rank_raw)
        item_cell = tds[1]
        source_cell = tds[2] if len(tds) > 2 else ""

        # Walk the item cell, tracking faction icons preceding each item.
        found: list[tuple[int, str | None]] = []
        pending: str | None = None
        for m in re.finditer(r"\[icon name=side_(alliance|horde)[^\]]*\]|\[item=(\d+)[^\]]*\]", item_cell, re.I):
            if m.group(1):
                pending = m.group(1).title()
            else:
                found.append((int(m.group(2)), pending))
                pending = None
        if not found:
            continue

        source_text = resolve_wh_markup(source_cell, gatherer)
        src_parts: dict[str, str] = {}
        # Source cell may list faction-specific sources with icons too.
        if re.search(r"side_(alliance|horde)", source_cell, re.I):
            pieces = re.split(r"\[icon name=side_(alliance|horde)[^\]]*\]\[/icon\]", source_cell, flags=re.I)
            for j in range(1, len(pieces) - 1, 2):
                src_parts[pieces[j].title()] = resolve_wh_markup(pieces[j + 1], gatherer)
        plain_parts = [p.strip() for p in re.split(r"\s*/\s*|\s*\n\s*", source_text)]

        for idx, (iid, fac_icon) in enumerate(found):
            meta = items_meta.setdefault(iid, {"name": f"Item {iid}", "quality": 4})
            faction = fac_icon
            entry_source = source_text
            if faction and faction in src_parts:
                entry_source = src_parts[faction]
            elif len(found) == 2 and len(plain_parts) == 2:
                entry_source = plain_parts[idx]
            if not faction and len(found) == 2:
                faction = detect_faction(meta.get("name", "")) or detect_faction(entry_source)
            if not faction and len(found) == 1:
                faction = detect_faction(meta.get("name", ""))
            rec: dict[str, Any] = {"id": iid, "rank": rank}
            if faction:
                rec["faction"] = faction
            out.append(rec)
            if entry_source and not meta.get("source"):
                meta["source"] = entry_source
            if faction and not meta.get("faction"):
                meta["faction"] = faction
    return out


def tables_in(content: str) -> list[str]:
    # Some guides omit [/table]; fall back to the next table/heading/end.
    out = []
    for m in re.finditer(r"\[table[^\]]*\]", content):
        rest = content[m.end():]
        end = re.search(r"\[/table\]|\[table|\[h[2-5]\b|\[/tab\]|\[/tabs\]", rest)
        out.append(rest[:end.start()] if end else rest)
    return out


def first_rank_table(content: str, gatherer, items_meta) -> list[dict[str, Any]]:
    for tbl in tables_in(content):
        rows = parse_rank_table(tbl, gatherer, items_meta)
        if rows:
            return rows
    return []


def parse_wowhead_guide(html: str, tab: str | None, guide_url: str | None = None) -> tuple[str, dict[int, dict[str, Any]], dict[str, list[dict[str, Any]]]]:
    gatherer = parse_wowhead_gatherer(html)
    markup = wh_markup(html)
    updated = datetime.date.today().isoformat()
    m_upd = re.search(r'"dateModified"\s*:\s*"(\d{4}-\d{2}-\d{2})', html)
    if m_upd:
        updated = m_upd.group(1)

    items_meta: dict[int, dict[str, Any]] = {}
    for id_str, info in gatherer.get(3, {}).items():
        if id_str.isdigit():
            items_meta[int(id_str)] = {
                "name": info.get("name_enus") or info.get("name") or f"Item {id_str}",
                "quality": int(info.get("quality", 4)),
            }

    collected: dict[str, list[list[dict[str, Any]]]] = {}
    missing_tabs: dict[str, set[str]] = {}
    missing_sections: list[str] = []
    sections = re.split(r'(\[h3\s+toc="[^"]+"[^\]]*\][^\[]*\[/h3\])', markup)
    for i in range(1, len(sections), 2):
        head = sections[i]
        body = sections[i + 1]
        hm = re.match(r'\[h3\s+toc="([^"]+)"[^\]]*\]([^\[]*)\[/h3\]', head)
        toc, heading = (hm.group(1), hm.group(2)) if hm else ("", "")
        slot = classify_wh_section(toc, heading)
        if not slot:
            continue

        pieces = split_tabs(body)
        if tab is not None:
            chosen = [c for (name, c) in pieces if name == tab]
            if not chosen:
                # Never silently fall back to the whole section: that merged every
                # build's tabs into one list when Wowhead renamed the Survival tabs.
                available = sorted({n for (n, _) in pieces if n})
                missing_tabs.setdefault(tab, set()).update(available)
                missing_sections.append(f"{slot} ({heading.strip()})" if heading.strip() else slot)
                continue
        else:
            # Skip "Enchants" tabs; prefer the first tab when the section has tabs
            # (Raid / Phase 1 / General DPS / Defensive lists come first).
            named = [(n, c) for (n, c) in pieces if n is not None and n.lower() != "enchants"]
            chosen = [named[0][1]] if named else [body]

        for content in chosen:
            if slot == "MAINHAND" and re.search(r"\[h4", content):
                # Survival hunter splits Weapons into One-Handed / Offhands / Two-Handed subsections.
                subs = re.split(r"\[h4[^\]]*\]([^\[]*)\[/h4\]", content)
                if len(subs) > 1:
                    pre = first_rank_table(subs[0], gatherer, items_meta)
                    if pre:
                        collected.setdefault("MAINHAND", []).append(pre)
                    for j in range(1, len(subs), 2):
                        sub_slot = classify_wh_section("", subs[j]) or "MAINHAND"
                        rows = first_rank_table(subs[j + 1], gatherer, items_meta)
                        if rows:
                            collected.setdefault(sub_slot, []).append(rows)
                    continue
            rows = first_rank_table(content, gatherer, items_meta)
            if rows:
                collected.setdefault(slot, []).append(rows)

    if missing_tabs:
        found = sorted({n for names in missing_tabs.values() for n in names})
        raise RuntimeError(
            f"Wowhead guide {guide_url or '(unknown URL)'}: expected tab {tab!r} was not found in "
            f"{len(missing_sections)} slot section(s): {', '.join(missing_sections)}. "
            f"Tabs present there: {found or ['(no tabs)']}. "
            "The guide may have renamed or removed the tab; update WH_PATH_TO_SPEC."
        )

    rankings: dict[str, list[dict[str, Any]]] = {}
    for slot in SLOT_ORDER:
        lists = collected.get(slot)
        if not lists:
            continue
        merged: list[dict[str, Any]] = []
        seen: set[int] = set()
        # Interleave multiple lists for the same slot (e.g. 1H + 2H weapons) by rank.
        combined = [e for lst in lists for e in lst]
        for e in sort_by_rank(combined):
            if e["id"] in seen:
                continue
            seen.add(e["id"])
            merged.append(e)
        rankings[slot] = merged
    return updated, items_meta, rankings


# -----------------------------------------------------------------------------
# Per-spec "BIS List Last Updated" dates
# -----------------------------------------------------------------------------

WTBC_SPEC_DATES_FILE = SCRIPT_DIR / "wowtbc_spec_dates.json"
MONTH_ABBR = ["Jan", "Feb", "Mar", "Apr", "May", "Jun",
              "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


def format_display_date(iso_date: str) -> str:
    """'2026-12-07' -> 'Dec 7, 2026' (no leading zero on the day)."""
    d = datetime.date.fromisoformat(iso_date[:10])
    return f"{MONTH_ABBR[d.month - 1]} {d.day}, {d.year}"


def today_new_york() -> datetime.date:
    try:
        from zoneinfo import ZoneInfo
        return datetime.datetime.now(ZoneInfo("America/New_York")).date()
    except Exception:  # noqa: BLE001
        return datetime.date.today()


def wowhead_date_modified(html: str) -> str | None:
    m = re.search(r'"dateModified"\s*:\s*"(\d{4}-\d{2}-\d{2})', html)
    return format_display_date(m.group(1)) if m else None


def normalized_rankings_hash(phases: Any) -> str:
    blob = json.dumps(phases, sort_keys=True, separators=(",", ":"), ensure_ascii=True)
    return hashlib.sha256(blob.encode("utf-8")).hexdigest()


def update_wtbc_spec_dates(spec_rankings: dict[str, Any]) -> dict[str, str]:
    """Track when each wowtbc.gg spec's rankings last changed.

    State file: tools/wowtbc_spec_dates.json
      { "CLASS:specKey": { "hash": <sha256 of normalized rankings>, "lastUpdated": "Dec 21, 2026" } }
    First time a spec is seen -> baseline = today (America/New_York).
    Later runs -> lastUpdated only moves to today when the hash changes.
    """
    state: dict[str, Any] = {}
    if WTBC_SPEC_DATES_FILE.exists():
        try:
            loaded = json.loads(WTBC_SPEC_DATES_FILE.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                state = loaded
        except (json.JSONDecodeError, OSError) as e:
            warn(f"could not read {WTBC_SPEC_DATES_FILE.name} ({e}); re-baselining")
    today = format_display_date(today_new_york().isoformat())
    out: dict[str, str] = {}
    for key in sorted(spec_rankings):
        h = normalized_rankings_hash(spec_rankings[key])
        prev = state.get(key)
        if isinstance(prev, dict) and prev.get("hash") == h and prev.get("lastUpdated"):
            last = prev["lastUpdated"]
        else:
            if isinstance(prev, dict) and prev.get("hash") and prev.get("hash") != h:
                print(f"  wowtbc rankings changed for {key}: lastUpdated -> {today}")
            last = today
        state[key] = {"hash": h, "lastUpdated": last}
        out[key] = last
    WTBC_SPEC_DATES_FILE.write_text(json.dumps(state, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return out


def write_last_updated_lua(last_updated: dict[str, dict[str, str]]) -> None:
    lines = [
        "-- Auto-generated by tools/update_data.py - per-spec BIS list last-updated dates.",
        "-- Wowhead: guide dateModified. wowtbc.gg: tracked change date (tools/wowtbc_spec_dates.json).",
        "-- Keys are CLASS:specKey.",
        "local _, ns = ...",
        "ns.Data = ns.Data or {}",
        "",
        "ns.Data.LastUpdated = {",
    ]
    for src in ("wowtbc", "wowhead"):
        lines.append(f"    [{lua_str(src)}] = {{")
        for key in sorted(last_updated.get(src, {})):
            lines.append(f"        [{lua_str(key)}] = {lua_str(last_updated[src][key])},")
        lines.append("    },")
    lines.append("}")
    lines.append("")
    (DATA_DIR / "LastUpdated.lua").write_text("\n".join(lines), encoding="utf-8")


# -----------------------------------------------------------------------------
# wowtbc.gg parsing
# -----------------------------------------------------------------------------

def format_wtbc_source(g: dict[str, Any]) -> str:
    src = (g.get("source") or "").strip()
    stype = (g.get("source_type") or "").strip()
    zone = (g.get("zone") or "").strip()
    low = stype.lower()
    if low.startswith("quest"):
        return f"Quest: {src}" if src else stype
    if low == "crafted":
        return src if src else "Crafted"
    if low == "pvp":
        return f"PvP: {src}" if src else "PvP"
    if low == "vendor":
        return f"Vendor: {src}" if src else "Vendor"
    if low == "reputation":
        return f"Reputation: {src}" if src else "Reputation"
    if src and stype and low not in src.lower():
        if zone and zone.lower() not in low and zone.lower() not in src.lower():
            return f"{stype} ({zone}) — {src}"
        return f"{stype} — {src}"
    return src or stype or "Unknown Source"


def parse_wowtbc(raw_json: str) -> tuple[dict[int, dict[str, Any]], dict[str, dict[str, list[dict[str, Any]]]], list[dict[str, str]]]:
    data = json.loads(raw_json)
    ctx = data["result"]["pageContext"]
    bis_list = ctx["bisList"]

    items_meta: dict[int, dict[str, Any]] = {}
    for g in ctx.get("gearData", []):
        iid = g.get("id")
        if not isinstance(iid, int):
            continue
        meta: dict[str, Any] = {
            "name": g.get("name") or f"Item {iid}",
            "quality": RARITY_TO_QUALITY.get((g.get("rarity") or "epic").lower(), 4),
            "source": format_wtbc_source(g),
        }
        if g.get("ilvl"):
            meta["ilvl"] = int(g["ilvl"])
        faction = detect_faction(g.get("source_type") or "") or detect_faction(g.get("name") or "")
        if faction:
            meta["faction"] = faction
        items_meta[iid] = meta

    def add_entries(bucket_bis, bucket_alt, seen, entries, force_alt=False):
        for idx, entry in enumerate(entries or []):
            if not isinstance(entry, dict) or not isinstance(entry.get("id"), int):
                continue
            iid = entry["id"]
            if iid in seen:
                continue
            seen.add(iid)
            is_alt = force_alt or bool(entry.get("alternative", idx > 0))
            meta = items_meta.setdefault(iid, {"name": entry.get("name") or f"Item {iid}", "quality": 4, "source": "Unknown Source"})
            rec: dict[str, Any] = {"id": iid, "rank": "Alt" if is_alt else "BiS"}
            if meta.get("faction"):
                rec["faction"] = meta["faction"]
            (bucket_alt if is_alt else bucket_bis).append(rec)

    phases_out: list[dict[str, str]] = []
    rankings_by_phase: dict[str, dict[str, list[dict[str, Any]]]] = {}
    for raw_key, phase_id, phase_name in WTBC_PHASES:
        p_obj = bis_list.get(raw_key)
        if not isinstance(p_obj, dict) or not isinstance(p_obj.get("gear"), dict):
            continue
        phases_out.append({"id": phase_id, "name": phase_name})
        gear = p_obj["gear"]
        temp_bis: dict[str, list[dict[str, Any]]] = {}
        temp_alt: dict[str, list[dict[str, Any]]] = {}
        seen_slot: dict[str, set[int]] = {}

        def buckets(canon):
            return (temp_bis.setdefault(canon, []), temp_alt.setdefault(canon, []), seen_slot.setdefault(canon, set()))

        for raw_slot, entries in gear.items():
            canon = WTBC_SLOT_TO_CANONICAL.get(raw_slot.lower())
            if not canon:
                warn(f"wowtbc unknown slot '{raw_slot}'")
                continue
            if not isinstance(entries, list):
                continue
            b, a, s = buckets(canon)
            add_entries(b, a, s, entries)

        # offHandOptions: used when the "off hand" list is empty (e.g. casters with a 2H staff
        # list off-hands for 1H setups; BM/MM hunters list dual-wield off-hands here).
        oho = p_obj.get("offHandOptions")
        if isinstance(oho, list) and oho and not gear.get("off hand"):
            b, a, s = buckets("OFFHAND")
            add_entries(b, a, s, oho)

        # legendary: include as a BiS-tier main hand option if not already listed.
        leg = p_obj.get("legendary")
        if isinstance(leg, dict) and isinstance(leg.get("id"), int):
            b, a, s = buckets("MAINHAND")
            if leg["id"] not in s:
                s.add(leg["id"])
                b.append({"id": leg["id"], "rank": "BiS"})
                items_meta.setdefault(leg["id"], {"name": leg.get("name") or f"Item {leg['id']}", "quality": 5, "source": "Legendary"})

        slot_map: dict[str, list[dict[str, Any]]] = {}
        for slot in SLOT_ORDER:
            combined = temp_bis.get(slot, []) + temp_alt.get(slot, [])
            if combined:
                slot_map[slot] = combined
        rankings_by_phase[phase_id] = slot_map
    return items_meta, rankings_by_phase, phases_out


# -----------------------------------------------------------------------------
# Lua writers
# -----------------------------------------------------------------------------

def write_sources_lua(sources: list[dict[str, Any]]) -> None:
    lines = [
        "-- Auto-generated by tools/update_data.py — do not edit by hand.",
        "local _, ns = ...",
        "ns.Data = ns.Data or {}",
        "",
        "ns.Data.SourceOrder = { " + ", ".join(lua_str(s["id"]) for s in sources) + " }",
        "",
        "ns.Data.Sources = {",
    ]
    for s in sources:
        lines.append(f"    [{lua_str(s['id'])}] = {{")
        lines.append(f"        id = {lua_str(s['id'])},")
        lines.append(f"        name = {lua_str(s['name'])},")
        lines.append(f"        url = {lua_str(s['url'])},")
        lines.append(f"        updated = {lua_str(s['updated'])},")
        lines.append("        phases = {")
        for p in s["phases"]:
            lines.append(f"            {{ id = {lua_str(p['id'])}, name = {lua_str(p['name'])} }},")
        lines.append("        },")
        lines.append("    },")
    lines.append("}")
    lines.append("")
    (DATA_DIR / "Sources.lua").write_text("\n".join(lines), encoding="utf-8")


def write_item_locations_lua(merged_items: dict[int, dict[str, Any]]) -> None:
    lines = [
        "-- Auto-generated by tools/update_data.py — shared item metadata keyed once by itemID.",
        "local _, ns = ...",
        "ns.Data = ns.Data or {}",
        "",
        "ns.Data.ItemLocations = {",
    ]
    for iid in sorted(merged_items.keys()):
        m = merged_items[iid]
        parts = [
            f"name = {lua_str(m.get('name', f'Item {iid}'))}",
            f"quality = {int(m.get('quality', 4))}",
        ]
        if m.get("ilvl"):
            parts.append(f"ilvl = {int(m['ilvl'])}")
        parts.append(f"source = {lua_str(m.get('source') or 'Unknown Source')}")
        if m.get("faction"):
            parts.append(f"faction = {lua_str(m['faction'])}")
        lines.append(f"    [{iid}] = {{ {', '.join(parts)} }},")
    lines.append("}")
    lines.append("")
    (DATA_DIR / "ItemLocations.lua").write_text("\n".join(lines), encoding="utf-8")


def write_class_rankings_lua(class_file: str, spec_rankings: dict[str, dict[str, dict[str, dict[str, list[dict[str, Any]]]]]],
                             spec_order: list[str]) -> Path:
    lines = [
        f"-- Auto-generated by tools/update_data.py — {class_file} BiS rankings (all specs, wowtbc.gg + Wowhead).",
        "local _, ns = ...",
        "ns.Data = ns.Data or {}",
        "ns.Data.Rankings = ns.Data.Rankings or {}",
        f"ns.Data.Rankings[{lua_str(class_file)}] = ns.Data.Rankings[{lua_str(class_file)}] or {{}}",
        "",
    ]
    for spec_key in spec_order:
        by_source = spec_rankings.get(spec_key)
        if not by_source:
            continue
        lines.append(f"ns.Data.Rankings[{lua_str(class_file)}][{lua_str(spec_key)}] = {{")
        for src_id in ("wowtbc", "wowhead"):
            phases = by_source.get(src_id)
            if not phases:
                continue
            lines.append(f"    [{lua_str(src_id)}] = {{")
            for phase_id, slots in phases.items():
                lines.append(f"        [{lua_str(phase_id)}] = {{")
                for slot in SLOT_ORDER:
                    entries = slots.get(slot)
                    if not entries:
                        continue
                    lines.append(f"            [{lua_str(slot)}] = {{")
                    for e in entries:
                        fpart = f", faction = {lua_str(e['faction'])}" if e.get("faction") else ""
                        lines.append(f"                {{ id = {int(e['id'])}, rank = {lua_str(e['rank'])}{fpart} }},")
                    lines.append("            },")
                lines.append("        },")
            lines.append("    },")
        lines.append("}")
        lines.append("")
    path = DATA_DIR / f"Rankings_{class_file}.lua"
    path.write_text("\n".join(lines), encoding="utf-8")
    return path


# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------

def discover_wtbc_slugs() -> list[str]:
    html = fetch_url(WTBC_INDEX)
    slugs = []
    for s in re.findall(r"warcraftforever/bis-list/([a-z0-9-]+)/", html):
        if s not in slugs:
            slugs.append(s)
    return slugs


def discover_wh_paths() -> list[str]:
    html = fetch_url(WH_INDEX)
    paths = []
    for p in re.findall(r"forever/guide/classes/([a-z-]+/[a-z0-9-]+/bis[a-z0-9-]*)", html.replace("\\/", "/")):
        if p not in paths:
            paths.append(p)
    return paths


def count_entries(phases: dict[str, dict[str, list]]) -> int:
    return sum(len(v) for slots in phases.values() for v in slots.values())


def main() -> int:
    global OFFLINE, REFRESH
    OFFLINE = "--offline" in sys.argv
    REFRESH = "--refresh" in sys.argv
    DATA_DIR.mkdir(parents=True, exist_ok=True)

    # rankings[CLASS][spec][source][phase][slot] = [entries]
    rankings: dict[str, dict[str, dict[str, dict[str, dict[str, list]]]]] = {c: {} for c in CLASS_ORDER}
    wt_items_all: dict[int, dict[str, Any]] = {}
    wh_items_all: dict[int, dict[str, Any]] = {}
    wt_phases_union: list[dict[str, str]] = []
    wh_dates: list[str] = []
    wt_spec_rankings: dict[str, Any] = {}
    wh_last_updated: dict[str, str] = {}
    summary: list[tuple[str, str, str, int, int]] = []
    enchant_catalog = EnchantCatalog()
    # enchant_recs[CLASS][spec][source][phase][slot] = {id, alts}
    enchant_recs: dict[str, dict[str, dict[str, dict[str, dict[str, Any]]]]] = {c: {} for c in CLASS_ORDER}
    wt_enchant_raw: dict[tuple[str, str], dict[str, dict[str, dict[str, Any]]]] = {}

    # ---- wowtbc.gg ----
    slugs = discover_wtbc_slugs()
    print(f"wowtbc.gg: discovered {len(slugs)} spec pages")
    for slug in slugs:
        mapping = WTBC_SLUG_TO_SPEC.get(slug)
        if not mapping:
            warn(f"wowtbc slug '{slug}' has no canonical spec mapping; skipped")
            continue
        cls, spec = mapping
        raw = fetch_url(WTBC_JSON.format(slug=slug), min_interval=0.6)
        items, phases, phase_defs = parse_wowtbc(raw)
        wt_enchants = parse_wtbc_enchants(raw, enchant_catalog)
        if not wt_enchants:
            warn(f"wowtbc {slug} produced no enchant recommendations")
        for iid, m in items.items():
            wt_items_all.setdefault(iid, m)
        for p in phase_defs:
            if p not in wt_phases_union:
                wt_phases_union.append(p)
        rankings[cls].setdefault(spec, {})["wowtbc"] = phases
        wt_spec_rankings[f"{cls}:{spec}"] = {"rankings": phases, "enchants": wt_enchants}
        wt_enchant_raw[(cls, spec)] = wt_enchants
        enchant_recs[cls].setdefault(spec, {})["wowtbc"] = wt_enchants
        summary.append(("wowtbc", cls, spec, len(phases), count_entries(phases)))
        n_ench = sum(len(slots) for slots in wt_enchants.values())
        print(f"  wowtbc {slug:24s} -> {cls}/{spec}: {len(phases)} phases, {count_entries(phases)} entries, {n_ench} enchant slots")

    # ---- Wowhead ----
    paths = discover_wh_paths()
    print(f"Wowhead: discovered {len(paths)} BiS guides")
    for path in paths:
        targets = WH_PATH_TO_SPEC.get(path)
        if not targets:
            warn(f"Wowhead guide '{path}' has no canonical spec mapping; skipped")
            continue
        cls_slug, spec_slug, page = path.split("/")
        html = fetch_url(WH_GUIDE.format(cls=cls_slug, spec=spec_slug, page=page), min_interval=1.0)
        for cls, spec, tab in targets:
            updated, items, slots = parse_wowhead_guide(
                html, tab, WH_GUIDE.format(cls=cls_slug, spec=spec_slug, page=page))
            wh_dates.append(updated)
            wh_mod = wowhead_date_modified(html)
            if not wh_mod:
                warn(f"Wowhead {path} has no dateModified")
            wh_last_updated[f"{cls}:{spec}"] = wh_mod or "Unknown"
            for iid, m in items.items():
                wh_items_all.setdefault(iid, m)
            if not slots:
                warn(f"Wowhead {path} (tab={tab}) produced no rankings")
                continue
            missing = [s for s in ("HEAD", "CHEST", "LEGS") if s not in slots]
            if missing:
                warn(f"Wowhead {path} (tab={tab}) missing slots {missing}")
            rankings[cls].setdefault(spec, {})["wowhead"] = {"phase1": slots}
            n = sum(len(v) for v in slots.values())
            summary.append(("wowhead", cls, spec, 1, n))
            print(f"  wowhead {path:36s} tab={str(tab):14s} -> {cls}/{spec}: {len(slots)} slots, {n} entries")

    # ---- Wowhead enchant guides (separate from BiS gear pages) ----
    print("Wowhead: fetching enchant guides")
    wh_enchant_html: dict[str, str] = {}
    for cls in CLASS_ORDER:
        for spec_key, by_source in rankings[cls].items():
            path = WH_ENCHANT_PATH.get((cls, spec_key))
            recs_for_spec: dict[str, dict[str, Any]] = {}
            if path:
                url = "https://www.wowhead.com/forever/guide/classes/" + path
                try:
                    if path not in wh_enchant_html:
                        wh_enchant_html[path] = fetch_url(url, min_interval=1.0)
                    html = wh_enchant_html[path]
                    recs_for_spec = parse_wowhead_enchant_guide(
                        html,
                        parse_wowhead_gatherer(html),
                        wh_markup(html),
                        enchant_catalog,
                        spec_key,
                        warn,
                        url,
                    )
                except Exception as e:  # noqa: BLE001
                    warn(f"Wowhead enchant guide {path} failed ({e}); falling back to wowtbc.gg phase1")
                    recs_for_spec = {}
            else:
                warn(f"no Wowhead enchant guide mapping for {cls}/{spec_key}; falling back to wowtbc.gg phase1")
            if not recs_for_spec:
                fallback = (wt_enchant_raw.get((cls, spec_key)) or {}).get("phase1") or {}
                if fallback:
                    recs_for_spec = fallback
                    warn(f"Wowhead {cls}/{spec_key} enchants fell back to wowtbc.gg phase1 ({len(fallback)} slots)")
                else:
                    warn(f"Wowhead {cls}/{spec_key} has no enchant recommendations and no wowtbc fallback")
            if recs_for_spec:
                enchant_recs[cls].setdefault(spec_key, {})["wowhead"] = {"phase1": recs_for_spec}
                print(f"  wowhead enchants {cls}/{spec_key}: {len(recs_for_spec)} slots")

    # ---- merge item metadata ----
    referenced: set[int] = set()
    for cls in rankings.values():
        for spec in cls.values():
            for src in spec.values():
                for phase in src.values():
                    for entries in phase.values():
                        for e in entries:
                            referenced.add(e["id"])
    merged: dict[int, dict[str, Any]] = {}
    for iid in sorted(referenced):
        wh_m = wh_items_all.get(iid, {})
        wt_m = wt_items_all.get(iid, {})
        wh_src = (wh_m.get("source") or "").strip()
        wt_src = (wt_m.get("source") or "").strip()
        best_src = wh_src if (wh_src and wh_src.lower() not in ("unknown source", "unknown", "drop")) else (wt_src or wh_src or "Unknown Source")
        if wt_src and wt_src != "Unknown Source" and len(best_src) < 12:
            best_src = wt_src
        merged[iid] = {
            "name": wt_m.get("name") or wh_m.get("name") or f"Item {iid}",
            "quality": wt_m.get("quality") if "quality" in wt_m else wh_m.get("quality", 4),
            "ilvl": wt_m.get("ilvl"),
            "source": best_src,
            "faction": wt_m.get("faction") or wh_m.get("faction"),
        }

    wt_phases_union.sort(key=lambda p: [x[1] for x in WTBC_PHASES].index(p["id"]))
    write_sources_lua([
        {"id": "wowtbc", "name": "wowtbc.gg", "url": WTBC_INDEX,
         "updated": datetime.date.today().isoformat(), "phases": wt_phases_union},
        {"id": "wowhead", "name": "Wowhead", "url": WH_INDEX,
         "updated": max(wh_dates) if wh_dates else datetime.date.today().isoformat(),
         "phases": [{"id": "phase1", "name": "Phase 1"}]},
    ])
    write_item_locations_lua(merged)
    wt_last_updated = update_wtbc_spec_dates(wt_spec_rankings)
    write_last_updated_lua({"wowtbc": wt_last_updated, "wowhead": wh_last_updated})
    write_enchants_lua(DATA_DIR / "Enchants.lua", enchant_catalog)
    write_enchant_recs_lua(DATA_DIR / "EnchantRecs.lua", enchant_recs, CLASS_ORDER)

    written = []
    for cls in CLASS_ORDER:
        specs = rankings.get(cls) or {}
        if not specs:
            continue
        order = []
        for m in list(WTBC_SLUG_TO_SPEC.values()) + [t[:2] for v in WH_PATH_TO_SPEC.values() for t in v]:
            if m[0] == cls and m[1] not in order:
                order.append(m[1])
        written.append(write_class_rankings_lua(cls, specs, order))
    # Remove stale single-spec files from the old generator
    for old in DATA_DIR.glob("Rankings_*_*.lua"):
        if old.name.count("_") >= 2:
            print("  removing stale", old.name)
            old.unlink()

    print(f"\nGenerated in {DATA_DIR}:")
    for p in [DATA_DIR / "Sources.lua", DATA_DIR / "ItemLocations.lua", DATA_DIR / "LastUpdated.lua",
              DATA_DIR / "Enchants.lua", DATA_DIR / "EnchantRecs.lua"] + written:
        print(f"  - {p.name} ({p.stat().st_size} bytes)")
    print(f"  enchant catalog entries: {len(enchant_catalog.by_id)}")
    print(f"  unique referenced items: {len(merged)}")
    for src in ("wowtbc", "wowhead"):
        rows = [r for r in summary if r[0] == src]
        classes = sorted({r[1] for r in rows})
        print(f"  {src}: {len(classes)} classes, {len(rows)} specs, {sum(r[4] for r in rows)} ranked entries (all phases)")
    wt_specs = {(r[1], r[2]) for r in summary if r[0] == "wowtbc"}
    wh_specs = {(r[1], r[2]) for r in summary if r[0] == "wowhead"}
    if wt_specs - wh_specs:
        print("  specs only on wowtbc.gg:", sorted(wt_specs - wh_specs))
    if wh_specs - wt_specs:
        print("  specs only on Wowhead:", sorted(wh_specs - wt_specs))
    if WARNINGS:
        print(f"\n{len(WARNINGS)} warning(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
