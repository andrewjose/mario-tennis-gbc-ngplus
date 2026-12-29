# Changelog

## v0.9 — 2026-12-28
- **NG+ mode shown on screen.** The main menu's text box gets a second line on Mario Tour files, updated on every SELECT tap: `NG+1? STEPPED  AI+`, `NG+1? MAXED    AI+`, `NG+1? SHAPE  OG AI`, `NG+1? MAXED  OG AI`, `NG+ CANCELLED`. `AI+` = boosted computer play, `OG AI` = original.
- Files already on NG+ show their active mode (without the `?`) on the main menu and on the Play Alone / Play Doubles screen. Other files look as before.
- An unfinished file says `FINISH STORY FIRST` when NG+ is refused.
- Beeps, tap counts and difficulty are unchanged. Saves from v0.8 work as they are.
- Patched ROM CRC32 `BE591AAA`.

## v0.8 — 2026-12-28
- **SELECT ×4:** original computer play (AI); each opponent skill closes a third of its distance to 10 at NG+, half from NG++, so strengths and weaknesses stay.
- **SELECT ×5:** original computer play; all skills 10 from the first NG+.
- SELECT ×2 / ×3 unchanged; chimes are one to four beeps, and a new tap or A during a chime is honored.
- Converter: `--mode stepped|max|shape|maxstats` and `--set-mode` replace `--max` / `--set-max`.
- Patched ROM CRC32 `939A499E`.

## v0.7 — 2026-11-27
- **SELECT ×2:** stepped difficulty — NG+ moves every opponent stat and AI value halfway to max; NG++ and later are fully maxed.
- **SELECT ×3:** fully maxed from cycle 1.
- Replaces v0.3–v0.6's +3 stats per cycle and optional AI boost (stats-only mode dropped). Converter: `--max on|off` / `--set-max` (`--ai` / `--set-ai` kept as aliases).
- Patched ROM CRC32 `93055B0B`.

## v0.6 — 2026-11-26
- **NG+ only on a finished story:** Island Open won (event flag 218 or 219). Checked on load and, for the chime, straight from SRAM on the main menu; an unfinished file gets the "back" sound and loads normally. Converter refuses unfinished files unless `--force`.
- **Transfer Pak content unlocked:** the main menu sets the global flags the N64 Transfer Pak would (Yoshi, Wario, Waluigi, Bowser, extra court), once.
- Patched ROM CRC32 `6D08F234`.

## v0.5 — 2026-11-26
- **EXP boost is now linear per cycle:** ×(1 + 0.25 × NG+ cycle), capped at ×4 from cycle 12. Replaces v0.4's save-calibrated multiplier, which gave ×8.5 on a main-only file. Read from the NG+ count at payout time; `C88C` no longer used.
- Chime unchanged from v0.4.
- Patched ROM CRC32 `4A933C38`.
- Docs: how the game pays EXP (first-win bonus per match, level-bracket performance points, matchup factor).

## v0.4 — 2026-11-26
- **EXP multiplier on NG+ files** so both characters reach Lv99 around the end of one NG+ run. Set when NG+ starts from the EXP both characters earned on the first run: `ceil(10 × (55338 − E) / E)` eighths, clamped ×1..×16, stored at `C88C`. Applied to match payouts (`1E:6695`) and accumulated/Transfer Pak payouts (`1E:6B40`). Exhibition untouched.
- **Arming chime** on the main menu's Mario Tour row: SELECT ×2 = one "decide" beep, ×3 = two beeps, a fourth tap = "back" sound.
- **Converter** sets the same multiplier and prints it.
- Patched ROM CRC32 `76CB014D`.

## Testing notes — 2026-11-26 (no ROM change)
- Self-playtest of v0.3 in real junior-class ranking matches: opponent bumps and AI values confirmed in the live match data, EXP per match the same as NG (loss 6; win 106-110 vs 110). Details in `docs/3-technical.md`.
- Found the real EXP field: character record `+2C` (u16). It's inside the kept records, so EXP progress carries into NG+.
- Added `tools/test/expmatch.py`.

## v0.3 — 2026-11-26
- **Per-cycle stat boost.** +3 per NG+ cycle (count at `C88A`), capped at raw 9. Every stat is maxed by cycle 3.
- **AI boost (new, optional).** Stored at `C88B` bit 0.
  - Each cycle moves the CPU delay bytes (record `+1B`/`+1C`/`+1D`) down by 6/5/3 and the chance byte (`+1E`) up by 0x40.
  - They stop at the strongest story opponent's values (`08 07 03 FF`). Every opponent is at max by cycle 5.
- **In game.** SELECT ×2 + A = NG+ without the AI boost; SELECT ×3 + A = NG+ with it.
- **Converter.** `--ai on|off`, plus `--set-ai on|off` to flip the setting on an existing file without a reset.
- **EXP inputs unchanged.** Level (`+18`) and the `+19` word aren't touched; checked in a story match.

## v0.2 — 2026-11-26
- **ROM patch (new).** Pressing SELECT, SELECT, then A on a Mario Tour file starts New Game+ in game. It keeps the player and partner (level, stats, looks), the file ID and the NG+ count, and resets everything else to a brand-new file.
- **Opponents.** On NG+ files, story opponents get +3 to every stat, capped at the game's maximum (raw 9, shown as 10). Exhibition (`C36C` = 3) is left alone.
- **NG+ count.** Stored in the tour file at offset `+08A` (`C88A`). The converter sets it too.
- **New tools.** `build.sh` (RGBDS) and `tools/mkpatch.py` (IPS/BPS writer that verifies both patches by applying them).

## v0.1 — 2026-11-26
- First version: `tools/ngplus.py` save converter plus `tools/mtsave.py` (save format library).
- Keeps the player and partner records and the file ID. Resets everything else in the tour file, using a brand-new Alex or Nina file as the template (chosen automatically).
- Verified headlessly (PyBoy) on test saves; not yet run on a real cleared save.
