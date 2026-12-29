# Engineer-level notes

## Background
A Game Boy cartridge saves to battery-backed RAM on the cart ("SRAM"). The CPU sees it as an 8 KB window at addresses A000–BFFF. This cart has 32 KB of SRAM, so it's split into four 8 KB *banks*, and the game writes a register to pick which bank shows in the window. An emulator's `.sav` file is just those 32 KB, concatenated.

## How the save is organized
Camelot built a small filesystem into the save:
- **Header.** A magic string ("CAMELOTGBTENNIS") and a 16-bit checksum over the header and directory. If the magic or checksum is wrong, the game treats the save as corrupt.
- **Directory.** A table of 64 entries. Each entry describes one data block: which bank it's in, its offset and size, a "used" flag, and the block's own checksum. It works much like an inode table.
- **Redundancy.** Bank 1 holds a full mirror of the header and directory, plus backup copies of each block. On boot, the game checks bank 0 first and falls back to bank 1 if bank 0 is bad.

Each Mario Tour file is two blocks: a 0x300-byte main block and a 0x200-byte extra block.

During play, the main block is loaded byte-for-byte into work RAM at C800–CAFF. Saving copies it back. So the save format *is* the in-memory struct, which makes it easy to explore with a debugger.

## Main block contents
- Four 64-byte character records. Two hold the player and the doubles partner. The other two are copies of those, which the game uses as the "current" ones; the level byte lives in the current copy.
- World state: map position, play time and a 4-byte file ID. The game compares file IDs across save files to keep them unique, which likely matters for the N64 Transfer Pak link.
- Event flags: a bitfield, the same one the game's hidden debug menu edits.
- Records for other characters, such as rivals.

## Approach
- Disassembled the save code in ROM bank 3 to learn the header, directory and checksum rules.
- Drove the game headlessly in an emulator: created Alex and Nina files, reached the dorm save, and diffed SRAM between saves.
- Turned on the hidden debug menu (TCRF documents it) and toggled story flags. Watching which WRAM bit flipped located the flag array.
- Tested which byte the file menu reads as the level by changing it and checking the screen.

## Why v0.1 converts saves instead of patching the ROM
The converter doesn't need to know what every byte means. It keeps a short allow-list of fields (the character records and the file ID). Everything else comes from a genuinely fresh file, captured from the game itself. The result is always a state the original game can produce on its own: create a file, switch off, load it.

Patching the ROM (v0.2) means the same logic runs in Game Boy assembly behind a menu option. Doing it as a save tool first proves the field list is right before any code is written.

## Trade-offs and open questions
- Play time resets. That's a choice; it can be kept instead.
- It hasn't been checked against a real end-game save yet. The v0.3 playtest found where EXP lives (character record `+2C`), and it's inside the kept records, so EXP progress carries over.
- Opponents don't scale up yet. That's planned for v0.3.

## v0.2: patching the ROM
A Game Boy ROM is machine code and data at fixed addresses. To add behavior, we overwrite a few instructions at a chosen point (a *hook*) with a `call` into new code. That code lives in unused space in the ROM, does its extra work, then performs the instructions it replaced and returns. It's the same idea as monkey-patching a function, but at the machine-code level. The code is written in assembly with RGBDS and laid over the original ROM. The patch file (BPS/IPS) is just the byte difference.

**Banking.** This cartridge has 2 MB of ROM, but the CPU only sees 32 KB of it at a time: a fixed 16 KB "bank 0" plus a 16 KB window that can be switched to any other bank. New code has to sit in the same bank as the code calling it, or it needs a small trampoline in bank 0 that switches the window, calls the code, and switches back.

**Three hooks**
1. **Button latch.** The game's joypad routine (bank 0) now also remembers "SELECT was tapped twice." Any other button clears that. A latch is needed because the menu ignores A while SELECT is held, so a held-button combo isn't possible.
2. **File load** (bank 0x10). Right after the main menu loads a Mario Tour file into RAM, and before the game saves it again, the hook checks the latch. If it's armed, the hook overwrites everything except the two character records and the file ID with a fresh-file template, then increments the NG+ count. The game's own save then writes the result to the cartridge.
3. **Opponent setup** (bank 2). Opponents are built from a ROM table: one 29-byte entry per character, holding a level, some unknown parameters and 11 stats. After the game copies an entry into an opponent slot, the hook adds 3 to each stat (capped) if the current file is NG+ and a story match is being set up.

**How the NG+ flag spot was chosen.** The first candidate byte survived normal play, but the match engine clears it at the start of every match. That showed up by forcing a match in the debug room and watching the byte. The flag now lives in a byte that's never read or written directly and isn't in any cleared range.

