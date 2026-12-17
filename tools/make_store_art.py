"""Builds the Play Store art, in every listing language, from raw device shots.

    python tools/make_store_art.py [locale ...]
    python tools/make_store_art.py --appstore [locale ...]

Reads store/raw/<locale>/{phone,tablet}/NN_name.(png|jpg): the game's own
screens, taken with files/dev_shots (+ files/dev_lang for the language) and
`adb exec-out screencap -p` (phone: the A24, 1080 wide; tablet: the Tab A9).
Captions come from store/captions.json. Writes, per locale:
  store/screenshots/<locale>/phone/NN.jpg    1080x2160 (Play's 2:1 limit)
  store/screenshots/<locale>/tablet/NN.jpg   1080x1920 (9:16: goes in BOTH
                                             Play's 7-inch and 10-inch slots)
  store/screenshots/<locale>/feature.png     1024x500 feature graphic
en-US is the default listing; the other locales are Play's localized graphics.

--appstore makes the App Store sets the same way, from store/raw-ios/<locale>/
{iphone,ipad}/ (captured on the Mac at 1290x2796 and 2064x2752), into
store/appstore/<locale>/iphone/NN.jpg (1320x2868, 6.9") and ipad/NN.jpg
(2064x2752, 13"). Same captions, frame and layout; no feature graphic.

Text is laid out by headless Chrome (Pillow without libraqm can't shape
Devanagari, Bengali or Arabic): each locale's caption bands and feature-graphic
type are one HTML page, screenshotted once and cut up here. Set CHROME to the
browser's path if it isn't in the usual place (macOS: Google Chrome.app).
"""
import json
import math
import os
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_icon import sky  # noqa: E402
from make_splash import draw as draw_glyph  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
STORE = ROOT / "store"
FONTS = ROOT / "assets" / "fonts"
PAPER = ROOT / "assets" / "ui" / "paper.png"

INK = (27, 20, 16)
PLUM = (32, 22, 55)

# width, height, caption band height, caption and line font sizes
SIZES = {"phone": (1080, 2160, 360, 100, 44), "tablet": (1080, 1920, 330, 94, 44)}
APPSTORE_SIZES = {"iphone": (1320, 2868, 440, 122, 54), "ipad": (2064, 2752, 420, 132, 58)}
FEATURE = (1024, 500)
RTL = {"ar"}

CHROMES = [
    os.environ.get("CHROME", ""),
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/usr/bin/google-chrome",
]


def chrome():
    for c in CHROMES:
        if c and Path(c).exists():
            return c
    sys.exit("No Chrome found: set CHROME to its path.")


def font_face(name, file, weight="100 900"):
    # Dela has one heavy weight: declared as 900 so Chrome never fakes a bold.
    return "@font-face{font-family:%s;src:url('%s');font-weight:%s}" % (name, (FONTS / file).as_uri(), weight)


CSS = "".join([
    font_face("Dela", "DelaGothicOne-Regular.ttf", "900"),
    font_face("Nunito", "Nunito-Variable.ttf"),
    font_face("NDeva", "NotoSansDevanagari.ttf"),
    font_face("NBeng", "NotoSansBengali.ttf"),
    font_face("NArab", "NotoSansArabic.ttf"),
]) + """
*{margin:0;padding:0;box-sizing:border-box}
body{width:%dpx;background:#000;overflow:hidden}
.band{position:relative;background:url('%s');display:flex;flex-direction:column;
  align-items:center;justify-content:center;gap:14px;padding:0 70px}
.band:before,.band:after{content:'';position:absolute;left:60px;right:60px;height:6px;background:#B8322A}
.band:before{top:33px}.band:after{bottom:33px}
.cap{font-family:Dela,NDeva,NBeng,NArab;font-weight:900;color:#1B1410;white-space:nowrap;line-height:1.25}
.line{font-family:Nunito,NDeva,NBeng,NArab;font-weight:900;color:#B8322A;text-align:center;line-height:1.2}
.feat{position:relative;width:1024px;height:500px}
.ftitle{position:absolute;left:58px;top:192px;font-family:Dela;font-weight:900;font-size:96px;color:#FAF0DC;
  text-shadow:6px 6px 0 #B8322A;white-space:nowrap}
.fsub{position:absolute;left:62px;top:322px;font-family:Nunito,NDeva,NBeng,NArab;font-weight:900;font-size:40px;
  color:#E3A82F;white-space:nowrap;letter-spacing:1px}
.frule{position:absolute;left:64px;top:392px;width:236px;height:6px;background:#B8322A}
.ftag{position:absolute;left:62px;top:410px;font-family:Nunito,NDeva,NBeng,NArab;font-weight:800;font-size:32px;
  color:#EFE3C8;white-space:nowrap}
[dir=rtl] .fsub,[dir=rtl] .ftag{text-align:left}
"""

