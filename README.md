# Mario Tennis GBC — New Game+

Restart Mario Tour (story mode) with your trained character, against tougher opponents.

**v0.9** is a ROM patch plus a save converter:

- **In-game New Game+.** On the main menu, highlight a finished Mario Tour file, then:
  - **SELECT ×2, then A (one beep):** opponents get tougher in steps. NG+ moves every story opponent's stats and AI halfway to the maximum; from NG++ (cycle 2) on, they're fully maxed.
  - **SELECT ×3, then A (two beeps):** opponents are fully maxed from the first New Game+.
  - **SELECT ×4, then A (three beeps):** computer play stays as in the original game. Each opponent's skills close a third of their distance to 10 at NG+, and half from NG++ on, so strengths and weaknesses stay.
  - **SELECT ×5, then A (four beeps):** computer play stays original; every skill is 10 from the first New Game+.
  The file restarts the story and keeps your character.
- **What "maxed" means.** All 11 skills at the game's top value (10), and the CPU's reaction delays and shot-chance at the strongest story opponent's values.
- **More EXP each cycle.** NG+ files earn ×1.25 EXP on cycle 1, ×1.5 on cycle 2, and so on (+0.25 per cycle), up to ×4 from cycle 12. Exhibition is unchanged.
- **The mode is on screen.** The text box on the main menu gets an extra line that changes with every SELECT tap, so there is no need to count. See [the label](#the-label).
- **Chimes on the main menu.** SELECT ×2 to ×5 play one to four "decide" beeps; a sixth tap plays "back" (disarmed).
- **Finished stories only.** New Game+ only works on a file that has won the Island Open (singles or doubles). On an unfinished file the second SELECT tap plays the "back" sound and A loads the file normally. The converter refuses such files unless you pass `--force`.
- **Transfer Pak content unlocked.** Yoshi, Wario, Waluigi, Bowser and the extra court, normally sent over from Mario Tennis 64 with the Transfer Pak, are unlocked the first time the main menu opens (as on Nintendo Switch Online).
- **Unchanged:** Exhibition (no stat, AI or EXP changes).
- **Save converter (optional).** `tools/ngplus.py` does the same reset outside the game. Files it converts are also marked as NG+, so the opponent bump applies to them too.

- Base game: *Mario Tennis (USA)* for Game Boy Color, CGB-BM8E
  - CRC32 `A781C63C`
  - MD5 `50af67f7321d84bd052f0e793ee0613c`
- Docs: [plain-language](docs/1-overview.md) · [engineer level](docs/2-engineer.md) · [deep technical](docs/3-technical.md) · [changelog](CHANGELOG.md)

## Patch

- Patch files: `patches/Mario Tennis NG+ v0.9.bps` (or `.ips`)
- Apply to the clean ROM above.
- Result: CRC32 `BE591AAA`, MD5 `751365ecf6ff39d45b548b79b96b23e1`

To build from source, you need RGBDS:

```
RGBDS=/path/to/rgbds ./build.sh "Mario Tennis (USA).gbc"
```

## In-game New Game+

1. On the main menu, move to the Mario Tour file (1–3).
2. Press SELECT two to five times (see the modes above), then A. The label shows what A will start. Any other button in between cancels, and so does a sixth tap.
3. You wake up in the dorm on the first day. Your level and stats carry over, and the file menu shows 00:00.

The reset happens as soon as the file loads, and the game saves it right away, so there's no undo. Back up your save first.

### The label

| Label | Meaning |
| --- | --- |
| `NG+1? STEPPED  AI+` | With the `?`: your current pick; A starts NG+ cycle 1 this way (SELECT ×2) |
| `NG+1? MAXED    AI+` | SELECT ×3 |
| `NG+1? SHAPE  OG AI` | SELECT ×4 |
| `NG+1? MAXED  OG AI` | SELECT ×5 |
| `NG+? SELECT AGAIN` | One tap so far; A loads the file normally |
| `NG+ CANCELLED` | Sixth tap; A loads the file normally |
| `FINISH STORY FIRST` | The file has not won the Island Open yet, so NG+ is refused |
| `NG+1 MAXED     AI+` | No `?`: the mode this file is running. Shown whenever the cursor is on it, and on the Play Alone / Play Doubles screen |

`AI+` = boosted computer play, `OG AI` = original computer play. Files that aren't NG+ show no label.

## Save converter

```
python3 tools/ngplus.py "Mario Tennis (USA).sav" "Mario Tennis (USA) NG+.sav" --slot 1
```

- `--slot` is the Mario Tour file number (1–3).
- `--mode stepped|max|shape|maxstats` picks the difficulty, like SELECT ×2 to ×5 (default stepped). Replaces `--max` / `--ai`.
- The converter prints the EXP multiplier the new cycle will get.
- `--set-mode M` only switches the mode on an existing file, without resetting anything.
- Back up your original save first. The tool refuses to overwrite its input.
- Rename the output to match your ROM, or load it in your emulator.
- Requirements: Python 3, no other packages.

## What's kept and what's reset

| Kept | Reset to a brand-new file |
| --- | --- |
| Player and doubles partner: names, looks, handedness, level, all 11 stats | Story progress and event flags |
| The file's ID (keeps N64 Transfer Pak pairing intact) | Map position, play time, other characters |
| Files 2 and 3, Exhibition/minigame unlocks and records | The file's extra data block |

The NG+ file starts the way a new file does when you reload it: in your dorm room, at the first day of practice.
