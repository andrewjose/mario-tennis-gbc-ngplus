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
| `+2C,+2D` | EXP toward the next level, u16 LE (confirmed in the v0.3 playtest: +110 after a win wrote `6E 00`) |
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

# v0.2 ROM patch

- Source: `src/ngplus.asm`
- Build: `build.sh`
- Base ROM: CRC32 `A781C63C`
- Patched ROM: CRC32 `CC5825B2`, MD5 `a84d30a8b56bfff7a324ebb6a4237eec`

## Changed bytes

| Address | Was | Now |
|---|---|---|
| `00:0343` | `ldh [$91],a / ret` | `jp JoyLatch` |
| `00:0063-0088` | free space | `JoyLatch` |
| `00:0090-00A4` | free space | `Tramp02` |
| `02:40E3` | `pop de / ld a,b / call $4C58` | `call OppBump / nop / nop` |
| `02:5EFB…` | free space | `OppBump`, `NewGamePlus`, `CopyC`, `TemplateSegs` (505 bytes) |
| `10:4FE9` | `rst $18 / db $06,$1E` | `call Hook10` |
| `10:7E40` | free space | `Hook10` |

## RAM used

| Address | Purpose |
|---|---|
| `$C88A` | NG+ count. Tour block `+08A`, so it's saved with the file. No direct references in the ROM; zero in every file seen. Outside the clears at `08:407C` (`C8F0-C8FF`), `08:40BF` (`C8C0-C8EF`) and `02:421F` (whole block, new file only). |
| `$CCA0` | Arming latch, not saved. Zero in 13 sampled WRAM states and no direct references. States: `$A1` after one SELECT, `$A2` after two. |

Dead end: `$C8FF`. It survives overworld play and saves, but `08:407C` clears it when a match is set up.

## Joypad (`00:02EB`)
- `$FF90` = held buttons, `$FF94` = buttons newly pressed this frame.
- Bit order: A=0, B=1, SELECT=2, START=3, Right=4, Left=5, Up=6, Down=7.

`JoyLatch` keeps the original `ldh [$91],a` and preserves AF. On `$FF94`:
- `$04` (SELECT alone): advances the latch, `$A1` → `$A2`.
- `$01` (A alone): leaves the latch as it is.
- Any other nonzero value: clears the latch.

## File load
The main-menu loader is at `10:4FDF`:
- sets `[C36C]` (the slot)
- `rst $18 / db $1A,$03` (`03:4D64`: load block `2n` into `C800`)
- `cp $FE` (`FE` = empty slot, goes to character creation)

Then the original farcall `1E:[4006]`. The tour-file save `03:4D10` follows right after. Bank `02:4FB0-5118` has a debug look-alike (`02:4FCB`) that the normal menu never uses.

`farcall` is `rst $18` (`00:01B6`). The two inline bytes are a jump-table offset (target address = `[bank:4000+arg]`) and a bank number. The current bank is shadowed in `$FF95`.

`Tramp02` saves `$FF95`, maps bank 2, calls `NewGamePlus`, then restores the bank.

`NewGamePlus` (all registers preserved):
1. Reads and clears `CCA0`. Continues only if it was `$A2`.
2. Saves the old `C88A`.
3. Copies the template over `C884-C8BA`, `C8BE-C8FF` and `C980-CAFF`.
4. Writes old count + 1 (saturating) to `C88A`.

The kept ranges are the same as the converter's.

## Opponent builder (`02:4066`)
- Inputs: `b` = character id, `c` = slot. The record is at `CA00 + (c&3)*0x40` (`02:420E`).
- `b = $FF`: empty slot. `b = $90`: the player clone. `b` bit 7 set: player/partner copy from `C900`/`C940`.
- Otherwise: clear 0x40 bytes, copy the 0x1D-byte table entry from `02:52CF + id*0x1D` (`02:41EE`) to record `+0F`, set `+0B`/`+0C`, then the name.

Table entry layout = record bytes `+0F..+2B`:

| Entry offset | Record offset | Contents |
|---|---|---|
| `+09` | `+18` | Level |
| `+0A..+10` | `+19..+1F` | Unknown; probably AI |
| `+11..+1B` | `+20..+2A` | Stats |

`OppBump` runs only when `[C36C] < 3` (Mario Tour; Exhibition sets 3) and `[C88A] != 0`. It adds 3 to each stat, caps at 9, then runs the original `ld a,b / jp $4C58`.

