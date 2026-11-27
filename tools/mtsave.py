"""Mario Tennis (GBC, USA) save-file helpers.

SRAM: 32 KiB, 4 banks of 8 KiB (MBC5). Bank 0 is the live copy; bank 1
holds a full mirror of bank 0 A000-A7FF plus backup data blocks.

Bank 0 header (A000-A05F):
  A020  "CAMELOTGBTENNIS\\0" magic
  A030  u16 LE checksum = sum(bytes A038..A76F) & 0xFFFF
Block directory at A060, 16 bytes per entry (64 entries, A060-A45F):
  +0 used flag  +1 SRAM bank  +2 u16 offset from A000  +4 u16 size
  +6 u16 checksum (byte sum of the block)  +8,+9 tag
Mario Tour file n (0-2): main block 2n (0x300 bytes), extra block 2n+1
(0x200); backups are entries 0x1B+2n and 0x1C+2n in bank 1.
"""
import struct

MAGIC = b"CAMELOTGBTENNIS\x00"
SRAM_SIZE = 0x8000


def _o(bank, addr):
    return bank * 0x2000 + (addr - 0xA000)


class Save:
    def __init__(self, data):
        if len(data) < SRAM_SIZE:
            data = data + bytes(SRAM_SIZE - len(data))
        self.d = bytearray(data[:SRAM_SIZE])
        self.tail = bytes(data[SRAM_SIZE:])  # emulator RTC footer etc.
        if self.d[_o(0, 0xA020):_o(0, 0xA030)] != MAGIC:
            raise ValueError("not a Mario Tennis GBC save (magic missing)")

    @classmethod
    def load(cls, path):
        return cls(open(path, "rb").read())

    def save(self, path):
        open(path, "wb").write(bytes(self.d) + self.tail)

    def entry(self, i):
        e = _o(0, 0xA060 + i * 16)
        used, bank, off, size, csum = struct.unpack_from("<BBHHH", self.d, e)
        return dict(idx=i, ptr=e, used=used, bank=bank,
                    addr=0xA000 + off, size=size, csum=csum)

    def block(self, i):
        e = self.entry(i)
        s = _o(e["bank"], e["addr"])
        return self.d[s:s + e["size"]]

    def set_block(self, i, data, used=True):
        e = self.entry(i)
        assert len(data) == e["size"]
        s = _o(e["bank"], e["addr"])
        self.d[s:s + e["size"]] = data
        if used:
            self.d[e["ptr"]] = 1

    def fix(self):
        """Recompute every used block checksum, the header checksum, and
        refresh the bank 1 mirror of A000-A7FF (what the game does)."""
        for i in range(64):
            e = self.entry(i)
            if e["used"]:
                s = _o(e["bank"], e["addr"])
                c = sum(self.d[s:s + e["size"]]) & 0xFFFF
                struct.pack_into("<H", self.d, e["ptr"] + 6, c)
        c = sum(self.d[_o(0, 0xA038):_o(0, 0xA770)]) & 0xFFFF
        struct.pack_into("<H", self.d, _o(0, 0xA030), c)
        self.d[_o(1, 0xA000):_o(1, 0xA800)] = self.d[_o(0, 0xA000):_o(0, 0xA800)]

    def verify(self):
        bad = []
        c = sum(self.d[_o(0, 0xA038):_o(0, 0xA770)]) & 0xFFFF
        if c != struct.unpack_from("<H", self.d, _o(0, 0xA030))[0]:
            bad.append("header")
        for i in range(64):
            e = self.entry(i)
            if e["used"] and (sum(self.block(i)) & 0xFFFF) != e["csum"]:
                bad.append("block %02X" % i)
        return bad

    # --- Mario Tour file helpers -------------------------------------
    def tour_blocks(self, n):
        return 2 * n, 2 * n + 1

    def tour_used(self, n):
        return bool(self.entry(2 * n)["used"])


# Character record (0x40 bytes). Player at +0x000, partner at +0x040 of the
# main tour block; working copies at +0x100/+0x140.
STAT_NAMES = ["Top", "Slice", "Serve", "Stroke", "Volley", "Angle",
              "Placement", "Speed", "Dash", "Reaction", "Stop"]


def record(block, off):
    r = block[off:off + 0x40]
    return dict(name=bytes(r[:0x0B]).split(b"\0")[0].decode("ascii", "replace"),
                stats={n: r[0x20 + i] + 1 for i, n in enumerate(STAT_NAMES)},
                raw=bytes(r))
