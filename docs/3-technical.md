# Deep technical notes (v0.1)

ROM: Mario Tennis (USA), CGB-only (`$143=C0`), MBC5+RAM+BATTERY (`$147=1B`), 2 MB (`$148=06`), 32 KB SRAM (`$149=03`). Header checksum `A5`, global `64E3`. RAM bank select is written to `$4000`, with a shadow copy in HRAM `$FF97`. SRAM enable is `$0A` written to `$0000`.

## Bank 03: save module
The jump table is at `03:4000`: 36 word pointers. The ones identified so far:

| Address | Purpose |
|---|---|
| `47F9` | Wipe all 4 SRAM banks |
| `404A` | Write default header and directory (the directory init table is long and unrolled) |
| `4844` | Header checksum: 16-bit sum of `A038..A76F` (0x738 bytes), stored LE at `A030` |
| `4866` / `48A1` | Mirror bank 0 `A000-A7FF` into bank 1, as four 0x200 chunks copied through `C600` |
| `4945` | Verify the header checksum |
| `495D` | Boot check: magic at `A020`, then checksum; on failure restore from bank 1; if that fails too, wipe and reinit |
| `4A79` | `bc = A060 + a*16`: address of a directory entry |
| `4A89` | Write block (`b` = index, `hl` = source): copy, sum, set used=1 and the checksum, then mirror |
| `4B9B` | Read block and verify its checksum (returns `FE` if unused, `FF` if bad) |
| `4AFF` | Tour-file load: tries block `2n`, then `2n+1` |

Magic string at `03:47E9`: `CAMELOTGBTENNIS\0`.

### Directory entry (16 bytes at `A060 + i*16`)
- `+0` used
- `+1` SRAM bank
- `+2` u16 offset from `A000`
- `+4` u16 size
- `+6` u16 byte-sum checksum
- `+8,+9` tag (`C600` on backup writes)

| Entries | Contents |
|---|---|
| `00-05` | Tour files: main/extra blocks at `A800/AB00`, `AD00/B000`, `B200/B500`; sizes `300/200` |
| `06-1A` | Other bank 0 data (global/options/records; not mapped yet) |
| `1B-35` | Bank 1 backups (`1B+i` mirrors `i` for the tour files) |
| `36-3F` | Bank 2: `A000`, `A300` (0x300 each), six 0x20 blocks used by default (`A600-A6BF`), `A6C0`, `A720` (0xDA0) |

## Tour main block (WRAM `C800-CAFF` = SRAM `A800+`)

| Offset | Contents |
|---|---|
| `+000` | Player record (stored copy) |
| `+040` | Partner record (stored copy) |
| `+080` | u32 file ID. Read by `02:4261`/`02:42D6`, which compare it against the other files' IDs. Default `+084 = 56`. |
| `+08E..+090` | Map position after the first dorm save (`1E 1B 07`) |
| `+0A3..+0AB` | Frequently used world variables; play time is around here (resets with the template) |
| `+0BB..+0BD` | Read with the ID in `02:4352`/`4368`, so kept |
| `+0E4..+0F8` | Heavily used script variables |
| `+100` | Player record (working copy); `+118` = level, as shown in the file menu |
| `+140` | Partner record (working copy) |
| `+180..+1BF` | Not mapped |
| `+1C0..` | Event flags, MSB first: flag `00` = `C9C0` bit 7. The debug Flags editor confirms it (flag `1E` = `C9C3` bit 1). The debug Level Up sets flag `1C`. |
| `+200..+2FF` | Other character records, e.g. `Kate` at `+280` |

### Character record (0x40 bytes)

| Offset | Contents |
|---|---|
| `+00` | Name, ASCII, NUL-padded |
| `+0B` | Main character: 0 = Alex, 1 = Nina |
| `+0C,+0D` | Appearance/hand bytes |
| `+10..+17` | Look/palette bytes (repeated at `+30`) |
| `+18` | Level |
| `+20..+2A` | Stats, 0-based (shown value = raw + 1), in this order: Top, Slice, Serve, Stroke, Volley, Angle, Placement, Speed, Dash, Reaction, Stop |

Verified against the character-select screens for Alex (Stroke 2, Dash 3) and Harry (Top 2, Serve 3, Angle 2, Speed 2).

## Converter algorithm
1. Check the input's own checksums. Refuse if any fail.
2. `new = fresh template block`: captured from the game itself, right after character creation, for Alex or Nina; chosen by `+0B`.
3. Copy the KEEP ranges from the old block: `000-07F`, `080-083`, `0BB-0BD`, `100-17F`.
4. Write the new block to entry `2n`. Mark the extra block `2n+1` unused and zeroed, as on a fresh file. Copy both into their backups `1B+2n` and `1C+2n`.
5. Recompute every used block checksum and the header checksum, then mirror bank 0 `A000-A7FF` into bank 1.

## Test log (PyBoy 2.x, headless)
- **Fake cleared save.** Took a dorm save and set all stats to raw `0F` in all four records, level `09`, and filled flags `C9C0..C9C7` with `FF`.
- **Converted result.** The file menu shows `Alex LV 9 00:00`. The game loads into the dorm. After about 40 dialogue steps, WRAM shows `C918=09`, stats `0F` ×11, and flags `00 01 00 …` (fresh).
- **Nina template.** A Nina file converts and loads into her dorm.
- **Not tested.** A real cleared save, Transfer Pak, real hardware.

## Tools
- `tools/mtsave.py`: save library (parse, verify, fix).
- `tools/ngplus.py`: the converter.
- Debug menu: GameShark `01019EFF` (sets `FF9E=01`), then press A while you can move.
