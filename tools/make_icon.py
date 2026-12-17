"""Generate launcher and store icons from the same sun as the boot splash.

Run python tools/make_icon.py from the project root. The square compositions
have room for three stepped wings on each side. Only make_splash.py writes
the wingless launch artwork.
"""
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw, ImageOps

from make_splash import WING_RADIUS, draw

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/icon"


def sky(n):
    """Title sky, from the purple zenith through rose to a warm horizon."""
    result = Image.new("RGB", (n, n))
    painter = ImageDraw.Draw(result)
    stops = [(0, "#25204A"), (0.32, "#66376C"), (0.72, "#C4605C"), (1, "#EDA066")]
    for (start, first), (end, last) in zip(stops, stops[1:]):
        rows = range(round(start * n), round(end * n))
        a, b = ImageColor.getrgb(first), ImageColor.getrgb(last)
        for i, y in enumerate(rows):
            t = i / (len(rows) - 1)
            painter.line((0, y, n, y), tuple(round(x + (z - x) * t) for x, z in zip(a, b)))
    return result


def emblem(n, fraction):
    # Fit the farthest corner of the upper wings inside the circular mask.
    # Allow for the resampling filter on the transparent edges.
    radius = (n * fraction / 2 - 2.5) * 58 / WING_RADIUS
    return draw(n, radius, wings=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    mark = emblem(1024, 0.94)
    icon = sky(1024)
    icon.paste(mark, mask=mark)
    icon.save(OUT / "icon.png")
    icon.resize((192, 192), Image.Resampling.LANCZOS).save(OUT / "icon_192.png")
    play = icon.resize((512, 512), Image.Resampling.LANCZOS)
    play.convert("RGBA").save(ROOT / "store/icon-512.png", optimize=True)

    emblem(432, 0.66).save(OUT / "adaptive_foreground.png")
    sky(432).save(OUT / "adaptive_background.png")

    # iOS supplies the background and applies the user's tint to the grey mark.
    mark.save(OUT / "icon_dark.png")
    tinted = ImageOps.grayscale(mark).convert("RGBA")
    tinted.putalpha(mark.getchannel("A"))
    tinted.save(OUT / "icon_tinted.png")


if __name__ == "__main__":
    main()
