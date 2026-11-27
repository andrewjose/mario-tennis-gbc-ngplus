#!/usr/bin/env python3
"""Make IPS and BPS patches (no dependencies) and verify them by applying.

usage: mkpatch.py SOURCE TARGET OUT_BASENAME
"""
import sys
import zlib


def ips(src, dst):
    assert len(src) == len(dst) and len(dst) < 0x1000000
    out = bytearray(b"PATCH")
    i, n = 0, len(dst)
    while i < n:
        if src[i] == dst[i]:
            i += 1
            continue
        j = i
        while j < n and src[j] != dst[j] and j - i < 0xFFFF:
            j += 1
        if i == 0x454F46:  # offset would read as "EOF"
            i -= 1
        out += i.to_bytes(3, "big") + (j - i).to_bytes(2, "big") + dst[i:j]
        i = j
    return bytes(out + b"EOF")


def apply_ips(src, p):
    assert p[:5] == b"PATCH"
    d = bytearray(src)
    k = 5
    while p[k:k + 3] != b"EOF":
        off = int.from_bytes(p[k:k + 3], "big")
        ln = int.from_bytes(p[k + 3:k + 5], "big")
        k += 5
        if ln == 0:
            rl = int.from_bytes(p[k:k + 2], "big")
            d[off:off + rl] = bytes([p[k + 2]]) * rl
            k += 3
        else:
            d[off:off + ln] = p[k:k + ln]
            k += ln
    return bytes(d)


def vlq(x):
    out = bytearray()
    while True:
        b = x & 0x7F
        x >>= 7
        if x == 0:
            out.append(0x80 | b)
            return out
        out.append(b)
        x -= 1


def bps(src, dst):
    out = bytearray(b"BPS1") + vlq(len(src)) + vlq(len(dst)) + vlq(0)
    i, n = 0, len(dst)
    while i < n:
        j = i
        if i < len(src) and src[i] == dst[i]:
            while j < n and j < len(src) and src[j] == dst[j]:
                j += 1
            out += vlq(((j - i - 1) << 2) | 0)          # SourceRead
        else:
            while j < n and not (j < len(src) and src[j] == dst[j]):
                j += 1
            out += vlq(((j - i - 1) << 2) | 1) + dst[i:j]  # TargetRead
        i = j
    out += zlib.crc32(src).to_bytes(4, "little") + zlib.crc32(dst).to_bytes(4, "little")
    out += zlib.crc32(out).to_bytes(4, "little")
    return bytes(out)


def apply_bps(src, p):
    assert p[:4] == b"BPS1"
    k = 4

    def rd():
        nonlocal k
        data, shift = 0, 1
        while True:
            x = p[k]
            k += 1
            data += (x & 0x7F) * shift
            if x & 0x80:
                return data
            shift <<= 7
            data += shift
    ss, ts, ms = rd(), rd(), rd()
    k += ms
    assert ss == len(src) and zlib.crc32(src) == int.from_bytes(p[-12:-8], "little")
    out = bytearray()
    so = to = 0
    while k < len(p) - 12:
        d = rd()
        cmd, ln = d & 3, (d >> 2) + 1
        if cmd == 0:
            out += src[len(out):len(out) + ln]
        elif cmd == 1:
            out += p[k:k + ln]
            k += ln
        elif cmd == 2:
            d2 = rd()
            so += (-1 if d2 & 1 else 1) * (d2 >> 1)
            out += src[so:so + ln]
            so += ln
        else:
            d2 = rd()
            to += (-1 if d2 & 1 else 1) * (d2 >> 1)
            for _ in range(ln):
                out.append(out[to])
                to += 1
    assert len(out) == ts and zlib.crc32(bytes(out)) == int.from_bytes(p[-8:-4], "little")
    assert zlib.crc32(p[:-4]) == int.from_bytes(p[-4:], "little")
    return bytes(out)


def main():
    s = open(sys.argv[1], "rb").read()
    t = open(sys.argv[2], "rb").read()
    base = sys.argv[3]
    pi, pb = ips(s, t), bps(s, t)
    assert apply_ips(s, pi) == t, "IPS round trip failed"
    assert apply_bps(s, pb) == t, "BPS round trip failed"
    open(base + ".ips", "wb").write(pi)
    open(base + ".bps", "wb").write(pb)
    print("IPS %d bytes, BPS %d bytes, both verified" % (len(pi), len(pb)))


if __name__ == "__main__":
    main()
