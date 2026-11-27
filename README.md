# Mario Tennis GBC — New Game+

Restart Mario Tour (story mode) with your trained character, against tougher opponents.

**v0.4** is a ROM patch plus a save converter:

- **In-game New Game+.** On the main menu, highlight a Mario Tour file, then:
  - **SELECT ×2, then A:** New Game+ with the stat boost only.
  - **SELECT ×3, then A:** New Game+ with the stat boost plus the AI boost.
  The file restarts the story and keeps your character.
- **Harder each cycle.** Story opponents get **+3 in every stat per New Game+ cycle** (+3, +6, +9), capped at the game's maximum of 10.
- **AI boost (optional).** Opponents react faster and go for shots more often each cycle. By cycle 5 every opponent plays like the strongest one in the story.
- **Max level by the end of your first New Game+ run.** NG+ files earn boosted EXP. When NG+ starts, the patch looks at how much EXP both characters earned on the first run and sets a multiplier so one more story run pays about 1.25× what's still needed to get both to Lv99 (at least ×1, at most ×16). Example: player Lv39 + partner Lv5 gives ×8.5.
- **Chimes on the main menu.** On a Mario Tour file, the second SELECT tap plays one "decide" beep (NG+), the third plays two beeps (NG+ with the AI boost), and a fourth tap plays the "back" sound (disarmed).
- **Unchanged:** Exhibition (no stat, AI or EXP changes).
- **Save converter (optional).** `tools/ngplus.py` does the same reset outside the game. Files it converts are also marked as NG+, so the opponent bump applies to them too.

- Base game: *Mario Tennis (USA)* for Game Boy Color, CGB-BM8E
  - CRC32 `A781C63C`
  - MD5 `50af67f7321d84bd052f0e793ee0613c`
- Docs: [plain-language](docs/1-overview.md) · [engineer level](docs/2-engineer.md) · [deep technical](docs/3-technical.md) · [changelog](CHANGELOG.md)

## Patch

- Patch files: `patches/Mario Tennis NG+ v0.4.bps` (or `.ips`)
- Apply to the clean ROM above.
- Result: CRC32 `76CB014D`, MD5 `5848ad6903d49c6a2c1cb2bec537d858`

To build from source, you need RGBDS:

```
RGBDS=/path/to/rgbds ./build.sh "Mario Tennis (USA).gbc"
```

## In-game New Game+

1. On the main menu, move to the Mario Tour file (1–3).
2. Press SELECT twice (stats only, one beep) or three times (stats + AI, two beeps), then A. Any other button in between cancels. A fourth tap plays the "back" sound and starts the count over.
3. You wake up in the dorm on the first day. Your level and stats carry over, and the file menu shows 00:00.

The reset happens as soon as the file loads, and the game saves it right away, so there's no undo. Back up your save first.

## Save converter

```
python3 tools/ngplus.py "Mario Tennis (USA).sav" "Mario Tennis (USA) NG+.sav" --slot 1
```

- `--slot` is the Mario Tour file number (1–3).
- `--ai on` turns on the AI boost for this New Game+ (default off).
- The converter sets the same EXP multiplier the in-game reset would, and prints it.
- `--set-ai on|off` only switches the AI boost on an existing file, without resetting anything.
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