**Trade-offs**
- No on-screen confirmation or sound. A text prompt would mean new menu code and new strings, while the double-tap is cheap and hard to trigger by accident.
- The +3 is fixed, not scaled to your level. That was your choice: it keeps the feel predictable.

## v0.3: scaling and the AI toggle
- **Per-cycle scaling.** The save keeps an NG+ counter. The opponent hook multiplies the boost by it, capped at 5 cycles, and clamps every value at the game's own maximum. So difficulty rises with each cycle until it plateaus at "max".
- **Finding the AI settings.** Before a match, the game copies a few bytes from each opponent's record into match variables. CPU decision code reads them later, together with a random number:
  - Three of them are added to a random 0–3 to give the CPU's reaction delay.
  - One is compared against a random number, so it works as a probability.
  - Across the story's opponent table, the delays shrink and the probability grows as the classes get harder. That's how the direction of "harder" was established.
- **The AI boost** moves each of those bytes a fixed step per cycle toward the hardest story opponent's values, and never past them.
- **Where the choice lives.** The AI choice is one byte in the save, set when New Game+ starts. Nothing else in the game reads it.
- **Picking stats-only or stats + AI in game.** The patch extends the existing SELECT-tap latch: two taps for stats only, three for stats + AI.

## v0.3 self-playtest
To check the harder opponents and the EXP in a real match, the test script plays a junior-class ranking match headlessly with the same button presses at every NG+ setting. To get a clean win or loss without skill, it nudges the score in RAM: for a loss it sets the CPU one point from victory; for a win it hooks the game's "award a point" function and always gives the point to the player (think of mocking one function in a test).

Results: the opponent's stats and AI values come out bumped exactly as designed, and the match engine's own copy of the AI values matches. EXP for a loss is identical (6) at every setting; for a win it's 106-110 against 110 in a normal game. The small difference comes from how the match played out, since the opponent's EXP-related fields are unchanged.

## v0.4: EXP scaling and the arming chime
**The problem.** The game's level curve is a lookup table of cumulative EXP per level (Lv99 = 27,669 total). Each level from 35 up costs 350 EXP. Match rewards come from the opponent's own data, not from your level, so in NG+ you replay low-paying early opponents with a high-level character. Andrew's target: both characters max by the end of NG+ cycle one.

**The approach: self-calibrating multiplier.** When NG+ starts, the patch adds up both characters' total EXP. That number is what the first story run paid. One more run of the same story will pay about the same, so the multiplier is roughly `(EXP still needed for both to reach 99) / (EXP earned the first time)`, plus 25% margin. It's computed once, in eighths (one byte in the save), and clamped to ×1..×16. Think of it as sizing a rate limit from one observed run instead of modeling every opponent's payout.

**Where it's applied.** The game hands match EXP to a "share between your two players" screen. Two routines feed that screen: one right after a match, and one that pays out accumulated EXP (training, Transfer Pak). Both are patched with a `call` that multiplies the pool before the screen opens. Exhibition isn't touched.

**Trade-offs.**
- The game itself pays a bit more per win at high levels (170 at Lv98 vs 110 at Lv12). With the 25% margin, players will usually hit max a little before the end of the run, not exactly at it.
- Transfer Pak EXP passes through the same payout routine, so it's boosted too.
- Bigger pools take longer to hand out; holding A drains about 2 EXP per frame.

**Arming chime.** The SELECT-tap latch is updated in the joypad routine, which runs inside the VBlank interrupt. Playing a sound from there could collide with the main program's own sound calls, so the chime is played from the main menu's loop instead. SELECT did nothing there before. The loop already reads the buttons each frame; a `call` in its SELECT branch looks at the latch and plays the menu's own "decide" or "back" sound. It only does this on the row of Mario Tour files.

**Tested headlessly:**
- The multiplier routine matches the converter's Python version on 42 inputs.
- The multiply matches on 48 pool/multiplier pairs.
- Real ranking matches: ×5 turned a 110 win into 550 and a 6 loss into 30.
- Both characters at Lv99 with a big pool: holding A drains it and the game moves on.
- Andrew's own save (AJ Lv39, MikelC Lv5): in-game SELECT ×2 + A gives cycle 1, ×8.5. The converter gives the same, and the converted file loads into the dorm.
- Chimes: the sound calls fire in the right order for every tap pattern, and stay silent off the tour-file row. Not checked by ear.

