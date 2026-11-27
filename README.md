# Mario Tennis GBC — New Game+

Restart Mario Tour (story mode) with your trained character, against tougher opponents.

**v0.2** is a ROM patch plus a save converter:

- **In-game New Game+.** On the main menu, highlight a Mario Tour file, press **SELECT twice**, then **A**. The file restarts the story and keeps your character.
- **Harder opponents.** On an NG+ file, every story opponent gets **+3 in every stat**, capped at the game's maximum of 10. Exhibition isn't affected.
- **Save converter (optional).** `tools/ngplus.py` does the same reset outside the game. Files it converts are also marked as NG+, so the opponent bump applies to them too.

- Base game: *Mario Tennis (USA)* for Game Boy Color, CGB-BM8E
  - CRC32 `A781C63C`
  - MD5 `50af67f7321d84bd052f0e793ee0613c`
- Docs: [plain-language](docs/1-overview.md) · [engineer level](docs/2-engineer.md) · [deep technical](docs/3-technical.md) · [changelog](CHANGELOG.md)

## Patch

- Patch files: `Mario Tennis NG+ v0.2.bps` (or `.ips`)
- Apply to the clean ROM above.
- Result: CRC32 `CC5825B2`, MD5 `a84d30a8b56bfff7a324ebb6a4237eec`

To build from source, you need RGBDS:

```
RGBDS=/path/to/rgbds ./build.sh "Mario Tennis (USA).gbc"
```

## In-game New Game+

1. On the main menu, move to the Mario Tour file (1–3).
2. Press SELECT, SELECT, then A. Any other button in between cancels.
3. You wake up in the dorm on the first day. Your level and stats carry over, and the file menu shows 00:00.

The reset happens as soon as the file loads, and the game saves it right away, so there's no undo. Back up your save first.

## Save converter

```
python3 tools/ngplus.py "Mario Tennis (USA).sav" "Mario Tennis (USA) NG+.sav" --slot 1
```

- `--slot` is the Mario Tour file number (1–3).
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