## Tests (PyBoy, headless)

| Test | Result |
|---|---|
| Lv12 file, all stats raw 8, map position `1E 1B 07`: SELECT, SELECT, A | `C88A=1`, map position `00 00 00`, level and stats kept. Saved with valid checksums in both copies; after reload the menu shows `LV12 00:00`. |
| Plain A | Nothing changes |
| SELECT, Left, Right, SELECT, A | Nothing changes (the latch was reset) |
| Debug room 03 story match, Junior-S Rank 4 (ROM `01:40A9 = 03` in a test copy only), flag 0 | Opponent id `$23` = `02 01 01 00 01 00 01 00 01 01 01` (matches table entry `02:56CB`) |
| Same match, flag 1 | `05 04 04 03 04 03 04 03 04 04 04`. The player clone isn't bumped, `C88A` survives match setup, and the match runs. |
| Exhibition with an NG+ file present | `OppBump` sees `C36C=03` and skips |

Not tested: a full story playthrough, real hardware, Transfer Pak.

# v0.3

## New RAM
- `C88B` (tour block `+08B`, unreferenced, zero in fresh files): bit 0 = AI boost.
- Latch states: `CCA0` = `$A1`/`$A2`/`$A3` (cycles on each SELECT tap). `NewGamePlus` runs on `$A2` (AI off) or `$A3` (AI on). `Tramp02` moved to `00:00B0`.

## OppBump (bank 02)
- `cycles = min(C88A, 5)`.
- **Stats:** `+3*cycles`, capped at 9.
- **If `C88B` bit 0 is set:**
  - `DecField(+1B, step 6, floor 08)`
  - `DecField(+1C, step 5, floor 07)`
  - `DecField(+1D, step 3, floor 03)`
  - `IncField(+1E, step 0x40, cap FF)`
  - Each is applied `cycles` times. A value already at or beyond its bound is left alone.

## AI byte usage (match engine, bank 08)
- **Staging** (`07:5BF1-5C16`): record `+1B..+1F` → `DF79..DF7D`.
- `DF79`/`DF7A` + `rand&3` → `DF12` (`08:7D0A`, `08:7E84`, `08:7EB1`).
- `DF7B` → `DF59` (`08:7E90`).
- `rand` compared with `DF7C` (`08:7B14`).
- `DF7D` low nibble indexes a table at `08:7A9D` (`08:7A70`). Left unchanged.
- **Story table progression** (`+1B..+1E` by class level):

| Level | Values |
|---|---|
| 2 | `1B 12 0E 46` … `1F 1F 0E 28` |
| 3 | `16 12 0A A0` |
| 4 | `12 0C 0A AA` / `0F 0A 08 AA` |
| 5 | `0A 09 05 C8` … `08 07 03 FF` |

## EXP
- Reads record `+18` (→ `DF95`) and the `+19` word (→ `DF90`), plus `DF78` (set elsewhere). None are touched.
- Story match test, Junior-S Rank 4, opponent id `$23`:

| Cycle | AI | Stats | AI bytes | Level | EXP word |
|---|---|---|---|---|---|
| 0 | — | `02 01 01 00 …` | `1F 1F 0E 28` | 2 | `0080` |
| 1 | off | `05 04 04 03 …` | unchanged | 2 | `0080` |
| 2 | off | `08 07 07 06 …` | unchanged | 2 | `0080` |
| 3 | off | all 9 | unchanged | 2 | `0080` |
| 1 | on | all 9 by cycle 3 | `19 1A 0B 68` | 2 | `0080` |
| 2 | on | | `13 15 08 A8` | 2 | `0080` |
| 3 | on | | `0D 10 05 E8` | 2 | `0080` |
| 4 | on | | `08 0B 03 FF` | 2 | `0080` |
| 5+ | on | | `08 07 03 FF` | 2 | `0080` |

- Matches run normally at every setting.

## Self-playtest of v0.3 (2026-11-26, PyBoy, headless)
Setup: NG+ dorm save (Alex Lv12, partner Harry Lv11), warped with the debug Scene menu to the Junior Class Court (map 11), then a real junior-class ranking match against a student (opponent `Pam`). The NG+ count and AI flag were poked into `C88A`/`C88B` on the same save state, so every run plays the same match with the same scripted inputs (`tools/test/expmatch.py`).

