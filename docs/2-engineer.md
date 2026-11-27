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
- It hasn't been checked against a real end-game save yet. That's the main remaining risk: EXP or unlocks could live outside the kept fields.
- Opponents don't scale up yet. That's planned for v0.3.
