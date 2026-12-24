"""Reads a FIT file of the game with a reader of its own and compares it with the CSV: test_fit.py RIDE.fit RIDE.csv"""
import struct, sys

TYPES = {0x00: "B", 0x02: "B", 0x83: "h", 0x84: "H", 0x85: "i", 0x86: "I", 0x8C: "I"}


def crc16(data):                    # the ordinary CRC-16, bit by bit; FIT's table is the same thing
    c = 0
    for b in data:
        c ^= b
        for _ in range(8): c = c >> 1 ^ (0xA001 if c & 1 else 0)
    return c


def read(b):
    size = struct.unpack("<I", b[4:8])[0]
    assert b[0] == 14 and b[8:12] == b".FIT" and len(b) == size + 16, "head or length"
    assert struct.unpack("<H", b[12:14])[0] == crc16(b[:12]) and crc16(b[:-2]) == struct.unpack("<H", b[-2:])[0], "checksum"
    at, kinds, out = 14, {}, []
    while at < 14 + size:
        h = b[at]; at += 1
        if h & 0x40:
            number, n = struct.unpack("<HB", b[at + 2:at + 5]); at += 5
            kinds[h & 15] = number, [tuple(b[at + 3 * i:at + 3 * i + 3]) for i in range(n)]; at += 3 * n
        else:
            number, fields = kinds[h & 15]; row = {}
            for f, long, base in fields:
                assert struct.calcsize(TYPES[base]) == long
                row[f] = struct.unpack("<" + TYPES[base], b[at:at + long])[0]; at += long
            out.append((number, row))
    return out


rows = [l.split(",") for l in open(sys.argv[2]).read().split("\n")[1:] if l]
got = read(open(sys.argv[1], "rb").read())
points = [r for n, r in got if n == 20]; session = next(r for n, r in got if n == 18)
ok = len(points) == len(rows) and [n for n, _ in got if n != 20] == [0, 21, 21, 19, 18, 34]
for p, r in zip(points, rows):
    ok &= abs(p[5] / 100 - float(r[1])) < .1 and p[7] == int(r[2]) and abs(p[6] * 3.6e-3 - float(r[5])) < .02
    ok &= abs(p[0] * 180 / 2 ** 31 - float(r[8])) < 2e-6 and abs(p[1] * 180 / 2 ** 31 - float(r[9])) < 2e-6 and abs(p[2] / 5 - 500 - float(r[7])) < .3 and abs(p[9] / 100 - float(r[6])) < .02
ok &= abs(session[9] / 100 - float(rows[-1][1])) < 1 and session[5] == 2 and session[6] == 58
print(("ok    " if ok else "FAIL  ") + "FIT file agrees with the CSV: %d points, %.2f km, %d W, %d m up" % (len(points), session[9] / 1e5, session[20], session[22]))
sys.exit(not ok)