How results were forced:
- **Loss:** keep the CPU side at 5 games / 40 and the player at 0 points (`C8E2..C8E5`), so the CPU's next point ends the match.
- **Win:** hook `08:5C14` (point award) and force the point-winner byte `C8EB` to `+1` (player side). The match is then played out point by point (~19k-22k frames) and ends normally.

Opponent record built at `CA80` (`02:4066` → our `OppBump` → `02:4C58`), and the AI block the match engine actually uses (WRAM bank 5 `DF79`):

| Cycle | AI | `CA9B..CA9E` (AI) | Stats `CAA0..` | Bank 5 `DF79` |
|---|---|---|---|---|
| 0 | — | `1F 1F 0E 28` | `02 01 01 00 01 00 01 00 01 01 01` | `1F 1F 0E 28` |
| 1 | off | `1F 1F 0E 28` | `05 04 04 03 04 03 04 03 04 04 04` | |
| 1 | on | `19 1A 0B 68` | same as above | |
| 3 | on | `0D 10 05 E8` | all `09` | |
| 5 | on | `08 07 03 FF` | all `09` | `08 07 03 FF` |
| 5 | off | `1F 1F 0E 28` | all `09` | |

Opponent level (`+18` = 2) and the `+19` word (`80 00`) never change.

EXP (orange "Calculating EXP Pts" screen, then written to record `+2C` of whoever you hand the points to):

| Cycle | AI | Loss | Win |
|---|---|---|---|
| 0 | — | 6 | 110 |
| 1 | off | 6 | 110 |
| 1 | on | 6 | 106 |
| 3 | off | 6 | 108 |
| 3 | on | 6 | 106 |
| 5 | off | — | 108 |
| 5 | on | 6 | 106 |

The small spread on wins (106-110) follows how the scripted match played out against a tougher opponent (the same inputs give different rallies), not the opponent's level or EXP fields, which are byte-identical in every run. Within about 4%, NG+ EXP matches NG.

Also checked: the stronger CPU wins forced-loss matches sooner (2470 vs 2620 frames to the EXP screen at cycles 3/5 with AI on), the EXP-sharing screen and "OK? Yes" return to the court normally, and `C88A`/`C88B` survive the match.

## In-game trigger tests (fake Lv12 save)

| Input | Result |
|---|---|
| SELECT ×1, then A | No reset |
| SELECT ×2, then A | Reset; `C88A=1`, `C88B=0` |
| SELECT ×3, then A | Reset; `C88A=1`, `C88B=1` |
| SELECT ×2, then A on an NG+ file | `C88A=2` |

All saves passed checksum checks.

## v0.4: EXP multiplier and arming chime

### Level curve
- Table at ROM `02:4E7A` (file `0x8E7A`): 3-byte LE cumulative EXP, entry n = total needed for level n+1. Lv1 0, Lv2 15, Lv13 777, Lv35 5276, Lv99 27669, entry 99 = `FFFFFF` sentinel. From Lv35 each level is +350.
- Character record `+2C..+2E` = total EXP (24-bit LE). The EXP-share screen (bank 1D, WRAM bank 6 `D16D`/`D17C`) writes it back at `1D:6873`.

### Payout paths into the share screen (farcall 1D:[4006] = `1D:682C` → `1D:68A3`)
| Site | What | Original | Patch |
|---|---|---|---|
| `1E:6695` | Match payout, hl = pool | `ld a,h / or l / jr z,$66A9` | `call ExpBoostMatch / nop` |
| `1E:6B40` | `1E:6AFD`: Transfer Pak (`C9B0`+`C9B2`, × avg-level tier from `1E:6C09`) + accumulators `C8B1`/`C8B3` | `ld a,h / or l / jp z,$6BFA` | `call ExpBoostAcc / nop / nop` |
| `1B:6438` | Transfer Pak receive screen | — | not patched |

`ExpBoostMatch`/`ExpBoostAcc` (`1E:7B60`/`7B68`): if hl = 0, drop the return address and jump to the original zero target; otherwise `BoostHL` (`1E:7B70`): skip if `C36C` >= 3 (Exhibition) or `C88C` < 9; else hl = min(FFFF, hl × `C88C` >> 3) via 8×16 shift-add into c:hl. Exits with a = h|l (nz).

Note `1E:6C09` is the game's own level multiplier for Transfer Pak EXP: average of `C918`/`C958` levels, <10 ×1, <20 ×1.5, <30 ×2, <40 ×2.5, <50 ×3, <60 ×3.5, else ×4. Match EXP from `1E:693E` also scales mildly with level (`DF95`); observed 110 at Lv12 vs 170 at Lv98 for the same win.

