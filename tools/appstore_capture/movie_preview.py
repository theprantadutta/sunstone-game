# Records the game's promo-video sequence at an App Preview size with Godot's
# Movie Maker and cuts a ~28 s App Store preview from it.
#   python3 movie_preview.py <project dir> <width> <height> <game lang or en> <out.mp4>
# Needs the capture-only tweaks (SUNSTONE_* env switches, "@frame [video] name").
import json, os, re, signal, subprocess, sys, time
proj, W, H, lang = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
out = os.path.abspath(sys.argv[5])
GODOT = "/Applications/Godot.app/Contents/MacOS/Godot"
FPS = 30
pg = os.path.join(proj, "project.godot")
s = open(pg).read()
s = re.sub(r"window/size/window_width_override=\d+", "window/size/window_width_override=%d" % W, s)
s = re.sub(r"window/size/window_height_override=\d+", "window/size/window_height_override=%d" % H, s)
open(pg, "w").write(s)
base = out[:-4]
avi, logf = base + "_rec.avi", base + "_run.log"
RECUT = os.environ.get("RECUT") == "1" and os.path.exists(avi) and os.path.exists(logf)
if not RECUT:
    for f in (avi, logf):
        if os.path.exists(f): os.remove(f)
env = dict(os.environ, SUNSTONE_DEV="video", SUNSTONE_NOEVENT="1", SUNSTONE_SEED="1", SUNSTONE_IOS_UI="1")
if lang != "en":
    env["SUNSTONE_LANG"] = lang
p = subprocess.Popen(["true"]) if RECUT else subprocess.Popen(["script", "-q", "-F", logf, GODOT, "--path", proj, "--rendering-method", "gl_compatibility",
                      "--position", "0,0", "--write-movie", avi, "--fixed-fps", str(FPS)],
                     env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
marks, t0 = [], time.time()
while p.poll() is None and time.time() - t0 < 2400:
    time.sleep(3)
    txt = open(logf, errors="ignore").read() if os.path.exists(logf) else ""
    if "[video] done" in txt:
        time.sleep(2)
        break
txt = open(logf, errors="ignore").read()
marks = [(m.group(2), int(m.group(1))) for m in re.finditer(r"@(\d+) \[video\] ([\w:]+)", txt)]
gp = subprocess.run(["pgrep", "-f", "Godot.app/Contents/MacOS/Godot --path " + proj], capture_output=True, text=True).stdout.split()
for pid in gp: os.kill(int(pid), signal.SIGTERM)
try: p.wait(60)
except subprocess.TimeoutExpired:
    for pid in gp: os.kill(int(pid), signal.SIGKILL)
houses = [f for n, f in marks if n.startswith("house:")]
first = {n: f for n, f in reversed(marks)}
# (start frame, seconds after it, length in seconds)
knives = next((f for n, f in marks if n == "house:knives"), houses[5])
plan = [(first["title"], 0.6, 2.5), (houses[0], 1.0, 4.0), (houses[1], 3.0, 4.0), (houses[2], 2.0, 3.0),
        (knives, 3.0, 3.0), (first["pack"], 4.8, 4.0), (first["dawn"], 1.2, 4.0), (first["shop"], 0.5, 3.0)]
parts, labels = [], []
for k, (f, off, dur) in enumerate(plan):
    a = f / FPS + off
    parts.append("[0:v]trim=start=%.3f:duration=%.3f,setpts=PTS-STARTPTS[v%d];" % (a, dur, k))
    parts.append("[0:a]atrim=start=%.3f:duration=%.3f,asetpts=PTS-STARTPTS,afade=t=in:d=0.08,afade=t=out:st=%.3f:d=0.12[a%d];" % (a, dur, dur - 0.12, k))
    labels.append("[v%d][a%d]" % (k, k))
fc = "".join(parts) + "".join(labels) + "concat=n=%d:v=1:a=1[v][a]" % len(plan)
r = subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", avi, "-filter_complex", fc, "-map", "[v]", "-map", "[a]",
                    "-r", "30", "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p", "-crf", "18",
                    "-c:a", "aac", "-b:a", "256k", "-ar", "48000", "-ac", "2", "-movflags", "+faststart", out],
                   capture_output=True, text=True)
json.dump({"marks": marks}, open(base + "_marks.json", "w"))
if r.returncode == 0 and os.environ.get("KEEP") != "1":
    os.remove(avi)
print(lang, W, H, "ok" if r.returncode == 0 else "FFMPEG ERROR " + r.stderr[-400:], "in %ds" % (time.time() - t0), flush=True)
