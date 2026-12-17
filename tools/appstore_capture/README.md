# App Store screenshots and previews (macOS)

Renders the store shots and App Previews with Godot's Movie Maker on desktop
macOS, at exact device pixels. There is no usable iOS Simulator for this
project (Godot's simulator template is x86_64 only).
Needs Godot 4.7 at `/Applications/Godot.app`, `ffmpeg`, Python 3 with Pillow.

1. `git apply tools/appstore_capture/capture.patch`. This change is for capture only.
   - `scripts/game.gd`: environment switches for debug runs.
     `SUNSTONE_DEV=shots|video` plays the staged sequence.
     `SUNSTONE_LANG` sets the language. `SUNSTONE_NOEVENT` turns off the
     server's seasonal event. `SUNSTONE_SEED` uses a believable offline save
     that never syncs: 11,860 sun-drops, best 4,215 m, 48 runs and 18 of 24
     glyphs.
     Markers are printed with frame numbers.
     `SUNSTONE_NOUI` hides the HUD. `SUNSTONE_FOV` holds the vertical field
     of view, so landscape renders show the whole scene (used for the
     product page header and search art: 60 for 21:9, 56 for 16:9 and 54 for 3:2).
   - `scripts/game_ui.gd`: `SUNSTONE_IOS_UI` hides the Play-only Pass tab.
   - `project.godot`: a borderless window override, so the window can be
     bigger than the screen. MJPEG quality is set to 0.95. The scripts
     rewrite the size on each run.
2. `tools/appstore_capture/capture_all.sh` (or `shots` / `previews` only).
   Godot windows open and close by themselves; don't use the Mac meanwhile.
   Each shot set takes about 2 minutes; each preview about 100 s.
3. `git checkout -- scripts/game.gd scripts/game_ui.gd project.godot`.
4. `python3 tools/make_store_art.py --appstore` builds
   `store/appstore/<locale>/{iphone,ipad}/` from `store/raw-ios/`. Review a
   contact sheet of every language before uploading.

Previews: `movie_preview.py` cuts 8 clips (title, dusk, Jaguars, Bats,
Knives, the pack, dawn, shop) to 27.5 s with the game's music. The
cut points are offsets from the `[video]` markers, so check a frame sheet
if the sequence in `game.gd` `_run_video` changes. App Store Connect wants
15–30 s, 30 fps, iPhone 886×1920 and iPad 1200×1600.
To upload through the browser in pieces under 10 MB, re-encode in two passes
at about 2.5 Mbit/s (`-preset veryslow -b:v 2550k`, AAC 160k).

Product page header and search images (21:9 3840×1646, 16:9 5244×2950,
3:2 3840×2560): render the shots with `SUNSTONE_NOUI=1 SUNSTONE_FOV=<fov>
python3 tools/appstore_capture/movie_shots.py . <w> <h> en <dir>`, copy the dawn shot
(header) and the leap shot (search) into `store/raw-ios/creative/`, then run
`python3 tools/make_appstore_creative.py`.