### Multiplier (`C88C`, tour block `+08C`)
Unreferenced in the ROM and zero in fresh files. Set by `CalcExpK` (`02:5FD6`) at the end of `NewGamePlus`, and by the converter (`exp_k()`):
```
E = player +2C (24-bit) + partner +2C   (working records C92C, C96C)
k = 8                       if E >= 55338 (2 x 27669)
k = 128                     if E == 0
k = clamp(ceil(10 * (55338 - E) / E), 8, 128)   otherwise
```
k is in eighths: 10/8 = 1.25 × (remaining / earned). Division is repeated 24-bit subtraction, at most 128 iterations. Files from v0.3 and earlier have `C88C` = 0 (x1) until their next NG+.

### Arming chime
- The joypad routine (`00:02EB`) runs in the VBlank handler (`00:2749` → `27B6`), so `JoyLatch` doesn't play sounds itself. `rst $08` + inline id is the game's sound call (`00:2FB3` → `3297`); ids ≥ `$50` are effects.
- Main menu loop: bank `3B`, `5626-5653`. It reads `FF91` into `CB0D`; bit 2 (SELECT) used to fall through to `jr $5626`. Cursor: `CB04` column, `CB05` row (row 1 = Mario Tour files 1-3).
- Patch at `3B:564D`: `call MenuSel / jr $5626 / nop x3`, replacing `bit 2,a / jr nz,$5653 / jr $5626 / jr $5626`. The A (`5655`) and B (`5696`) branches are untouched.
- `MenuSel` (`3B:7EC0`): if SELECT and `CB05` = 1, compare `CCA0` with `CCA1` (last state chimed). A2: `rst $08 $5F`. A3: `$5F`, 10 frames via `call $2631`, `$5F`. A1 coming from A3: `$62`. Then `CCA1` = `CCA0`. `JoyLatch`'s disarm path and `NewGamePlus` clear `CCA1`.
- `$5F` is the menu's own A sound (`3B:565A`), `$62` its B sound (`3B:5696`), `$5E` the cursor.

### Tests (v0.4)
- `CalcExpK` run directly (PyBoy, PC set to `02:5FD6`) on 42 EXP pairs: matches `exp_k()` in every case. `BoostHL` on 48 (pool, k) pairs including FFFF overflow: matches.
- Ranking match vs Pam (`tools/test/expmatch.py`, extra pokes as a 7th argument): k=8 win → pool 110; k=40 win → 550; k=40 loss → 30; k=128 at Lv98/99 → 2720. With both characters at MAX, holding A drains about 2 EXP/frame and the screen reaches "OK?" (no softlock).
- `NewGamePlus` called directly: E = 7019+6669, arm A2 → cycle 1, AI 0, k = 31 (×3.9); 3737+3471, A3 → AI 1, k = 67; 27669×2 → k = 8; 500+100 → k = 128; arm A1 → no reset.
- Andrew's save (`Mario_Tennis_USA.sav`, file 1: AJ Lv39 / 6956 EXP, partner MikelC Lv5 / 196 EXP): in-game SELECT ×2 + A → `C88A=1`, `C88C=68` (×8.5), dorm start. The converter gives the same k, and its output boots to the dorm with `LV39 00:00`.
- Chime: `rst $08` calls logged by hooking `0008` for 18 taps covering arm, double arm, wrap-around, disarm by D-pad and the top row; all as designed. The audio itself wasn't checked by ear.

