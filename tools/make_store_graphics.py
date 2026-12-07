"""Builds the Play Store graphics from the rendered app screens.

Usage (needs Pillow, e.g. in a venv, and Flutter's bundled Roboto fonts):
  1. SCREENSHOTS=1 flutter test test/tools/ui_screenshots_test.dart --timeout 120s
     renders docs/design/actual/*.png from the real widgets with sample data.
  2. python3 tools/make_store_graphics.py docs/design/actual docs/store
Edit FONTS below if Flutter is not installed at that path.

Inputs : docs/design/actual/*.png  (rendered from the real widgets, sample data)
Outputs: docs/store/feature-graphic-1024x500.png
         docs/store/screenshots/phone-1..6.png  (1080x2100, aspect 1.94 < 2:1)
         and a check of docs/store/ic_launcher_512.png

Play rules used: feature graphic 1024x500 PNG/JPEG no alpha; phone screenshots
PNG/JPEG no alpha, each side 320..3840 px, longest side at most 2x the shortest.
"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

SRC = Path(sys.argv[1])          # .../docs/design/actual
OUT = Path(sys.argv[2])          # .../docs/store
FONTS = Path.home() / "fvm/versions/3.47.6/bin/cache/artifacts/material_fonts"
BOLD = str(FONTS / "Roboto-Bold.ttf")
REG = str(FONTS / "Roboto-Regular.ttf")

TEAL = (14, 90, 94)        # #0E5A5E, the icon background
CREAM = (255, 243, 224)    # #FFF3E0, the icon foreground


def rounded(img, radius):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, *img.size), radius, fill=255)
    out = Image.new("RGBA", img.size)
    out.paste(img.convert("RGBA"), (0, 0), mask)
    return out


def shadow(canvas, box, radius, blur_steps=14):
    """A soft dark shadow under a rounded box (cheap, no blur filter needed)."""
    x0, y0, x1, y1 = box
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for i in range(blur_steps, 0, -1):
        a = int(46 * (1 - i / (blur_steps + 1)) ** 2)
        d.rounded_rectangle((x0 - i, y0 - i + 10, x1 + i, y1 + i + 10),
                            radius + i, fill=(0, 0, 0, a))
    canvas.alpha_composite(layer)


def wrap(draw, text, font, max_w):
    words, lines, cur = text.split(), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if draw.textlength(t, font=font) <= max_w:
            cur = t
        else:
            lines.append(cur)
            cur = w
    lines.append(cur)
    return lines


def screenshot_card(name, caption, dest):
    W, H = 1080, 2100
    canvas = Image.new("RGBA", (W, H), TEAL + (255,))
    d = ImageDraw.Draw(canvas)
    font = ImageFont.truetype(BOLD, 74)
    lines = wrap(d, caption, font, W - 2 * 72)
    y = 92
    for line in lines:
        d.text((72, y), line, font=font, fill=CREAM)
        y += 92
    shot = Image.open(SRC / f"{name}.png").convert("RGB")
    sw, sh = shot.size                      # 780 x 1688 at 1:1, no upscaling
    x, top = (W - sw) // 2, 356
    box = (x, top, x + sw, top + sh)
    shadow(canvas, box, 44)
    canvas.alpha_composite(rounded(shot, 44), (x, top))
    canvas.convert("RGB").save(dest, optimize=True)


def feature_graphic(dest):
    W, H = 1024, 500
    canvas = Image.new("RGBA", (W, H), TEAL + (255,))
    d = ImageDraw.Draw(canvas)
    icon = Image.open(OUT / "ic_launcher_512.png").convert("RGBA").resize((168, 168))
    canvas.alpha_composite(rounded(icon, 40), (56, 64))
    d.text((60, 246), "Voice Notes", font=ImageFont.truetype(BOLD, 84), fill=CREAM)
    tag = ImageFont.truetype(REG, 34)
    y = 362
    for line in wrap(d, "Speak. Get text, a summary and tasks, on your phone.", tag, 500):
        d.text((62, y), line, font=tag, fill=CREAM)
        y += 46
    # one phone screen, cut off by the bottom edge, on the right
    shot = Image.open(SRC / "note-full-light.png").convert("RGB")
    w = 340
    shot = shot.resize((w, int(shot.height * w / shot.width)), Image.LANCZOS)
    x, top = 640, 64
    shadow(canvas, (x, top, x + w, H + 400), 36)
    canvas.alpha_composite(rounded(shot, 36), (x, top))
    canvas.convert("RGB").save(dest, optimize=True)


def check_icon(path):
    im = Image.open(path)
    print("icon", path.name, im.size, im.mode, f"{path.stat().st_size} bytes")
    assert im.size == (512, 512)


if __name__ == "__main__":
    (OUT / "screenshots").mkdir(parents=True, exist_ok=True)
    check_icon(OUT / "ic_launcher_512.png")
    feature_graphic(OUT / "feature-graphic-1024x500.png")
    cards = [
        ("notes-recording-light", "Speak a note. It turns into text."),
        ("note-full-light", "Text, a summary and a task list for every note"),
        ("notes-store-light", "Search across all your notes"),
        ("share-sheet-light", "Copy or share. You choose what to include."),
        ("first-run-1-welcome-light", "Private by design. No account, no ads."),
        ("notes-store-dark", "Light and dark themes"),
    ]
    for i, (name, caption) in enumerate(cards, 1):
        dest = OUT / "screenshots" / f"phone-{i}.png"
        screenshot_card(name, caption, dest)
        im = Image.open(dest)
        print(dest.name, im.size, im.mode, f"{dest.stat().st_size // 1024} KB")
    f = Image.open(OUT / "feature-graphic-1024x500.png")
    print("feature", f.size, f.mode, f"{(OUT / 'feature-graphic-1024x500.png').stat().st_size // 1024} KB")
