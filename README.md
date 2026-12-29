# SlotKing

Best-in-Slot (BiS) gear browser for **World of Warcraft: Forever** (`1.60.1`), styled after the in-game Character PaperDoll.

## Features
- **PaperDoll + Side List UI:** Click any gear slot on your character to filter the BiS list, or view `All Slots` to scroll everything.
- **Multi-Source Comparison:** Switch between `wowtbc.gg` (default: Pre-Raid, Pre-Raid Realistic, Phase 1 T1) and `Wowhead Forever` (Phase 1).
- **All 9 Classes & 30 Specs/Builds:** Defaults to your current character's class and spec, with quick icon switching to inspect any other class or build.
- **Interactive Tooltips & Ownership Status:** Hover any item to see its tooltip, drop source/location, stat comparison against your equipped gear, and whether you already have it equipped or in your bags.
- **BiS Enchant Boxes:** Enchantable PaperDoll slots and BiS list cards show a compact status box — green with a check when the equipped item already has the recommended enchant, gold with a sparkle when the enchant is missing or different. Hover a box for the BiS enchant, budget alternatives, equipped status, and materials.
- **Gear Compare Tab:** Swap virtual items onto the same PaperDoll layout, picking from equipped gear, the active BiS list, bags, a bank scan (cached per character after the first bank visit), or an AtlasLoot search. The stats panel uses your live character-sheet baseline, applies talent/buff multipliers to primary-stat swaps, and can optionally apply recommended BiS enchants to unenchanted candidate items. **Include Active Buffs** keeps or strips live buffs during comparison.
- **Saved Loadouts:** Save up to 3 per-character wishlists of items and enchants. While you are in a dungeon or raid, SlotKing watches loot rolls, the loot window, and group loot chat, then shows a center-screen alert when a saved item drops.
- **One-Click Minimap Button:** Left-click to toggle SlotKing, right-click for the diagnostic log, drag to reposition around the minimap.

## Slash Commands
- `/slotking` or `/sking` — Toggle SlotKing
- `/slotking minimap` — Show or hide the minimap button
- `/slotking log` — Open the copyable diagnostic log window
- `/slotking test` — Run the built-in self-test
- `/slotking loottest` — Show a sample saved-loadout loot alert
- `/slotking help` — List all commands

## Updating BiS Data
```bash
python3 tools/update_data.py --refresh
```
