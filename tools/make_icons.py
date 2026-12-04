#!/usr/bin/env python3
"""Draws the Voice Notes launcher icons (pure standard library, no downloads).

A small cream microphone above three lines of text (voice becoming text) on
deep teal. Writes:
  - Android legacy, adaptive (foreground) and themed (monochrome) icons
  - iOS app icon set (flattened, no alpha channel)
  - the 512 px Google Play icon in docs/store/

Run from the project root:  python3 tools/make_icons.py
"""
import json
import math
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "android/app/src/main/res"
BG = (0x0E, 0x5A, 0x5E)    # deep teal
FG = (0xFF, 0xF3, 0xE0)    # warm cream


def png(path, w, h, rows, alpha):
    """rows: list of bytes, each w*(4 if alpha else 3) long."""
    path.parent.mkdir(parents=True, exist_ok=True)
    raw = b"".join(b"\x00" + r for r in rows)
    ctype = 6 if alpha else 2
    def chunk(tag, data):
        c = struct.pack(">I", len(data)) + tag + data
        return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    data = (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ctype, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9))
            + chunk(b"IEND", b""))
    path.write_bytes(data)


def seg(px, py, ax, ay, bx, by):
    """Distance from a point to the segment a-b."""
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - ax - t * dx, py - ay - t * dy)


def mic_shape(x, y):
    """Distance to a microphone drawn in its own unit space (centre 0.5)."""
    d = seg(x, y, 0.5, 0.375, 0.5, 0.455) - 0.095              # capsule
    cy, R, t = 0.46, 0.165, 0.032                              # U holder
    dx, dy = x - 0.5, y - cy
    if dy >= 0:
        d = min(d, abs(math.hypot(dx, dy) - R) - t / 2)
    else:
        d = min(d, math.hypot(abs(dx) - R, dy) - t / 2)
    d = min(d, seg(x, y, 0.5, 0.625, 0.5, 0.715) - t / 2)      # stem
    d = min(d, seg(x, y, 0.42, 0.715, 0.58, 0.715) - t / 2)    # base
    return d


MIC_SCALE, MIC_CY = 0.55, 0.35      # a small mic, high on the canvas
LINES = [(0.56, 0.48), (0.645, 0.40), (0.73, 0.26)]   # (y, length), centred
LINE_T = 0.045


def symbol_distance(x, y, s):
    """Signed distance (unit canvas) to the whole symbol, scaled by s about the
    centre. Negative inside."""
    x = 0.5 + (x - 0.5) / s
    y = 0.5 + (y - 0.5) / s
    # microphone, shrunk and moved up
    d = mic_shape(0.5 + (x - 0.5) / MIC_SCALE,
                  0.505 + (y - MIC_CY) / MIC_SCALE) * MIC_SCALE
    for ly, length in LINES:
        d = min(d, seg(x, y, 0.5 - length / 2, ly, 0.5 + length / 2, ly)
                - LINE_T / 2)
    return d * s


def cover(d, size):
    return max(0.0, min(1.0, 0.5 - d * size))


def rounded_square_distance(x, y, radius):
    qx, qy = abs(x - 0.5) - (0.5 - radius), abs(y - 0.5) - (0.5 - radius)
    return math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - radius


def render(size, kind, scale):
    """kind: 'legacy' | 'foreground' | 'mono' | 'flat'"""
    rows = []
    alpha = kind != "flat"
    for j in range(size):
        y = (j + 0.5) / size
        row = bytearray()
        for i in range(size):
            x = (i + 0.5) / size
            m = cover(symbol_distance(x, y, scale), size)
            if kind == "foreground":
                row += bytes((*FG, round(255 * m)))
            elif kind == "mono":
                row += bytes((0, 0, 0, round(255 * m)))
            elif kind == "legacy":
                a = cover(rounded_square_distance(x, y, 0.22), size)
                c = [BG[k] * (1 - m) + FG[k] * m for k in range(3)]
                row += bytes((*[round(v) for v in c], round(255 * a)))
            else:  # flat, full bleed, no alpha (iOS, Play)
                c = [BG[k] * (1 - m) + FG[k] * m for k in range(3)]
                row += bytes(round(v) for v in c)
        rows.append(bytes(row))
    return rows


def write(path, size, kind, scale):
    png(path, size, size, render(size, kind, scale), kind != "flat")
    print("wrote", path.relative_to(ROOT), f"{size}px")


def main():
    for name, d in [("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2),
                    ("xxhdpi", 3), ("xxxhdpi", 4)]:
        folder = RES / f"mipmap-{name}"
        write(folder / "ic_launcher.png", round(48 * d), "legacy", 1.2)
        write(folder / "ic_launcher_foreground.png", round(108 * d), "foreground", 1.1)
        write(folder / "ic_launcher_monochrome.png", round(108 * d), "mono", 1.1)

    (RES / "mipmap-anydpi-v26").mkdir(parents=True, exist_ok=True)
    (RES / "mipmap-anydpi-v26/ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>\n'
        '</adaptive-icon>\n')
    (RES / "values/ic_launcher_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        f'    <color name="ic_launcher_background">#{BG[0]:02X}{BG[1]:02X}{BG[2]:02X}</color>\n'
        '</resources>\n')

    ios = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    contents = json.loads((ios / "Contents.json").read_text())
    done = set()
    for img in contents["images"]:
        px = round(float(img["size"].split("x")[0]) * int(img["scale"][0]))
        if img["filename"] not in done:
            write(ios / img["filename"], px, "flat", 1.15)
            done.add(img["filename"])

    write(ROOT / "docs/store/ic_launcher_512.png", 512, "flat", 1.15)


if __name__ == "__main__":
    main()
