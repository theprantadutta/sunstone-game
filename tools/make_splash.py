"""The boot splash: the k'in sun glyph from the title wordmark, alone and
centred on a transparent 1024 px canvas (the plum around it is the boot
splash's bg_color). The game takes this same image over when it starts and
flies it up into the wordmark (GameUI.Splash), so its proportions follow
UiKit.Wordmark: disc radius r, count marks from r + 4 to r + 22, and ink
widths scaled from the wordmark's r = 58.

It also writes the Android splash icon (android-res/, copied into the Gradle
build by addons/sunstone_google_signin at export): the same glyph, centred in
Android 12's 288 dp icon box (1152 px, 4 px per dp), drawn at the size the boot
splash will show it, so the handover from the system splash to Godot's doesn't
jump. The boot splash scales with the screen's width (stretch "keep"), Android's
icon with dp, so there's one icon per width class: the glyph's outer radius is
about 0.212 x the screen's width in dp (360-399 dp phones: 80 dp; 400-599: 91;
tablets: 94, the most Android's 96 dp icon circle allows).

Run from the repo root: python tools/make_splash.py
"""
import math
from PIL import Image, ImageDraw

INK = "#1B1410"
STUCCO = "#E3D5BA"
OCHRE = "#E3A82F"
HUB = "#E8BD6B"  # UiKit.OCHRE_LIGHT blended 40% toward ochre
PLUM = "#201637"
GOLD = "#E8B65B"
JADE = "#6DC9BC"

N = 1024
R = 150.0  # disc radius; GameUI.Splash.GLYPH_R must match R / N
SS = 4
WING_SCALE = 0.55  # shorten only the free length beyond x = 38
WING_RADIUS = math.hypot(38 + 153 * WING_SCALE, 22 + 10)


def draw(n, radius, *, wings=False):
    """Render in Wordmark's local coordinates, where the disc radius is 58."""
    image = Image.new("RGBA", (n * SS, n * SS))
    d = ImageDraw.Draw(image)
    k = radius * SS / 58.0
    c = (n * SS - 1) / 2

    def point(x, y):
        return round(c + k * x), round(c + k * y)

    def circle(r, fill, edge=None, width=0):
        d.ellipse([point(-r, -r), point(r, r)], fill, edge, round(width * k))

    def bar(x0, x1, y, width, color, angle=0):
        # Square ends, like the three thick strokes on each side of the title.
        cs, sn = math.cos(angle), math.sin(angle)
        d.polygon([point(x * cs - v * sn, x * sn + v * cs)
                   for x, v in [(x0, y - width / 2), (x1, y - width / 2),
                                (x1, y + width / 2), (x0, y + width / 2)]], color)

    if wings:
        for side in (-1, 1):
            for j, color in enumerate((JADE, GOLD, JADE)):
                end = 38 + (153 - j * 27) * WING_SCALE
                y = -22 + 18 * j
                bar(side * 38, side * end, y, 20, PLUM)
                bar(side * 38, side * (end - 4), y, 11, color)

    circle(64, PLUM)
    for i in range(20):
        angle = math.tau * i / 20
        # Rounded tips preserve the boot animation's outer radius of 84.
        bar(62, 80, 0, 10, PLUM, angle)
        x, y = 80 * math.cos(angle), 80 * math.sin(angle)
        d.ellipse([point(x - 4, y - 4), point(x + 4, y + 4)], PLUM)
        bar(65, 77, 0, 5, GOLD, angle)

    circle(60, STUCCO, INK, 4)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        cs, sn = math.cos(a), math.sin(a)
        petals = []
        for j in range(64):
            t = math.tau * j / 64
            u, v = 58 * (0.38 + 0.36 * math.cos(t)), 58 * 0.22 * math.sin(t)
            petals.append(point(u * cs - v * sn, u * sn + v * cs))
        d.polygon(petals, OCHRE)
        d.line(petals + petals[:1], INK, round(3 * k), joint="curve")
    circle(58 * 0.17 + 1.5, HUB, INK, 3)
    return image.resize((n, n), Image.Resampling.LANCZOS)


OUTER = 1.0 + 26.0 / 58.0  # outer edge of the count marks (with their round caps), in disc radii
ANDROID = {"drawable-nodpi": 80.0, "drawable-sw400dp-nodpi": 91.0, "drawable-sw600dp-nodpi": 94.0}


def main():
    import os
    draw(N, R).save("assets/icon/splash.png")
    print("wrote assets/icon/splash.png")
    for folder, outer_dp in ANDROID.items():
        os.makedirs(f"android-res/{folder}", exist_ok=True)
        draw(1152, outer_dp * 4.0 / OUTER).save(f"android-res/{folder}/sunstone_splash.png")
        print(f"wrote android-res/{folder}/sunstone_splash.png")


if __name__ == "__main__":
    main()
