# Sunstone — the game (Godot 4.7)

**Carry the sun through Xibalba.** In Maya myth the sun goes down into the
underworld every night and must cross it to rise at dawn. The explorer carries
the Sunstone — that sun — along a winding causeway through the Houses of
Xibalba (the Popol Vuh's trials). One run is a chain of nights; each night is
three Houses, then dawn.

**Three lanes, one thumb that rests between moves** (since 1.1.0, ruleset 2;
see `PLAN-LANES.md`). Swipe left/right to change lane, up to jump low walls
and pits, down to slide under lintels and diving bats; a tap **flares** the
Sunstone — its light thrown far down the road, the jaguars frozen to stone —
at the cost of a lump of light. A dim stone brings the haze closer.
When the light runs out, the jaguar pack catches up. Head-on hits end
the run. The UI is the **Codex**
(Maya codex pages, glyph-block buttons). Store title **Sunstone: Maya Temple Runner**
(was "Sunstone: Dusk Run" until Nov 2026; launcher label "Sunstone"), package `com.pranta.sunstone`. Visual identity:
**`DESIGN.md`** — read it before touching UI or 3D art. Roadmap: **`PLAN.md`**.
The December 2026 graphics [handoff](docs/dusk-run/README.md) includes Android
captures, frame timings and regression checks for `polish/dusk-run`.
The hold-to-blaze version (1.0.x, ruleset 1) is in git history before the
`lanes` branch.

This repo is `sunstone-game`; its backend is the sibling repo `../sunstone-api`
(`G:\Personal\MyProjects\Sunstone\`). The game is a clean break from any
earlier project: no names, ids or assets carry over.

## Causeway and visibility handoff

The current branch is `polish/causeway-signals`. See the [comparison and test notes](docs/causeway-signals/README.md).
The previous controls and art are safe on `polish/runner-controls` at `59632cc`.
Keep `build/stride.apk` for Android rollback. The new local QA target is `build/causeway-signals.apk`.

- In `game.gd`, a jaguar reserves a lane before the 0.68 s crouch and 0.40 s leap.
  Keep the marker aligned to the reserved position after camera updates.
  A second jaguar waits while the first warns. Late spawns cannot skip the crouch.
  The motion test covers paired attacks, lights and lane changes at three rates.
- Keep `_is_lit` independent of the soft twilight in `codex.gd`.
  `world.gd` bakes beveled paving, lane inlays and paired wayposts in chunk meshes.
  `models.gd` draws up chevrons on low walls and down chevrons on slide beams.
  The masked stones still require changing lanes. Camera and swipe tuning are unchanged.
- The quieter palette spans `ui_kit.gd`, the sky, the halo, flare wash and surface materials.
  Winter uses pearl paving in `themes.gd`. Snow and embers fade near the camera
  and use alpha blending to prevent white spots. Check both charge levels, the home plaza
  and angled roads before increasing brightness.

## Earlier runner controls and Android verification

The previous branch is `polish/runner-controls`, based on `polish/character-studio`
at `3e0dd0d`. The [controls handoff](docs/runner-controls/README.md) includes
a gameplay clip, Android screenshots, installed package hashes and timing logs.
Keep the previous branch for rollback. The controls QA APK is `build/stride.apk`.

- Gestures, buffered jumps, side clips and beam clearance live in `scripts/game.gd`.
  Record the tutorial beam before clearing its hint on a midair down swipe.
  Jump and slide poses in `runner_model.gd` blend from the current stride.
  The lane cue in `game_ui.gd` ignores pointer events. The flare cooldown
  ring is part of the SunMeter in `ui_kit.gd`.
- Keep `dev/check_motion.gd` green. It covers reversals and slide clearance
  at four update rates, touch ownership, canceled inputs and the dash landing.
- The A24 and Tab A9 ran the same build and returned to normal title screens.
  The A24 still dipped to 44–49 fps around 450–473 m in the staged route.
  Compare a continuous run through that section before changing render quality.
  The debug tour resets the world between Houses.

## Character studio handoff

The earlier art branch is `polish/character-studio`. The playable revision is
`6d22d78`. With a clean tree, switch to `polish/quetzal` at `f30fa94` to see
the previous design. Keep that branch intact. The [comparison image](docs/character-studio/character-comparison.png)
and [gallery](docs/character-studio/index.html) show the same poses from both versions.

- Read the [character notes](docs/character-studio/README.md) and
  [Quetzal notes](docs/quetzal/README.md) before changing the art. Keep
  expression uniforms per runner in `runner_model.gd` and cache geometry
  independently. The eyes and mouth use `runner_face.gdshader`. Keep the
  `token` in the torso cache key when editing gear in `runner_gear.gd`.
- Run `godot --headless --script dev/check_motion.gd` for the 28 costume
  combinations, expression isolation, creature states and movement tests.
  Check camera-facing views and the rear silhouette in gameplay.
- Android verification for the subsequent controls build is recorded above.

## Layout

```
project.godot / export_presets.cfg   portrait, Android uses Compatibility renderer
scenes/main.tscn        one node; everything is built in code by game.gd
scripts/
  game.gd               state machine (title → running → dying → results), the
                        run (lanes/swipes/flare, light, pack, jaguars, bats, hazards, dawn),
                        camera, halo, motes, title sky, dev autopilot
  nights.gd             THE shape of a run: nights, Houses (their numbers and
                        looks), speeds, widths, dawn — pure functions of distance
  world.gd              the winding causeway in 12 m chunks: road cells, walls,
                        pits, dangers, drops, braziers, gates, scenery per House;
                        baked on a worker thread, one mesh + one drop MultiMesh
  codex.gd              the look: the three shared materials (world, glow, ink
                        outline) and the light uniforms (stone, braziers, dawn)
  mesher.gd             batches low-poly primitives into one mesh: lit, glow and
                        flat (no outline) surfaces; stores outline directions
  models.gd             every 3D asset (road marks, all House scenery, gates,
                        temple, sky, sun-drop) — no imported models
  runner_model.gd       the explorer, jointed; `raise` lifts the Sunstone high
  jaguar_model.gd       the stone jaguars        bat_model.gd   the bats
  ui_kit.gd             the Codex design system: palette, fonts, paper, glyph
                        blocks, pages, k'in sun glyph, sun meter, Maya numerals
  game_ui.gd            screens (title + menu, HUD with night/House/dawn track
                        and banners, pause, settings, results, Daily dusk,
                        Offerings, Glyphs, Market, Records, Second wind)
  save_data.gd          versioned JSON save (+ .bak fallback)
  maya_calendar.gd      tzolk'in day names, UTC/local day keys, daily seeds
  glyphs.gd             the 24 glyphs (achievements), earned by nights/moves
  market.gd             charms, stone hues, Second wind cost
  shop.gd               the shop catalog: outfits, hats, boosts, treasury,
                        prices (sun-drops or a store product); Shop.dress()
                        builds a runner from character + outfit + hat + hue
  themes.gd             characters (look + outfit + price) and seasonal events
                        that restyle Houses, scenery, motes, fire, sky, runner
  online.gd             Firebase Auth (REST, silent guest) → our JWT; run outbox;
                        leaderboards; account; cloud save merge; analytics events
  firebase.gd           Firebase Analytics + Crashlytics through the plugin (release only)
  sfx.gd                audio + vibration
tools/make_audio.py     synthesizes every sound + the night music (pure Python)
tools/make_icon.py      app icon, adaptive layers, boot splash
tools/make_paper.py     the tileable codex bark-paper texture (UI)
```

## Rules of the run

- **Road space.** A point on the road is (s, u): metres along, metres across
  (+ right). `world.point(s, u)` gives the world position; the road runs toward
  −Z and its centre wanders (`world.center(s)`, two sines, seeded phases). The
  road is always three lanes wide (`Nights.ROAD_W`).
- **Nights** (`nights.gd`): night n lasts min(80, 50 + 6(n−1)) s at its own speed
  (10 → 20 m/s); its length in metres follows. Three Houses per night, a 48 m
  sunrise road (no danger) between nights. Night 1 is always dusk causeway →
  Jaguars → Bats; later nights draw three from Gloom, Knives, Cold, Jaguars,
  Bats, Fire (seeded). Everything is a function of distance and seed, so the
  daily dusk is identical for everyone and the score stays in metres.
- **The thumb.** A swipe (≥ 4.5% of the short screen side, one per touch) is a
  move: left/right = lane (−1, 0, 1; `LANE_W` 2.5 m, eased), up = jump (1.2 m,
  0.6 s), down = slide (0.65 s; in the air it dives and slides on landing). A
  touch < 0.3 s that didn't swipe = **flare**: 2.2 s, light circle grows to
  11 m centred 8 m ahead; costs 0.15 light, 0.45 s cooldown, fizzles below the
  cost (the sun meter marks it). Keys: arrows/WASD + space.
- **Speed** 10 → 20 m/s (`Nights.speed`). Rows of road come about a second
  apart at the speed you'll have there (`world.gd _deal_until/_row`): stela or
  blades (1–2 lanes), low wall (jump), lintel (whole road, slide), pits over
  1–3 lanes (jump), sun-drop lines/arcs, jaguars, braziers. Every row leaves a
  way through. Each House weighs them by its `mix`.
- **Hits**: meeting a danger's front face in its lane = death; clipping it
  from the side mid-lane-change = **stumble** (thrown back, −0.12 light, pack
  at your heels); a second stumble within 6 s = caught.
- **Light** drains 0.02/s (× House drain × Ember heart); a sun-drop +0.014
  (× Sun-drinker), a whole line +3 drops and 3× that light; close calls +0.01;
  dawn +0.35. **Sight** = light radius + (8 + 14 × light) m before House scaling.
  The shader uses that value to shift the gradual horizon haze.
- **The pack** (`_step_pack`): three stone jaguars behind, out of view while the
  light is high, closer as it dims, at the heels after a stumble; a flare turns
  them to stone and they fall back; at zero light they catch you. They run the
  same road (round stelae, over walls/pits, under lintels: `World.occupant`).
- **Jaguars ahead** mark a landing with a paw, crouch, then jump into that lane.
  A flare can interrupt the crouch. Once airborne they land even in light, then
  freeze in place if lit. The Patience charm prolongs the freeze.
- **Bats** come when you flare a lot (attraction while blazing, House "bat"),
  dive at head height for 3.5 s and steal 0.2 light; a slide ducks them.
- **Close calls**: a danger passed within 0.45 s of the move that dodged it
  pays sun-drops (more in a row). **Teaching**: the first time each danger meets
  you, time slows (0.3×) and a hint names the swipe until you make it
  (`save.taught`). While a move is taught, doing as told always works: the slide
  stays down until the lintel is past, an early jump waits for the moment that
  clears it, and the dodge hint names the clear side. Hints draw their gesture
  (`UiKit.HintStrip`: a direction, TAP, BOTH_WAYS, NONE). **Head start** boost: the sun carries you 300 m at 2.6× over
  everything, landing on clear road (not on the daily dusk).
- **Launch** is one continuous picture, the k'in glyph on plum from the tap to
  the title. On Android the system splash shows it (`[splash]` theme attributes:
  `windowSplashScreenAnimatedIcon` = `@drawable/sunstone_splash`, from
  `android-res/`, copied into the Gradle build at export by
  `addons/sunstone_google_signin`), sized per width class (80 / 91 / 94 dp,
  `tools/make_splash.py`) to match. Godot's boot image is off on Android
  (`boot_splash/show_image.android=false`); the main scene is `scenes/boot.tscn`
  (`scripts/boot.gd`, tiny and self-contained so it draws on the first frame),
  which draws the same glyph at the same place, then sets the Java system
  property `sunstone.splash`; the export plugin patches `GodotApp.java` so the
  system splash waits for that (6 s at most) and fades over an identical picture.
  Then `main.tscn` loads and `GameUI.play_splash` flies the glyph into the title
  wordmark (`GameUI.Splash` uses the same geometry). Elsewhere (iOS) the boot
  image shows as before and boot.gd matches it.
- **Settings** (Settings and the pause page): music, sound, vibration, battery
  saver (3D at 70% scale, no MSAA, no motes), swipe sensitivity (Light 3% /
  Normal 4.5% / Firm 7% of the short screen side); How to play; Rate Sunstone
  (the plugin's `openStorePage`). Sign out and Delete account ask first
  (`GameUI._confirm`). **Share** on the results page sends a cropped run card
  through the plugin's `shareImage` (Godot's own FileProvider).
- **Notifications** (`push.gd`, plugin `initPush`/`requestPushPermission`/
  `pushAllowed`/`openNotificationSettings`): Firebase Cloud Messaging, started
  from `google-services.json` (no Gradle plugin); the plugin makes the `dusk`
  channel and the white k'in icon. The game asks once on the title after the
  second run ("A word at dusk?"), then Android asks; Settings has the switch
  (`save.push_on`). The phone (token, UTC offset, on/off) goes to
  `PUT /push/device` whenever it changes and on resume; sign-out forgets it.
  What to send and when is the server's job (sunstone-api `Push/`).
- **Analytics and crashes** (`firebase.gd`, plugin `logEvent`/`setUser`/
  `setCollection`/`recordError`): every `online.track()` event also goes to
  Firebase Analytics; the first-launch funnel is `app_open` → `title_shown` →
  `howto_open` / `lesson` → `run_start` → `run_end`. Godot errors (a `Logger`
  added with `OS.add_logger`) become Crashlytics non-fatals (each place once a
  session, at most 25); native crashes are Crashlytics NDK's. **Release builds
  only**: debug exports get manifest meta-data that keeps both off, and the game
  switches them off too. Firebase starts by itself from resources the export
  plugin writes out of `google-services.json` at each export
  (`android/build/res/values/sunstone_firebase.xml`, with a fresh Crashlytics
  build id), since there's no Google Gradle plugin. Firebase libs are one
  release train (BoM 33.7.0: messaging 24.1.0, analytics 22.1.2, crashlytics
  19.3.0): change them together, in the export plugin and the AAR's build.gradle.
  Don't use `has_method` on the plugin singleton (false for plugin methods).
- **Taps reach a control twice** (a touch, then an emulated click): custom
  controls act on release only after their own press (`_down`), or toggles
  flip and flip back.
- **First launch** (`game.gd _launch`): a player with no runs yet goes straight
  from the splash into their first run after a 1.2 s beat on the title (the
  lessons take over), tracked as `first_run_auto`. Any touch on the title before
  then cancels it. Since 1.4.1: Nov 2026 analytics showed first opens stopping at
  the title.
- **Second wind**: once per run — rise past what ended it, nearby jaguars gone,
  light ≥ 0.6, 1.5 s shield.
- **The look** (`codex.gd`): no real lights or shadows. Flat three-band shading
  from a fixed sun; painted colour only inside light circles (stone, up to 8
  braziers, dawn flood), bare night paper elsewhere; ink outline (inverted hull)
  black in light, pale in the dark; distance fades to the background colour.
  Glow geometry (flames, eyes, drops, lava) always shows. Paper grain is a
  multiplied texture over the 3D view (under the UI).

## Languages (since Nov 2026)

English plus hi, bn, ar, pt (Brazil), id, es (Latin America), tr, ru, de, it, vi.
They were chosen from Play's store impressions by country: India, Bangladesh,
Egypt, Brazil, Ethiopia, Philippines, Indonesia, Pakistan, US, Türkiye, ...
- **Text goes through `tr()`** (`TranslationServer.translate()` in static funcs),
  with English as the key. For formatted text, translate the template first:
  `tr("Night %d") % n`. Translators can't reorder placeholders, so keep one
  template per sentence and never concatenate.
- **Data strings** (glyphs, shop, Houses, death causes) stay English in their
  consts and are `tr()`'d where they're shown. Saves and analytics keep English
  ids and causes. These strings are listed in `i18n/data_strings.txt`, because the
  extractor only sees `tr("…")` literals.
- **Workflow:**
  1. `python tools/i18n_extract.py` rebuilds `i18n/strings.csv` (keeps existing
     translations).
  2. Translate the new rows (rules and glossary: `i18n/TRANSLATING.md`;
     per-locale JSON in `i18n/tr/`).
  3. `python tools/i18n_merge.py` merges and checks placeholders.
  4. `--import` regenerates the `.translation` files, which `project.godot`
     lists.
- **Fonts:** Dela Gothic One and Nunito cover Latin, Cyrillic and Vietnamese. Noto
  Sans Devanagari, Bengali and Arabic (`assets/fonts/`, OFL) are fallbacks set in
  `UiKit.display_font()` / `text_font()`.
- **Fitting text:** `GlyphButton` shrinks its text to fit the button. Other
  one-line labels use `UiKit.fit`.
- **Language picker:** Settings → Language (`GameUI.LANGUAGES`, `save.lang`; ""
  follows the phone). Changing it reloads the scene.
- **Dev:** `files/dev_lang` (e.g. `hi`) forces a language on debug builds, for
  screenshots.
- **Play listing translations:** `store/listings/listings.json`, imported in
  Play Console with "Import a file". The App Store still needs the same; see
  `IOS.md`.

## Shop and themes

- Everything visual is data. Characters: `Themes.CHARACTERS`. Outfits, hats,
  boosts, treasury: `Shop`. Events: `Themes.EVENTS` (winter is the example),
  switched by the server's `/config` `event` (`GAME_EVENT` in sunstone-api
  .env; "none" = off), by the event's date window, or `files/dev_event`.
- Looks bought for sun-drops go in `save.owned`; looks sold for real money are
  non-consumable store products whose server grant is an entitlement equal to
  the item's id (`save.owns()` checks both). Product ids must match
  `sunstone-api` Purchases/Products.cs and Play Console. Sun-drop packs are the
  consumables. The **Sunstone Pass** (`sunstone_pass`, Shop "Pass" tab; base plans
  `monthly`/`yearly` with trials `trial-3d`/`trial-7d`) is the one subscription: while
  the server lists `pass` in the entitlements, `save.has_pass()` makes `owns()` true for
  every look, `charm_tier()` 3 (`charm_bought()` is what's kept), `no_ads` true and
  Second wind free. It isn't merged from the cloud; `pass_seen` expires after 7 days
  without the server, and looks only the pass gave come off when it ends. Boosts (Ember shield, Jaguar ward, Head start) are bought/used totals in the
  save, used automatically in a run.
- The shop's 3D preview is a SubViewport with its own world; it is painted
  because the title's daylight flood covers it — only open the shop on the title.

## Building and testing — never open windows on the user's PC

The user works on this PC; Godot windows (`--write-movie` renders) block them.
**Test on the Android devices**, export headless:

```bash
G="/c/Users/pranta/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe"
"$G" --headless --path . --import                      # after adding assets
"$G" --headless --path . --check-only --script scripts/x.gd   # parse check
"$G" --headless --path . --export-debug "Android" build/sunstone.apk
adb -s R83X309RLNR install -r build/sunstone.apk        # Galaxy Tab A9 (preferred)
adb -s R83X309RLNR shell monkey -p com.pranta.sunstone -c android.intent.category.LAUNCHER 1
```

- **Autopilot** (the game plays itself, for screenshots): `adb shell run-as
  com.pranta.sunstone touch files/autopilot`; remove the file to turn it off.
- **`files/dev_start`** (metres) starts every run that far along — to look at a
  given House (night 1 Houses begin at 0 / 138 / 276 m; night 2 at ~450).
  `files/dev_noflare` stops the autopilot blazing for jaguars.
- The Godot console wrapper can hang after an export finishes: wait for the APK
  timestamp to change, then stop the wrapper. Gradle sometimes takes ~10 min.
- **Renderer:** Android uses the Compatibility renderer (`rendering_method.mobile`).
  On the Tab A9 (Mali-G57) the Mobile renderer's fixed post-process cost alone
  is ~9 ms; Compatibility holds a locked 60. Verify pacing with
  `dumpsys SurfaceFlinger --latency '<SurfaceView layer>'` — every interval
  should be one vsync.
- **Dev switches:** `files/dev_light` (e.g. `0.3`) sets the starting light;
  `files/dev_untaught` shows every hint again; `files/dev_pack` keeps the pack
  at his heels. `files/dev_video` plays the promo-video sequence by itself
  (see `store/video/tools/README.md`). Debug builds log `[coach]` lessons and deaths (for scripted
  first-run checks).
- **Perf switches** (dev): with autopilot on, logcat prints fps / frame-time /
  draw calls every 2 s. Flag files in `files/` toggle features without a rebuild:
  `perf_nomsaa`, `perf_noui`, `perf_noworld`, `perf_nograin`, `perf_novsync`,
  `perf_scale` (contents = 3D scale). Budget on the Tab A9: a locked 60 at
  ~250–320 draws and ~90k primitives.
- Chunk geometry is baked on a WorkerThreadPool task (`World._bake`) and
  attached on the main thread (`_attach`) — keep `_bake` free of scene-tree and
  shared-RNG access, or turns will hitch again.
- Keep devices **silent** while testing (the user is in an office): media volume 0.
- Typed GDScript: values read from Dictionaries need explicit types
  (`var x: float = d.value`), not `:=`.
- Wrapping labels: use `UiKit.wrapped(...)`. Setting a Label's position before
  enabling autowrap locks it to the unwrapped width.
- After adding a new `class_name` script, run `--import` once so the class
  registers, or other scripts fail to parse.
- Sun-drops are `earned - spent` (two totals that only grow) so cloud merges can't
  duplicate or undo spending: `dev/check_save_merge.gd` proves it.
- `dev/check_calendar.gd` checks the tzolk'in math: `"$G" --headless --path . -s dev/check_calendar.gd`
  (2012-12-21 must be 4 Ajaw).

## Online (Firebase + sunstone-api)

No Flutter anywhere — the game is pure Godot, so FlutterFire doesn't apply.
- Firebase project **`sunstone-95fce`** (Auth: anonymous, Google, email/password;
  Apple for iOS once the Mac work is done). The game talks
  to Firebase Auth over its REST API; the web API key comes from the Android app's
  `google-services.json` in this repo's root — **gitignored, never commit it**.
- Google sign-in web client id (public):
  `865615140000-9jk5kbkrjg2ip2lmckib1oohokvaiten.apps.googleusercontent.com`
- Debug keystore SHA-1 (register in Firebase for Google sign-in on test builds):
  `DB:66:45:43:4B:46:84:35:E8:50:2E:B7:81:C0:15:1D:DE:98:A6:3C`
- The server exchanges the Firebase ID token for its own JWT (`POST /api/v1/auth/firebase`).
- Dev API base URL (LAN, the dev PC): `http://192.168.0.141:8395`. Hosted later at
  `https://sunstone.pranta.dev`.
- **Accounts** (`online.gd`, Account page in `game_ui.gd`): everyone starts as a
  guest. Settings → Account offers Google (Apple on iOS) and **Use email**:
  - sign in to an email account (the phone switches to it, and the save merges);
  - create one (`accounts:signUp` *with the guest's idToken*, which links the
    email to the same uid; `accounts:update` is refused under email
    enumeration protection);
  - a reset link (`sendOobCode`).

  **Sign out** syncs first, then the phone starts fresh as a new guest.
  `online.links()` (from `accounts:lookup`) says which methods the account has.
- **Test accounts** for store review: FREE `test.user@sunstone.pranta.dev` and
  PREMIUM `test.user.premium@sunstone.pranta.dev` (Patron). The password is in
  the private `../sunstone-api/CLAUDE.md`, never in this public repo. They're made
  by `../sunstone-api/manage-test-users.cs` (`create` resets them).
- Testing on the tablet: back up `files/` (save.json, online.json, outbox.json)
  first and restore it after, or the demo accounts pick up local runs.

## Android plugins

- `android-plugins/google-signin/` — Kotlin source of the Google sign-in plugin
  (Credential Manager → Google ID token). Build: from that folder,
  `JAVA_HOME="C:/Program Files/Java/jdk-17.0.2" ./gradlew --no-daemon copyAar`
  (needs a `local.properties` with `sdk.dir=C:/Users/pranta/AppData/Local/Android/Sdk`).
  The AAR lands in `addons/sunstone_google_signin/bin/` (committed so exports work
  without rebuilding it); the editor plugin there adds it and its Maven deps to
  the Gradle export.
  It also carries the display refresh-rate lock and **Play in-app updates**
  (`checkUpdate`/`startUpdate`/`completeUpdate`, app-update 2.1.0), driven by
  `scripts/app_updates.gd`: immediate when the build is below the server's
  `minBuild` (GAME_MIN_BUILD) or the release has priority 4–5, otherwise a
  flexible background download offered once a day, then "Restart to update"
  on the title. Only builds installed from Play see updates (test via an
  internal-testing track).
- **In-app review**: `addons/InappReviewPlugin` (Cengiz, 5.3), asked after a
  new best ≥ 500 m with 5+ runs, at most monthly and 3 times ever.
- **R8** shrinks and optimises release builds (not debug), without renaming
  (`-dontobfuscate`, so Crashlytics needs no mapping upload): the export plugin
  adds `minifyEnabled` to the Gradle template's release build type and copies
  `addons/sunstone_google_signin/sunstone-proguard.pro` (keeps Godot, our plugin
  and the AdMob plugin whole). Dex went 29 MB -> 7 MB. A new plugin that Godot
  calls by name needs a keep rule there. To test a release build on a device
  over a debug install, re-sign it with Godot's debug keystore (apksigner).
- Play's "deprecated edge-to-edge APIs" note points at
  `com.google.android.play.core.hsdp.service.HsdpShimActivity`, which comes from
  the AdMob SDK (`play-services-ads` 25.5.0 -> `com.google.android.play:hsdp`),
  not our code; left alone until Google updates it.
- The Play preset ships armeabi-v7a, arm64-v8a and x86_64 (the AAB splits per
  device); debug presets build arm64 only, for speed.
- Exports use the Gradle build (`android/build`, regenerated, gitignored).
- `addons/admob` (Poing Studios v5.1.0, only the core `ads` lib under
  `android/bin`) and `addons/GodotGooglePlayBilling` (3.3.0). Debug builds use
  Google's TEST ad units and test app id — never use live ad ids in development.
  `scripts/ads.gd` (consent → init → rewarded/interstitial, paced),
  `scripts/store.gd` (Play Billing; every purchase verified by the server).
  The server's `/config` switches ads on/off; the store (Play and App Store) is always open.
- **Live ad ids (never committed):** `ads_config.json` in the repo root
  (`{"android": {"rewarded", "interstitial", "rewarded_interstitial"}, "ios": {…}}`,
  shipped with exports) and the AdMob App IDs in `override.cfg` (`[admob]` /
  `general/android/app_id`, `general/ios/app_id`). Both gitignored. Without them,
  release builds show no ads. The editor ignores `override.cfg`, so
  `addons/sunstone_overrides` applies it during **release** exports only (never
  saved to project.godot); debug exports keep Google's test app id.
- Between runs (paced) the game offers a **rewarded interstitial** behind an intro
  page with the reward, a countdown and "No thanks" (AdMob policy), or falls back
  to a plain interstitial. `files/dev_ads_eager` skips the pacing for testing.

## iOS

Prepared on Windows and finished on a Mac: **`IOS.md`** is the handoff (what's
done, what to ask the owner, the steps). **On a Mac, first check for
`ads_config.json`, `override.cfg` and `.godot/export_credentials.cfg`, and ask the
owner to copy over any that's missing** (they live only on the Windows PC; see
the top of `IOS.md`). iOS uses StoreKit 2 and Sign in with
Apple through GodotApplePlugins (installed on the Mac, gitignored). Its classes
don't exist on Android, so `apple_store.gd` and `online.gd` `link_apple()` use
them **untyped via ClassDB**; never name them as types.

**Status:** iOS 1.4.1 (build 11) was submitted to App Review on 2026-11-13 with
all 8 in-app purchases (App Store Connect app id 6818707768). The iOS preset
keeps its own version (`[preset.2.options]` `application/short_version` and
`application/version`), apart from the Android presets. `config/name.ios="Sunstone"`
in `project.godot` is the iOS home-screen name. The Pass is Play only, so its shop
shelf is hidden on iOS (`GameUI.market_tabs`). iOS store art: `store/appstore/`.

## Release

- **Android 1.4.3 (code 11)** is the next Play release (AAB built 2026-11-24, which
  the owner uploads). It's the 11 languages above, checked on the A24 and the tablet
  in every language (dev_shots + dev_lang). Arabic needs
  `internationalization/rendering/root_node_layout_direction=1` (LTR) in
  project.godot. Otherwise Godot mirrors every hand-placed control for an RTL
  locale and the pages fall off-screen; text in labels still runs right to left.
  1.4.2 (code 10) has been live since Nov 16.
  Sent for review on 2026-11-24 (100% rollout, release notes in all 12 languages).
  Play's pre-review check now flags `android.hardware.screen.portrait`, the
  required feature Godot declares for portrait-only games ("restricting your
  app's availability"). It was ignored for 1.4.3: the supported-device count
  didn't change. Next release: declare it `required="false"` (export plugin
  manifest) so the check passes.
- **Android 1.4.2 (code 10)** was the release before: the Nina fix, the first
  run starting by itself, the jaguar lesson, the splash above, and layout fixes
  from a player report (Glyphs grid over its text on every screen; Records'
  deepest night, the Daily dusk day name, results headline and big distances,
  ranks, HUD banner vs pops: `UiKit.fit` shrinks a one-line label to its box;
  call it before setting the label's size, since a Label never sizes below its
  text). iOS stays on 1.4.1 (build 11).
- **The Nina fix (shipped on Play in 1.4.2).** Since 1.3.0 `themes.gd` asked
  the stores for `char_nina`, which exists nowhere (Play, the App Store and
  sunstone-api all use `sunstone_char_nina`), so Nina never got a price and
  couldn't be bought on Android either. Fixed in `ca634d6`, so far shipped on iOS
  only. To release it: bump `version/code` (9 or higher) and `version/name` in
  the three Android presets and `config/version` in `project.godot` (iOS is on
  1.4.1, so 1.4.1 keeps the two in step), export the AAB, put it on the internal
  test track, and on the tablet check Shop → Runners → Nina shows a price and a
  purchase goes through (the server grants `nina`), then promote it.
- `--export-release "Android Play" build/sunstone.aab` → signed AAB. Upload key:
  `C:\android-keys\sunstone\` (outside the repo; password in
  `.godot/export_credentials.cfg`, gitignored). Upload SHA-1
  `61:D9:FE:78:02:71:C8:1E:9C:4E:3A:1B:12:0C:A1:A0:2C:6D:32:96`.
- Release builds call `https://sunstone.pranta.dev` (debug: the LAN dev API).
- Store copy, Data safety / content rating answers, IAP product table and the
  release checklist: **`store/LISTING.md`**. Art: `store/screenshots/{phone,tablet-7in,tablet-10in}/`
  and `store/feature-graphic.png`. Promo video + YouTube thumbnail: `store/video/`
  (tools and recipe in `store/video/tools/`). Store listing experiment assets: `store/experiments/`
  (icon B: `python tools/make_icon_variant.py`). Regenerate with `python tools/make_store_art.py`
  from raw shots in `store/raw/{phone,tablet}/` (committed, same file names as
  `SHOTS` in the tool).
- Privacy policy, terms and refund policy: `legal/{privacy,terms,refund}.md` (shown in-game
  under Settings → Privacy & terms; host the same files for the stores).

## Assets

All generated: models in code, audio by `tools/make_audio.py`, icon by
`tools/make_icon.py`. Fonts: Dela Gothic One + Nunito (OFL, `assets/fonts/`).
The music loop is set in `assets/audio/music.wav.import` (`edit/loop_mode=2`).

## Ad mediation (shared AdMob account)
This app is part of the owner's shared AdMob account with mediation (Unity Ads, Liftoff,
and Open Bidding exchanges). Read `docs/AD_MEDIATION.md` before any ads work: it lists
this app's AdMob IDs, which ad units sit in the shared mediation groups, the app-ads.txt
rule, and how to add the Unity/Liftoff adapters.
