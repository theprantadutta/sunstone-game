"""App Store product page creatives: the header (21:9) and the search-result
images (16:9 and 3:2), from clean landscape renders of the game.

Raw renders live in store/raw-ios/creative/ (made with tools/appstore_capture:
SUNSTONE_NOUI=1 hides the HUD and SUNSTONE_FOV holds the vertical field of view,
so a landscape frame shows the whole scene; see that README).
Header: the dawn shot, with no text, since App Store Connect places the app
name over it. Search images: the leap shot, with the "Carry the sun" caption
from store/captions.json.

    python3 tools/make_appstore_creative.py
writes store/appstore/creative/Sunstone-*.png.
"""
import json
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "store", "raw-ios", "creative")
OUT = os.path.join(ROOT, "store", "appstore", "creative")
FONTS = os.path.join(ROOT, "assets", "fonts")
IVORY = (242, 230, 208)
LIGHT_OCHRE = (235, 203, 147)
PLUM = (32, 22, 55)

# (output name, raw file, size, caption?)
ASSETS = [
    ("Sunstone-header-21x9-3840x1646", "header-21x9.jpg", (3840, 1646), False),
    ("Sunstone-search-16x9-5244x2950", "search-16x9.jpg", (5244, 2950), True),
    ("Sunstone-search-3x2-3840x2560", "search-3x2.jpg", (3840, 2560), True),
]


def caption(img, title, line):
    w, h = img.size
    tsize = int(h * 0.085)
    lsize = int(h * 0.036)
    tfont = ImageFont.truetype(os.path.join(FONTS, "DelaGothicOne-Regular.ttf"), tsize)
    lfont = ImageFont.truetype(os.path.join(FONTS, "Nunito-Variable.ttf"), lsize)
    try:
        lfont.set_variation_by_axes([900])
    except Exception:
        pass
    ty = int(h * 0.07)
    ly = ty + int(tsize * 1.25)
    # A soft plum glow behind the words keeps them readable over any sky.
    glow = Image.new("L", img.size, 0)
    gd = ImageDraw.Draw(glow)
    for text, font, y in ((title, tfont, ty), (line, lfont, ly)):
        gd.text((w // 2, y), text, font=font, anchor="mt", fill=150,
                stroke_width=int(font.size * 0.35), stroke_fill=150)
    glow = glow.filter(ImageFilter.GaussianBlur(h * 0.02))
    img.paste(Image.new("RGB", img.size, PLUM), (0, 0), glow)
    d = ImageDraw.Draw(img)
    d.text((w // 2, ty), title, font=tfont, anchor="mt", fill=IVORY,
           stroke_width=max(2, int(tsize * 0.06)), stroke_fill=PLUM)
    d.text((w // 2, ly), line, font=lfont, anchor="mt", fill=LIGHT_OCHRE,
           stroke_width=max(2, int(lsize * 0.09)), stroke_fill=PLUM)


def main():
    caps = json.load(open(os.path.join(ROOT, "store", "captions.json"), encoding="utf-8"))
    order = caps["_order"]
    title, line = caps["en-US"]["shots"][order.index("01_title")]
    os.makedirs(OUT, exist_ok=True)
    for name, raw, size, with_caption in ASSETS:
        img = Image.open(os.path.join(RAW, raw)).convert("RGB")
        if img.size != size:
            img = img.resize(size, Image.LANCZOS)
        if with_caption:
            caption(img, title, line)
        img.save(os.path.join(OUT, name + ".png"), optimize=True)
        print("wrote", name, size)


if __name__ == "__main__":
    main()