## v0.5: linear EXP step instead of a calibrated multiplier
**How the game pays EXP** (found while tuning): a match pays (a) a first-win bonus per match, paid only the first time you beat it: singles 70 to 800, doubles 120 to 1,000, tournaments 50 to 700; plus (b) performance points from in-match counters, each multiplied by a factor from your level bracket (0-9, 10-19, 20-29, 30-39, 40-59, 60-79, 80-99), 4 to 20 times larger in the top bracket than the bottom; plus (c) a ×1.5/×2 for some matchups. Opponent stats don't matter. So NG+ already pays more than the first run: the story flags reset, so every first-win bonus comes back, and you sit in a higher bracket.

**Why the change.** The v0.4 formula assumed you level both characters evenly. Andrew levels only his main, so it computed ×8.5, far too much. Andrew chose a simple linear step instead: ×(1 + 0.25 × cycle), capped at ×4 (cycle 12). It's computed from the NG+ count at payout time, so no extra save byte is needed and old NG+ files get it automatically.

## v0.6: completion check and Transfer Pak unlocks
**Finding "completed".** Each tour file has a 256-bit event-flag array. Andrew supplied a 100% save; diffing its flags against his in-progress file showed singles/doubles pairs (174/175, 176/177, 178/179 — the in-progress file had only the singles half), a block of 22 post-game Mario Challenge wins (192-213), and 218/219, which the game's own EXP code treats as the Island Open finals. The 100% file had 219; the in-progress file had neither. So "story finished" = flag 218 or 219.

**Checking it in two places.** When the file loads (the NG+ hook), the flags are already in RAM, so it's a one-byte test before resetting. On the main menu the file isn't loaded yet, so the chime code reads the flag byte straight from battery RAM: it switches the cartridge's save-RAM on, looks up the file's block in the save directory, reads one byte, and switches it off again. That lets the menu answer with the "back" sound before you commit.

**Transfer Pak content.** The game keeps global unlocks as another flag array in the save header. The code that receives data from the N64 sets five of those flags (four characters and a court). The patch makes the main menu set the same five flags through the game's own set-flag routine (which also refreshes the save checksum), once, the first time the menu opens.

## v0.7: stepped vs maxed
Andrew's spec: SELECT ×2 should reach full difficulty by the start of NG++; SELECT ×3 should be full difficulty at once. Both the 11 stats and the 4 AI bytes now use one rule: each field moves toward its cap by a fraction of the remaining distance — half (rounded up) at effective cycle 1, all of it at effective cycle 2 or more. Effective cycle = min(NG+ count, 2), or 2 straight away in the ×3 mode. Interpolating toward the cap, instead of adding a fixed amount, is what guarantees every opponent (weak or strong) lands exactly on max at NG++.

## v0.8: separating stats from AI
The mode byte is now two bits: bit 0 = max at once, bit 1 = leave the AI values alone. For "keep the shape" (mode 2), each skill moves part of its remaining distance to the cap (round(d/3), later d/2). This never clips and never reorders an opponent's skills. Plain multiplication was rejected: opponents who already have a 10 in one skill could not scale at all.

## v0.9: showing the mode on screen
**How the menu draws text.** The Game Boy screen is a grid of 8x8 tiles; a "tile map" says which tile goes in each cell, and a parallel attribute map says which palette. The menus keep the font loaded so that tile number = ASCII code, which makes writing text the same as writing a string into a 2D array. The game edits a copy of the map in work RAM (a back buffer) and queues a copy to video RAM during vertical blank, when video RAM is safe to write.

**What was added.** The text box is three rows: border, text, border. When there is something to say, the box grows one row upward: the top border moves to the row above (plain stadium background) and the freed row holds the label. No new graphics, palettes or video memory were needed. The game never redraws that upper row, so the patch also puts the stadium back when the label goes away.

**Where it runs.** Two `call`s to "queue the box for drawing" (main menu, and the Play Alone / Play Doubles screen) now go to one label routine. It is a pure function of state: cursor position, the SELECT latch, and the file's NG+ bytes. On the main menu no file is loaded yet, so it reads those bytes from battery RAM like the v0.6 completion check does. The menu loop also compares the latch with the value last drawn and redraws on any difference, which covers disarming with START, a button that causes no redraw by itself.

**Latch change.** The sixth tap used to return to the "one tap" state. It now has its own state ("cancelled") so the label can say so; the seventh tap still equals two taps.

**Checking for damage.** The old and new ROMs were run side by side with the same button presses, comparing every frame. On files without NG+ all frames and all of video RAM are identical. On an NG+ file nothing above the box differs, and frames without a label are identical.
