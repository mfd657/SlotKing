#!/usr/bin/env bash
# Build a side-by-side SlotKingTest addon zip for local WoW: Forever testing.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/addon/SlotKing"
OUT_DIR="${1:-/opt/cursor/artifacts}"
STAGE="$(mktemp -d)"
DEST="$STAGE/SlotKingTest"

mkdir -p "$DEST/Data" "$DEST/UI" "$DEST/Media" "$OUT_DIR"

# Copy addon tree, then isolate every SlotKing identifier so this build can run
# beside production SlotKing without shared frames, slash commands, or saved vars.
cp -a "$SRC/." "$DEST/"

# Rename TOC files to the test addon name.
if [[ -f "$DEST/SlotKing.toc" ]]; then
  mv "$DEST/SlotKing.toc" "$DEST/SlotKingTest.toc"
fi
if [[ -f "$DEST/SlotKing_Camelot.toc" ]]; then
  mv "$DEST/SlotKing_Camelot.toc" "$DEST/SlotKingTest_Camelot.toc"
fi

python3 - "$DEST" <<'PY'
import os, sys
root = sys.argv[1]
replacements = [
    ("SlotKingDB", "SlotKingTestDB"),
    ("SlotKingMainFrame", "SlotKingTestMainFrame"),
    ("SlotKingMinimapButton", "SlotKingTestMinimapButton"),
    ("SlotKingLogFrame", "SlotKingTestLogFrame"),
    ("SlotKingLogScrollFrame", "SlotKingTestLogScrollFrame"),
    ("SlotKingLogEditBox", "SlotKingTestLogEditBox"),
    ("SlotKingListScrollFrame", "SlotKingTestListScrollFrame"),
    ("SlotKingGearCompareSearch", "SlotKingTestGearCompareSearch"),
    ("SlotKingGearCompareStatsScroll", "SlotKingTestGearCompareStatsScroll"),
    ("SlotKingGearComparePickerScroll", "SlotKingTestGearComparePickerScroll"),
    ("SlotKingGearCompareAtlasWorker", "SlotKingTestGearCompareAtlasWorker"),
    ("SlotKingSavedLoadoutsSearch", "SlotKingTestSavedLoadoutsSearch"),
    ("SlotKingSavedLoadoutsRename", "SlotKingTestSavedLoadoutsRename"),
    ("SlotKingSavedLoadoutsPickerScroll", "SlotKingTestSavedLoadoutsPickerScroll"),
    ("SlotKingSavedLoadoutsEnchantScroll", "SlotKingTestSavedLoadoutsEnchantScroll"),
    ("SlotKingLootAlertFrame", "SlotKingTestLootAlertFrame"),
    ("SlotKingScanTooltip", "SlotKingTestScanTooltip"),
    ("SlotKingBuffScanTooltip", "SlotKingTestBuffScanTooltip"),
    ("SlotKingDropdownCatcher", "SlotKingTestDropdownCatcher"),
    ("SlotKingDropdownMenu", "SlotKingTestDropdownMenu"),
    ("SlotKingEnchantTooltip", "SlotKingTestEnchantTooltip"),
    ("SLASH_SLOTKING1", "SLASH_SLOTKINGTEST1"),
    ("SLASH_SLOTKING2", "SLASH_SLOTKINGTEST2"),
    ('SlashCmdList["SLOTKING"]', 'SlashCmdList["SLOTKINGTEST"]'),
    ("/slotking", "/slotkingtest"),
    ("/sking", "/skt"),
    ("Interface\\\\AddOns\\\\SlotKing\\\\", "Interface\\\\AddOns\\\\SlotKingTest\\\\"),
    ("Interface\\AddOns\\SlotKing\\", "Interface\\AddOns\\SlotKingTest\\"),
    ("[SlotKing]", "[SlotKingTest]"),
    ('addonName or "SlotKing"', 'addonName or "SlotKingTest"'),
    ('ns.ADDON_NAME = "SlotKing"', 'ns.ADDON_NAME = "SlotKingTest"'),
    ("=== SlotKing Diagnostic Log ===", "=== SlotKingTest Diagnostic Log ==="),
    ("=== End SlotKing Diagnostic Log ===", "=== End SlotKingTest Diagnostic Log ==="),
    ("SlotKing version:", "SlotKingTest version:"),
]
for dirpath, _, files in os.walk(root):
    for name in files:
        if not name.endswith((".lua", ".toc", ".xml")):
            continue
        path = os.path.join(dirpath, name)
        with open(path, "r", encoding="utf-8") as fh:
            text = fh.read()
        for old, new in replacements:
            text = text.replace(old, new)
        with open(path, "w", encoding="utf-8") as fh:
            fh.write(text)

toc = os.path.join(root, "SlotKingTest.toc")
with open(toc, "r", encoding="utf-8") as fh:
    lines = fh.read().splitlines()
out = []
for line in lines:
    if line.startswith("## Title:"):
        out.append("## Title: SlotKing (Test)")
    elif line.startswith("## SavedVariables:"):
        out.append("## SavedVariables: SlotKingTestDB")
    elif line.startswith("## Interface:"):
        out.append("## Interface: 16001")
    elif line.startswith("## Notes:"):
        out.append("## Notes: Side-by-side test build of SlotKing for WoW: Forever. Does not share saved variables or slash commands with production SlotKing.")
    else:
        out.append(line)
with open(toc, "w", encoding="utf-8") as fh:
    fh.write("\n".join(out) + "\n")

camelot = os.path.join(root, "SlotKingTest_Camelot.toc")
if os.path.exists(camelot):
    with open(camelot, "r", encoding="utf-8") as fh:
        lines = fh.read().splitlines()
    out = []
    for line in lines:
        if line.startswith("## Title:"):
            out.append("## Title: SlotKing (Test)")
        elif line.startswith("## SavedVariables:"):
            out.append("## SavedVariables: SlotKingTestDB")
        elif line.startswith("## Interface:"):
            out.append("## Interface: 16001")
        else:
            out.append(line)
    with open(camelot, "w", encoding="utf-8") as fh:
        fh.write("\n".join(out) + "\n")
PY

# Guard: production identifiers must not remain in the test package.
python3 - "$DEST" <<'PY2'
import os, sys, re
root = sys.argv[1]
leaks = []
patterns = [
    re.compile(r"SlotKingDB"),
    re.compile(r"SlotKingMainFrame"),
    re.compile(r"SlotKingMinimapButton"),
    re.compile(r"/slotking(?!test)"),
    re.compile(r"/sking"),
    re.compile(r"SLASH_SLOTKING[^T]"),
    re.compile(r'SlashCmdList\["SLOTKING"\]'),
]
for dirpath, _, files in os.walk(root):
    for name in files:
        if not name.endswith((".lua", ".toc")):
            continue
        path = os.path.join(dirpath, name)
        with open(path, encoding="utf-8") as fh:
            for i, line in enumerate(fh, 1):
                for pat in patterns:
                    if pat.search(line):
                        leaks.append(f"{path}:{i}:{line.rstrip()}")
if leaks:
    print("SlotKingTest isolation failed; leftover production identifiers:")
    print("\n".join(leaks))
    sys.exit(1)
PY2

ZIP="$OUT_DIR/SlotKingTest.zip"
rm -f "$ZIP"
(cd "$STAGE" && zip -qr "$ZIP" SlotKingTest)
rm -rf "$STAGE"
echo "Wrote $ZIP"
unzip -l "$ZIP" | head -40
