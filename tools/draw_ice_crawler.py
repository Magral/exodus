"""Bake the compact crawler atlas sprite; no asset-runtime or Python dependency."""
import math
import struct
import zlib
from pathlib import Path


SIZE = 64
ROOT = Path(__file__).resolve().parents[1]


def ellipse(x, y, cx, cy, rx, ry):
    return ((x - cx) / rx)**2 + ((y - cy) / ry)**2


def segment(x, y, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(x - ax - t * dx, y - ay - t * dy)


def pixel(x, y):
    rgb = None
    for i in range(5):
        cx = 18 + i * 6
        if segment(x, y, cx, 38, cx + 3, 49 - abs(2 - i) * 2) < 1.7:
            rgb = 39, 68, 61
        if segment(x, y, cx + 3, 47 - abs(2 - i) * 2, cx + 8, 48 - abs(2 - i) * 2) < 1.4:
            rgb = 53, 86, 74
    if ellipse(x, y, 31, 36, 24, 11) < 1:
        rgb = 27, 48, 47
    # Shell is a row of curved plates, lower than the warden's ice spines.
    for i, (cx, rx, ry) in enumerate(((15, 8, 9), (23, 9, 12), (31, 9, 13),
                                      (39, 9, 12), (47, 8, 9))):
        q = ellipse(x, y, cx, 32, rx, ry)
        if q < 1:
            raised = math.sqrt(1 - q)
            upper = (32 - y) / ry
            mottling = int(x * 13 + y * 7 + int(x) * int(y)) % 9 - 4
            light = int(50 * raised + 26 * upper) + mottling
            rgb = 48 + light + 2 * i, 84 + light, 70 + int(light * .68)
    if ellipse(x, y, 52, 36, 7, 7) < 1:
        rgb = 49, 93, 73
    if ellipse(x, y, 54, 34, 1.5, 1.1) < 1:
        rgb = 152, 187, 131
    if (segment(x, y, 54, 30, 59, 24) < .75
            or segment(x, y, 56, 32, 63, 28) < .75):
        rgb = 97, 133, 111
    return rgb


def bake():
    rows = bytearray()
    for y in range(SIZE):
        rows.append(0)
        for x in range(SIZE):
            hits = [rgb for dy in (.25, .75) for dx in (.25, .75)
                    if (rgb := pixel(x + dx, y + dy))]
            n = len(hits)
            rows.extend([sum(c)//n for c in zip(*hits)] + [255*n//4] if n else (0, 0, 0, 0))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))


if __name__ == "__main__":
    (ROOT / "assets/fauna/ice_crawler.png").write_bytes(bake())