## v0.5: EXP step per cycle
- `CalcExpK` removed; `C88C` is no longer written or read (v0.4 files may have a value there; it's ignored).
- `BoostHL` (`1E:7B70`): skip if `C36C` >= 3 or `C88A` = 0; else k = 8 + 2 × min(`C88A`, 12) eighths; hl = min(FFFF, hl × k >> 3). Tested on 45 (cycle, pool) pairs incl. overflow and Exhibition. Ranking match vs Pam: cycle 1 win 110 → 137; cycle 4 (AI on, 106) → 212; cycle 1 loss 6 → 7.
- Converter: prints `x(1 + 0.25 × cycle)`; writes no multiplier byte.

### Match EXP formula (1E:6600-66A9, 6851, 66D2)
- Performance: `1E:6851`. Bracket c = table `1E:695B` [0,1,2,3,4,4,5,5,6,6][level / 10] (level from `DF95`; doubles average both players via WRAM banks 5/7, `1E:6901`), capped at 6. Sum of counter × table[c]: `C8EC` × `67D7` [2,3,4,5,6,7,8]; `C8C0`/`C8D0` × `67DF` [1,2,4,8,12,16,20]; `C8C1`/`C8D1` × `67E7` [1,2,3,6,9,12,15]; `C8C2`/`C8D2` × `67EF` [1..7]; `C8C3`/`C8D3` and `C8C4`/`C8D4` × [1,2,3,3,4,4,5]. Skipped when `DF78` >= 4; the second half is skipped when `C8A6` = 9.
- Matchup factor: `1E:68DC` on `CA3C` (low nibble 3 → +1, high nibble 1 → +1): one hit ×1.5, both ×2.
- First-win bonus: `1E:66D2`, only if the `6CD1` flag check (`249F`) says not yet earned. Word table by `C8F6` (pointers at `66F7`): singles `6707` [0,70,80,90,100,0,120,150,200,250,0,300,0,0,0,0,350,400,450,500,0,0,800,800,800], doubles `6739` [0,0,120,150,200,0,0,250,300,350,0,0,0,500,0,0,0,600,700,800,0,0,1000,1000,1000], type 2 `676B` [50,100,200,…,300,400,500], indexed by `C8F7` (`6CF6` adds 2 past index $1A by event flag).

## v0.6: completion gate and Transfer Pak unlock

### Story completion
- Tour-file event flags `C9C0..C9DF` (block `+1C0`), MSB-first; flag n = byte n>>3, mask 0x80>>(n&7). Inline flag operand for `rst $30`(check)/`rst $28`(set)/`rst $20`(clear): `db (n&7)<<5, n>>3`; the same encoding in `de` for the `03:` global-flag routines.
- Andrew's 100% save (Marc Lv55 / Harry Lv40) vs his in-progress save (AJ Lv39 / MikelC Lv5). Only in the 100% save: 192-213 (Mario Challenge wins; checked in bank 15 at `50FC-52DA`), 217, 219, plus odd halves of 175/177/179. Neither has 218/220/221. 218/219 are tested by the EXP code (`1E:6D04`/`6D0C`) for the type-2 finals at index $1A+.
- Gate: `[C9DB] & $30` (flags 218/219). `NewGamePlus` checks it after the arm test; `MenuSel` → `FileCleared` (`3B:7F06`) reads it from SRAM: `0000`=$0A, `4000`=0, entry `A060 + 32n` (n = `CB04`), +0 used, +1 bank, +2 offset; byte at `A000 + off + $1DB`; then `4000`=0, `0000`=0. A2/A3 on an unfinished file play `$62`.
- Converter: refuses unless `--force`.
- Tests: Andrew's in-progress save → SELECT ×2/×3 play `$62`, A loads normally (cycle 0). 100% save → `$5F` / `$5F $5F`, A → cycle 1, AI 1, flags reset.

### Transfer Pak unlocks
- Global flags: SRAM `A040+` (bank 0), check `03:4D86` (jump-table index $1C), set `03:4DB6` (index $1E, also calls `03:4866` to refresh the header checksum), clear `03:4DE4` ($20).
- The Transfer Pak receive path (`03:56B5`: data into `D500`, stored as save block 11) sets global flags 62, 10, 11, 12, 13 (`de` = `07C0`, `0140`, `0160`, `0180`, `01A0`) when the received data is non-zero. A sample save with only Transfer Pak data has `A041` = `3C`, `A047` = `02`.
- Hook `3B:5617` (main-menu setup, was `call $5968`) → `TpUnlock` (`3B:7F60`): if flag 10 is clear, farcall set for the five flags, then `jp $5968`.
- Test: Andrew's save on the patched ROM → after the main menu, `A041` = `3E`, `A047` = `02`, checksums verify; Exhibition character select shows the extra characters (Yoshi, Wario visible on the first page) vs the base ROM's smaller roster. The bank-1 header mirror isn't touched by the set routine (same as the game's own receive path).