FIT = """
<script>
function fit(el, w, min){var s=parseFloat(getComputedStyle(el).fontSize);
  while(el.scrollWidth>w && s>min){s-=2; el.style.fontSize=s+'px';}}
function fitLines(el, w, h, min){var s=parseFloat(getComputedStyle(el).fontSize);
  while((el.scrollHeight>h || el.scrollWidth>w) && s>min){s-=2; el.style.fontSize=s+'px';}}
document.fonts.ready.then(function(){
  document.querySelectorAll('.cap').forEach(function(e){fit(e, e.parentElement.clientWidth-140, 40)});
  document.querySelectorAll('.line').forEach(function(e){
    // One line if it fits at 34px or more (scaled with the band); otherwise wrap at full size.
    var w=e.parentElement.clientWidth-140, k=e.parentElement.clientWidth/1080, full=e.style.fontSize;
    e.style.whiteSpace='nowrap'; fit(e, w, 34*k);
    if(e.scrollWidth>w){e.style.whiteSpace='normal'; e.style.fontSize=full; fitLines(e, w, 120*k, 26*k);}
  });
  document.querySelectorAll('.fsub,.ftag').forEach(function(e){fit(e, 450, 18)});
  document.querySelectorAll('.ftitle').forEach(function(e){fit(e, 460, 40)});
  document.body.setAttribute('data-ready','1');
});
</script>"""


def esc(t):
    return t.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def render_text(locale, entry, subtitle, feature_bg, sizes=SIZES):
    """One page: 8 bands per kind (phone, tablet or iphone, ipad), then the
    feature graphic. Returns ({kind: [band images]}, feature image)."""
    lang = locale.split("-")[0]
    rtl = lang in RTL
    d = ' dir="rtl"' if rtl else ""
    parts = []
    for kind, (w, h, band_h, cap_px, line_px) in sizes.items():
        for cap, line in entry["shots"]:
            parts.append('<div class="band"%s style="width:%dpx;height:%dpx"><div class="cap" style="font-size:%dpx">%s</div>'
                         '<div class="line" style="font-size:%dpx">%s</div></div>'
                         % (d, w, band_h, cap_px, esc(cap), line_px, esc(line)))
    parts.append('<div class="feat" style="background:url(\'%s\')"><div class="ftitle">SUNSTONE</div>'
                 '<div class="fsub"%s>%s</div><div class="frule"></div><div class="ftag"%s>%s</div></div>'
                 % (Path(feature_bg).as_uri(), d, esc(subtitle), d, esc(entry["tag"])))
    total_h = sum(sizes[k][2] * len(entry["shots"]) for k in sizes) + FEATURE[1]
    page_w = max(v[0] for v in sizes.values())
    html = ('<!DOCTYPE html><html lang="%s"><head><meta charset="utf-8"><style>%s</style></head><body>%s%s</body></html>'
            % (lang, CSS % (page_w, PAPER.as_uri()), "".join(parts), FIT))
    with tempfile.TemporaryDirectory() as tmp:
        page = Path(tmp) / "page.html"
        page.write_text(html, encoding="utf-8")
        shot = Path(tmp) / "shot.png"
        subprocess.run([chrome(), "--headless=new", "--disable-gpu", "--hide-scrollbars",
                        "--force-device-scale-factor=1", "--allow-file-access-from-files",
                        "--virtual-time-budget=5000", "--window-size=%d,%d" % (page_w, total_h),
                        "--screenshot=%s" % shot, page.as_uri()],
                       check=True, capture_output=True)
        sheet = Image.open(shot).convert("RGB")
        sheet.load()
    bands, y = {}, 0
    for kind, (w, h, band_h, _, _) in sizes.items():
        bands[kind] = []
        for _ in entry["shots"]:
            bands[kind].append(sheet.crop((0, y, w, y + band_h)))
            y += band_h
    feature = sheet.crop((0, y, FEATURE[0], y + FEATURE[1]))
    return bands, feature


