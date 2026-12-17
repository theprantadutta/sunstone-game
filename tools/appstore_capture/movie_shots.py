# Captures the 8 staged store shots at an exact device size with Godot's Movie Maker.
#   python3 movie_shots.py <project dir> <width> <height> <game lang or en> <out dir>
# Needs the capture-only tweaks (SUNSTONE_* env switches, "[shot] name @frame").
# Records MJPEG at 30 fps (the world uploads one mesh per frame, so lower rates
# starve the scenery), then pulls each shot's frozen frame out with ffmpeg.
import os, re, shutil, signal, subprocess, sys, time
proj, W, H, lang = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
out = os.path.abspath(sys.argv[5])
GODOT = "/Applications/Godot.app/Contents/MacOS/Godot"
FPS, OFFSET = 30, 30  # take the frame 1 s into each 3 s hold
pg = os.path.join(proj, "project.godot")
s = open(pg).read()
s = re.sub(r"window/size/window_width_override=\d+", "window/size/window_width_override=%d" % W, s)
s = re.sub(r"window/size/window_height_override=\d+", "window/size/window_height_override=%d" % H, s)
open(pg, "w").write(s)
os.makedirs(out, exist_ok=True)
avi, logf = out + "_rec.avi", out + "_run.log"
for f in (avi, logf):
    if os.path.exists(f): os.remove(f)
env = dict(os.environ, SUNSTONE_DEV="shots", SUNSTONE_NOEVENT="1", SUNSTONE_SEED="1", SUNSTONE_IOS_UI="1")
if lang != "en":
    env["SUNSTONE_LANG"] = lang
p = subprocess.Popen(["script", "-q", "-F", logf, GODOT, "--path", proj, "--rendering-method", "gl_compatibility",
                      "--position", "0,0", "--write-movie", avi, "--fixed-fps", str(FPS)],
                     env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
shots, t0 = {}, time.time()
while p.poll() is None and time.time() - t0 < 1800:
    time.sleep(3)
    txt = open(logf, errors="ignore").read() if os.path.exists(logf) else ""
    for m in re.finditer(r"\[shot\] (\w+)(?: @(\d+))?", txt):
        if m.group(2): shots[m.group(1)] = int(m.group(2))
    if "[shot] done" in txt:
        time.sleep(4)  # let the last hold's frames be written
        break
# Quit Godot normally so the AVI gets its index.
gp = subprocess.run(["pgrep", "-f", "Godot.app/Contents/MacOS/Godot --path " + proj], capture_output=True, text=True).stdout.split()
for pid in gp: os.kill(int(pid), signal.SIGTERM)
try: p.wait(60)
except subprocess.TimeoutExpired:
    for pid in gp: os.kill(int(pid), signal.SIGKILL)
for name, n in sorted(shots.items(), key=lambda kv: kv[1]):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", avi, "-vf", "select=eq(n\\,%d)" % (n + OFFSET),
                    "-vframes", "1", os.path.join(out, name + ".png")])
os.remove(avi)
print(lang, W, H, sorted(os.listdir(out)), "in %ds" % (time.time() - t0), flush=True)