## v0.7: difficulty modes
- `C88B` bit 0 now means "max from cycle 1" (SELECT ×3, converter `--max on`). Old v0.3–v0.6 files with the AI boost on become max mode.
- `OppBump`: b = min(`C88A`, 2), or 2 if `C88B` bit 0. Stats `+20..+2A`: `TowardUp` to 9. AI `+1B/+1C/+1D`: `TowardDown` to `08/07/03`; `+1E`: `TowardUp` to `FF`. Step = ceil(d/2) at b = 1, d at b ≥ 2 (`AIStep`). Fields already past the cap are left alone.
- Test (junior-class opponent `$23`): cycle 0 `1F 1F 0E 28` / `02 01 01 00…`; cycle 1 stepped `13 13 08 94` / `06 05 05 05…`; cycle 2+ and max mode `08 07 03 FF` / all `09`. Ranking matches run at cycle 1 (win) and 2 (loss).

## v0.8: modes 0..3
- `C88B` = `ARM - ARM2`: 0 stepped, 1 max, 2 shape (vanilla AI), 3 max stats (vanilla AI). `ARM` runs `A1..A5`.
- Mode 2 (`OppBump.shape`), d = 9 - raw: cycle 1 adds (d+1)/3, cycle 2+ adds d/2. Record `+1B..+1E` untouched.
- `MenuSel` plays `ARM - A1` beeps 10 frames apart and polls `FF94`: SELECT restarts the chime, A drops to the menu's A handler (`3B:5655`).
- Patched ROM CRC32 `939A499E`, MD5 `9e1665372de3ecba24aa4c15a79232a9`. Tested: 1280 `OppBump` cases against the table at `02:52CF`; trigger at tap gaps 6-60 frames.

## v0.9: on-screen label
- Menu BG: map `9800`, LCDC `E7`, SCX/SCY 0. Font at `9000-97FF` bank 0, tile = ASCII. Text box = rows 15-17 (`02 03.. 04` / `05 text 06` / `07 08.. 09`), BG palette 0. Shadow map in WRAM bank 3: tiles `D000 + 32*row`, attributes `D400 + 32*row`.
- `00:0480`: queue a VBlank copy, `hl` = source, `de` = VRAM destination (bit 13 = VRAM bank 1), `c` = blocks of 16 bytes. Ten slots at `C0A0..C0E8`; the current ROM and WRAM banks (`FF95`/`FF96`) are stored with the request.

| Hook | Was | Now |
|---|---|---|
| `3B:5A05` (end of `3B:5968`, main menu redraw on setup and cursor moves) | `call $0480` (`hl=D1E0 de=99E0 c=4`) | `call LblMain` (`3B:7FA8`) |
| `3E:531C` (end of `3E:52B7`, Play Alone / Play Doubles redraw) | same | `call LblTour` (`3E:7810`) |

- `LblMain`/`LblTour` set `b` = 0/1 and jump to `TrampLbl` (`00:00C8`), which maps bank 2 and calls `DrawLabel` (`02:6220`, 551 bytes with helpers and strings).
- `DrawLabel`, `b` = 0: `CB05` must be 1; `FileInfo` reads slot `CB04` from SRAM (used flag, block `+08A`, `+08B`, `+1DB & $30`). `b` = 1: `C36C` < 3, then `C88A`/`C88B`.
- With a label: row 14 (`D1C0`) = border, `D5C0` x20 = palette 0, row 15 (`D1E0`) = `05` + 18 characters + `06`. Without: row 15 = plain border; row 14 is restored from `Stadium14` with attributes `09` x10, `29` x10, only if `D1C0` = `02`. Then two requests: `D5C0` to bank 1 `99C0`, 2 blocks; `D1C0` to `99C0`, 6 blocks.
- 18 columns: `NG+n`, `?` if pending, a space (dropped for a pending n >= 100), the mode name; `AI+`/`OG AI` right-aligned. `NG+255 SHAPE OG AI` is exactly 18.
- RAM: `CCA2` = latch value last drawn. `MenuSel` redraws whenever it differs from `CCA0`, and before the beeps.
- `JoyLatch`: new state `A6` (sixth tap, cancelled); from `A6` the next tap gives `A2`. `NewGamePlus` ignores `A6`.
- Patched ROM CRC32 `BE591AAA`, MD5 `751365ecf6ff39d45b548b79b96b23e1`.
- Tests: `tools/test/label.py` (labels for every tap, mode, cycle 9-255, three files, new file, exhibition; frame comparison with v0.8) and `tools/test/sounds.py` (every `rst $08` call with its frame, v0.8 vs v0.9). `OppBump` cases and trigger tests rerun, all pass. Not run on real hardware.
