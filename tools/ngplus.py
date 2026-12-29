#!/usr/bin/env python3
"""Mario Tennis (GBC, USA) New Game+ save converter, v0.1.

Restarts a Mario Tour file's story while keeping the player's and doubles
partner's builds: names, looks, handedness, level and all stats (both the
stored and the working copy of each character record), plus the file's
identity bytes that the game uses to tell files apart (Transfer Pak).

Everything else in the file (world state, event flags, play time, the
other characters' records and the file's extra 0x200-byte block) is
replaced with the state of a freshly created file for the same main
character (Alex or Nina). That fresh state is one the unmodified game can
reach on its own: create a file, switch off, load it again.

usage: ngplus.py IN.sav OUT.sav [--slot 1|2|3] [--mode M]
       ngplus.py IN.sav OUT.sav --slot N --set-mode M   (only switch the mode, no reset)
M: stepped (SELECT x2), max (x3), shape (x4, vanilla AI), maxstats (x5, vanilla AI)
"""
import argparse
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from mtsave import Save, record  # noqa: E402

VERSION = "0.9"

# Byte ranges inside the 0x300-byte main tour block that are carried over.
KEEP = [
    (0x000, 0x080),  # player + partner records (stored copy)
    (0x080, 0x084),  # 4-byte file ID, compared across files in 02:42D6
    (0x0BB, 0x0BE),  # second ID field read by the same routine
    (0x100, 0x180),  # player + partner records (working copy; +0x18 = level)
]
GENDER_OFF = 0x0B  # record byte: 0 = Alex, 1 = Nina
NGP_FLAG_OFF = 0x08A  # NG+ count (C88A); the ROM patch makes story opponents harder per cycle
NGP_AI_OFF = 0x08B    # C88B: index into MODES (bit 0 = max from cycle 1, bit 1 = vanilla AI)
MODES = ("stepped", "max", "shape", "maxstats")
CLEAR_OFF, CLEAR_MASK = 0x1DB, 0x30  # event flags 218/219 = Island Open won (singles/doubles)
EXP_STEP = 0.25      # ROM patch: NG+ EXP x(1 + 0.25 x cycle), capped at x4 (cycle 12)


def exp_mult(cycle):
    return 1 + EXP_STEP * min(cycle, 12) if cycle else 1.0


def builtin_template(gender):
    name = {0: "alex", 1: "nina"}.get(gender)
    if name is None:
        raise SystemExit("unknown main character type %d" % gender)
    p = os.path.join(HERE, "templates", "new_%s_main.bin" % name)
    return bytearray(open(p, "rb").read()), None


def convert(src, slot, tmpl_main, tmpl_extra, mode=0):
    if not src.tour_used(slot):
        raise SystemExit("slot %d has no Mario Tour file" % (slot + 1))
    m, x = src.tour_blocks(slot)
    old = bytes(src.block(m))
    new = bytearray(tmpl_main)
    for a, b in KEEP:
        new[a:b] = old[a:b]
    new[NGP_FLAG_OFF] = min(old[NGP_FLAG_OFF] + 1, 0xFF)  # NG+ count, read by the ROM patch
    new[NGP_AI_OFF] = mode
    src.set_block(m, new)
    if tmpl_extra is None:  # fresh files have no extra block yet
        src.set_block(x, bytearray(src.entry(x)["size"]), used=False)
        src.d[src.entry(x)["ptr"]] = 0
    else:
        src.set_block(x, bytearray(tmpl_extra))
    for i in (m, x):  # bank-1 backups mirror the live blocks
        bi = i + 0x1B
        src.set_block(bi, bytearray(src.block(i)), used=False)
        src.d[src.entry(bi)["ptr"]] = src.entry(i)["used"]
    src.fix()


def main():
    ap = argparse.ArgumentParser(description="Mario Tennis GBC New Game+ converter v" + VERSION)
    ap.add_argument("inp")
    ap.add_argument("out")
    ap.add_argument("--slot", type=int, default=1, choices=(1, 2, 3))
    ap.add_argument("--template", help="save with a freshly created file (default: built-in)")
    ap.add_argument("--template-slot", type=int, default=1, choices=(1, 2, 3))
    ap.add_argument("--mode", choices=MODES, default="stepped", help="difficulty, as SELECT x2..x5 in game")
    ap.add_argument("--force", action="store_true", help="convert even if the story isn't finished (Island Open not won)")
    ap.add_argument("--set-mode", choices=MODES, help="only switch the mode of an existing file; no reset")
    a = ap.parse_args()
    if os.path.abspath(a.inp) == os.path.abspath(a.out):
        sys.exit("refusing to overwrite the input save; pick another output name")
    s = Save.load(a.inp)
    bad = s.verify()
    if bad:
        sys.exit("input save fails its own checksums (%s); not touching it" % bad)
    slot = a.slot - 1
    if not s.tour_used(slot):
        sys.exit("slot %d has no Mario Tour file" % a.slot)
    if a.set_mode:
        m, _ = s.tour_blocks(slot)
        blk = bytearray(s.block(m))
        blk[NGP_AI_OFF] = MODES.index(a.set_mode)
        s.set_block(m, blk)
        s.set_block(m + 0x1B, bytearray(blk))
        s.fix()
        if s.verify():
            sys.exit("internal error, checksum mismatch")
        print("file %d: mode %s (NG+ cycle %d)" % (a.slot, a.set_mode, blk[NGP_FLAG_OFF]))
        s.save(a.out)
        return
    if not (s.block(2 * slot)[CLEAR_OFF] & CLEAR_MASK) and not a.force:
        sys.exit("file %d hasn't finished the story yet (Island Open not won); "
                 "New Game+ needs a completed file (use --force to convert anyway)" % a.slot)
    if a.template:
        t = Save.load(a.template)
        tm, tx = t.tour_blocks(a.template_slot - 1)
        tmain = t.block(tm)
        textra = t.block(tx) if t.entry(tx)["used"] else None
    else:
        tmain, textra = builtin_template(s.block(2 * slot)[GENDER_OFF])
    before = record(s.block(2 * slot), 0x100)
    convert(s, slot, tmain, textra, mode=MODES.index(a.mode))
    bad = s.verify()
    if bad:
        sys.exit("internal error, checksum mismatch after convert: %s" % bad)
    after = record(s.block(2 * slot), 0x100)
    assert before["raw"] == after["raw"]
    blk = s.block(2 * slot)
    print("NG+ v%s  file %d: %s Lv%d, partner %s Lv%d, NG+ cycle %d, mode %s, EXP x%.3g" % (
        VERSION, a.slot, after["name"], blk[0x118], record(blk, 0x140)["name"], blk[0x158],
        blk[NGP_FLAG_OFF], a.mode, exp_mult(blk[NGP_FLAG_OFF])))
    s.save(a.out)


if __name__ == "__main__":
    main()