def raw_file(folder, name):
    for ext in (".png", ".jpg"):
        p = folder / (name + ext)
        if p.exists():
            return p
    sys.exit("missing raw shot %s in %s" % (name, folder))


def screenshot(raw, band, kind, sizes=SIZES):
    W, H, band_h = sizes[kind][:3]
    canvas = sky(max(W, H)).crop((0, 0, W, H)) if W == H else sky(H).resize((W, H))
    canvas.paste(band, (0, 0))
    shot = Image.open(raw).convert("RGB")
    avail_h = H - band_h - 66
    scale = min(avail_h / shot.height, (W - 120) / shot.width)
    sw, sh = int(shot.width * scale), int(shot.height * scale)
    shot = shot.resize((sw, sh), Image.LANCZOS)
    x, y = (W - sw) // 2, band_h + (H - band_h - sh) // 2
    # An ink frame with rounded corners, the screen inset in it.
    frame = Image.new("L", (sw + 24, sh + 24))
    ImageDraw.Draw(frame).rounded_rectangle([0, 0, sw + 23, sh + 23], radius=30, fill=255)
    canvas.paste(Image.new("RGB", frame.size, INK), (x - 12, y - 12), frame)
    mask = Image.new("L", (sw, sh))
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, sw - 1, sh - 1], radius=20, fill=255)
    canvas.paste(shot, (x, y), mask)
    return canvas


def feature_background(raw_run, out):
    """The chase full-bleed and mirrored to the right, night over the left
    for the name, and the k'in sun with its wings above it."""
    W, H = FEATURE
    shot = Image.open(raw_run).convert("RGB")
    band_h = int(shot.width * H / W)
    top = int(shot.height * 0.40)
    img = shot.crop((0, top, shot.width, top + band_h)).transpose(Image.FLIP_LEFT_RIGHT)
    img = img.resize((W, H), Image.LANCZOS)
    shade = Image.new("L", (W, H))
    sd = ImageDraw.Draw(shade)
    for x in range(W):
        t = max(0.0, min(1.0, (x - 340) / 360))
        sd.line([(x, 0), (x, H)], fill=int(248 * (1 - t * t * (3 - 2 * t))))
    night = sky(H).resize((W, H))
    img = Image.composite(night, img, shade)
    glyph = draw_glyph(220, 52, wings=True)
    img.paste(glyph, (180 - 110, 98 - 110), glyph)
    img.save(out)


def main():
    data = json.loads((STORE / "captions.json").read_text(encoding="utf-8"))
    order = data["_order"]
    args = sys.argv[1:]
    appstore = "--appstore" in args
    args = [a for a in args if a != "--appstore"]
    locales = args or [k for k in data if not k.startswith("_")]
    sizes = APPSTORE_SIZES if appstore else SIZES
    strings = {}
    import csv
    with open(ROOT / "i18n" / "strings.csv", encoding="utf-8") as f:
        rows = list(csv.reader(f))
    header = rows[0]
    sub_row = next(r for r in rows if r[0] == "MAYA TEMPLE RUNNER")
    for i, code in enumerate(header[1:], 1):
        strings[code] = sub_row[i]
    for locale in locales:
        entry = data[locale]
        raw = STORE / ("raw-ios" if appstore else "raw") / locale
        lang = locale.split("-")[0]
        subtitle = strings.get(lang, "MAYA TEMPLE RUNNER") if lang != "en" else "MAYA TEMPLE RUNNER"
        out = STORE / ("appstore" if appstore else "screenshots") / locale
        with tempfile.TemporaryDirectory() as tmp:
            bg = Path(tmp) / "feature_bg.png"
            feature_background(raw_file(raw / ("iphone" if appstore else "phone"), "03_flare"), bg)
            bands, feature = render_text(locale, entry, subtitle, bg, sizes)
        for kind in sizes:
            (out / kind).mkdir(parents=True, exist_ok=True)
            for i, name in enumerate(order):
                img = screenshot(raw_file(raw / kind, name), bands[kind][i], kind, sizes)
                img.save(out / kind / ("%02d.jpg" % (i + 1)), quality=92, optimize=True)
        if not appstore:
            feature.save(out / "feature.png")
        print("wrote", out.relative_to(ROOT))


if __name__ == "__main__":
    main()
