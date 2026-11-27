# Changelog

## v0.2 — 2026-11-26
- **ROM patch (new).** Pressing SELECT, SELECT, then A on a Mario Tour file starts New Game+ in game. It keeps the player and partner (level, stats, looks), the file ID and the NG+ count, and resets everything else to a brand-new file.
- **Opponents.** On NG+ files, story opponents get +3 to every stat, capped at the game's maximum (raw 9, shown as 10). Exhibition (`C36C` = 3) is left alone.
- **NG+ count.** Stored in the tour file at offset `+08A` (`C88A`). The converter sets it too.
- **New tools.** `build.sh` (RGBDS) and `tools/mkpatch.py` (IPS/BPS writer that verifies both patches by applying them).

## v0.1 — 2026-11-26
- First version: `tools/ngplus.py` save converter plus `tools/mtsave.py` (save format library).
- Keeps the player and partner records and the file ID. Resets everything else in the tour file, using a brand-new Alex or Nina file as the template (chosen automatically).
- Verified headlessly (PyBoy) on test saves; not yet run on a real cleared save.
