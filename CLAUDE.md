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
The hold-to-blaze version (1.0.x, ruleset 1) is in git history before the
`lanes` branch.

This repo is `sunstone-game`; its backend is the sibling repo `../sunstone-api`
(`G:\Personal\MyProjects\Sunstone\`). The game is a clean break from any
earlier project: no names, ids or assets carry over.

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
                        baked on a worker thread, split meshes + a drop MultiMesh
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
  tuning.gd             how hard the game is, set from the dashboard (Levels page)
  save_data.gd          versioned JSON save (+ .bak fallback)
  maya_calendar.gd      tzolk'in day names, UTC/local day keys, daily seeds
  glyphs.gd             the 24 glyphs (achievements), earned by nights/moves
  falls.gd              how each run ends: one keyframed fall per cause of death
  ads.gd / ads_admob.gd ad rules and rewards / the AdMob plugin half (loaded late)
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
tools/make_icon.py      launcher and store icons, adaptive layers
tools/make_splash.py    boot images and Android system splash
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
- **Scoring.** Keep `RULESET = 2`. The leaderboard accepts runs from before
  and after these control, collision and visibility adjustments together.
- **Touch.** One finger owns a gesture. One swipe commits one move. Use the
  dominant axis and 3%, 4.5% or 7% of the short side for Light, Normal or Firm.
  On release within 105 ms, a flick with dominant displacement at least 1.4×
  the other axis needs only 74% of that threshold. During a drag, defer a
  diagonal below 1.18× dominance until it reaches 1.5× the normal distance.
  A tap must finish under 0.30 s without a swipe, cancellation or drift beyond
  2.1% of the short side. Arrows/WASD and space are the keyboard equivalents.
- **Movement.** Lane centres are 2.5 m apart. The critically damped spring
  (`LANE_RATE = 35`) covers about 86% in 100 ms. Jump velocity is 8 m/s,
  gravity 26 m/s². Queue the next jump in the last 115 ms before landing
  (`JUMP_BUFFER`). Down slides for 0.65 s. In the air it sets vertical speed
  to at most `DIVE_V = -10.5` m/s and queues a slide on landing.
- **Flare.** Spend 0.15 light for 2.2 s with a 0.45 s cooldown. The light
  reaches an 11 m radius centred 8 m ahead. The sun meter marks the cost.
- **Camera.** A 1.1 s shoulder sweep leads to a width-preserving 52° camera
  4.85 m up and 6.1 m back, looking 8 m ahead. Follow 58% of lateral travel,
  anticipate 65% of the bend and lift by max(0.19 × height, height − 1.35 m).
  Smooth all three at rate 5/s. The lateral gap softens above 1.45 m and
  approaches 2.05 m during a double swipe.
- **Speed** 10 → 20 m/s (`Nights.speed`). Rows of road come about a second
  apart at the speed you'll have there (`world.gd _deal_until/_row`): stela or
  blades (1–2 lanes), low wall (jump), lintel (whole road, slide), pits over
  1–3 lanes (jump), sun-drop lines/arcs, jaguars, braziers. Every row leaves a
  way through. Each House weighs them by its `mix`.
- **Hits.** A head-on collision ends the run. A side clip resets the combo,
  costs 0.12 light and brings the pack close. Only a runner heading into the
  blocked lane bounces back to the previous lane. A runner already moving
  away continues the dodge. A second stumble within 6 s ends the run.
- **Light** drains 0.02/s (× House drain × Ember heart); a sun-drop +0.014
  (× Sun-drinker), a whole line +3 drops and 3× that light; close calls +0.01;
  dawn +0.35. **Sight** adds (8 + 14 × charge) × House ember / 2.05
  metres to the light radius. The shader clamps this depth to 8–30 m.
- **The pack** (`_step_pack`): three stone jaguars behind, out of view while the
  light is high, closer as it dims, at the heels after a stumble; a flare turns
  them to stone and they fall back; at zero light they catch you. They run the
  same road (round stelae, over walls/pits, under lintels: `World.occupant`).
- **Jaguars ahead.** In darkness, reserve a clear crossing into the runner's
  current lane before a 0.68 s crouch. A roar (2.5 s cooldown), paw and
  filling ring announce the landing. A dodge never moves the target.
  Allow only one warning or leap at a time. Keep a partner within 5 m
  of that launch on the curb while the first cat is on the road.
  Skip attacks without enough approach time. Light or a dash interrupts
  the crouch. The 0.40 s leap always lands and has no midair hits.
  On the road a cat advances in darkness and freezes in light. Frozen cats
  remain obstacles. Patience prolongs the freeze. Project hazard markers
  after the camera update. The overlay ignores input.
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
- **Every page has an X.** `GameUI._modal(height, dim, close)` draws it and the back button
  presses it (`close_modal`); pass `close` when closing means more than hiding.
  `dev/check_analytics.gd` checks each page has one that works, with no text under it.
- **Analytics and crashes.** `online.track(name, props)` is the one way to count
  something. It goes to our server (the dashboard, sunstone-api `dashboard/`) and to
  Firebase (`firebase.gd`, plugin `logEvent`/`setUser`/`setUserProperty`/`crashLog`/
  `setCrashKey`/`recordError`).
  - **Screens and taps count themselves.** `GameUI.SCREENS` names every page
    (`screen_open` with the screen before and the seconds there); `UiKit.tapped` reports
    every button (`tap`). A new page needs a line in SCREENS, a new button an `id`
    (English snake_case, never translated).
  - **Names are shared with the server**: its reports read `ad_watch`, `ad_offer`,
    `ad_show`, `ad_revenue`, `shop_open`, `purchase_start`, `purchase_result`,
    `market_buy`, `boost_buy`, `screen_open`, `game_error`, `run_feel`, `run_quit`. Rename both sides together.
  - **To Analytics** an event goes as Google's own where there is one
    (`Firebase.standard`: `screen_view`, `level_start/end`, `post_score`,
    `tutorial_begin/complete`, `earn/spend_virtual_currency`, ...). `OURS_ONLY` events
    don't go: AdMob and Play report those themselves. User properties come from
    `game.gd _describe_player`.
  - **Crashlytics** gets every event as a breadcrumb, keys (screen, mode, road_seed,
    died_of, ...) and Godot errors as non-fatals (a `Logger`; each place once a session,
    at most 25). The same errors reach our server as `game_error`, on iOS too.
  - Events wait in `user://events.json` when the server can't be reached. Every call
    to our server carries `X-Sunstone-Client` (version, build, device, session).
  - `dev/check_analytics.gd` checks all of it against a pretend server.
  The first-launch funnel is `app_open` → `title_shown` → `howto_open` / `lesson` →
  `run_start` → `run_end`. Native crashes are Crashlytics NDK's. **Release builds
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
- **Startup** (Dec 2026): `boot.gd` loads `main.tscn` on another thread; the
  title waits only for the road behind him (`world.finish_near`) and the full-detail
  runner. Sounds load in the background, letters warm up one size a frame after the
  splash, and `_warm_up()` does the rest (chase meshes, jaguar, bat, store, push,
  review). Keep it so: **nothing loaded at launch may name an AdMob plugin class**
  (only `ads_admob.gd` does; it was a large share of script loading). Debug builds log
  `[boot] <step> at <ms>`. Icon tap to title, measured from screen recordings (debug
  builds, Dec 22 2026): Tab A9 5.0 s -> 3.7 s, A24 5.3 s -> 3.8 s. About 2 s of what's
  left is Android and Godot starting, before our first scene. iPhone not measured.
- **Deaths** (`falls.gd`, `game.gd` "falls"): each cause has its own fall (trip,
  stela, lintel, blades, statue, pounce, pack, dark, pit): keys for the body, metres
  along and up, squash, plus knocks (sound, dust), when his eyes shut and the
  camera's place. A new cause needs an entry in `Falls.BY_CAUSE`. `_end_fall()` and
  `runner.stand()` put everything back. `dev/check_motion.gd` plays them all.
- **Watch ads** (`GameUI._ad_button`): every ad the player chooses goes through it. It
  always says "Watch ad" with a screen icon, shows loading / none, and pays only for
  an ad watched to the end. Placements: `second_wind`, `double_drops` (results),
  `free_drops` (60 sun-drops; title, shop, results; 5 a day), `free_boost` (shop; 3 a
  day), `trial` (any look for a day, `save.trial`, this phone only),
  `double_offering`, `double_glyph`.
- **Second wind**: once per run — rise past what ended it, nearby jaguars gone,
  light ≥ 0.6, 1.5 s shield.
- **Difficulty from the dashboard** (`tuning.gd`, since 2.1.0): the numbers above are the
  game as built. `/config` sends `tuning` (free runs) and `daily` (today's daily dusk,
  fixed at midnight UTC so the road stays the same for everyone), each a numbered set of
  what differs. Read a number through `Tuning.mul()` / `number()` where it's used; add a
  knob in `Tuning.KNOBS` **and** `sunstone-api` `Config/GameSettings.cs` with the same
  name, default and limits (an API test compares them). A set takes effect on the next
  road, never mid-run. Every run is sent with its set, the House it ended in and the
  seconds in each. `dev/check_tuning.gd` proves that set 0 is the game as built
  (`dev/road_as_built.txt`; a deliberate change to the road needs new hashes) and that
  every extreme stays passable.
- **"How was that run?"** (`GameUI._ask_feel`) sits above the results after the third run,
  then every `feelEvery` runs: `run_feel`. Leaving from the pause page is `run_quit`.
- **Offerings** open by themselves on the title once each local day until taken
  (`game.gd _offer_the_day`, `save.offering_shown`): `offering_auto`.

## The look

- `codex.gd` uses a fixed sun with continuous shading, warm rim light on
  characters, walnut-to-plum inverted hull outlines and a contact shadow.
  The world keeps its pigment in warm twilight. A screen-fixed grain
  covers the scenery. Glowing objects and ink also fade into the distance.
- The stone and up to eight braziers soften the haze locally. For clamped
  sight depth d the haze eases in from 5 + 0.36d to 25 + 0.66d metres.
  Its maximum weight is 0.86 in unlit areas. A separate distance fade
  covers the far horizon. Keep gameplay light tests in `_is_lit` independent.
- Beveled paving, lane inlays and paired wayposts share chunk meshes.
  Jump the up chevrons, duck the down chevrons and dodge guardian masks.
  Winter uses pearl paving. Camera-facing particles fade on approach.
- The gradient and ridges use an Environment sky. Mid and far scenery use
  the same lighting without a second ink pass. Paired wayposts appear on
  eligible alternate chunks. A viewport draws the HUD glyph sheet once.
- The title and shop use full-detail runners. Switch to the chase meshes
  72% through the opening sweep. A waiting jaguar beyond 18 m uses a
  shared rigid mesh until it comes closer or begins a warning.
- Cache runner geometry separately from each runner's facial expressions.
  Include the gear token in the torso cache key. `dev/check_motion.gd`
  covers outfits, gesture ownership, lane changes, jumps, slide clearance,
  jaguar warnings, lighting and camera framing.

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
- **Check:** `dev/check_languages.gd` opens every page in Arabic and lists what is still
  English; with `-- hi` (any language) it lists paragraphs that outgrow their room. Run it
  for all of them after adding text. (Until 2.1.0 How to play, the settings switches,
  Records and the Ranks tabs were English everywhere.)
- **Fitting text:** `UiKit.wrapped` with a height shrinks to it and evens out the tall
  lines of Arabic, Hindi and Bengali. `GlyphButton` shrinks its text to fit the button. Other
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
  given House (derive House boundaries from `Nights.house_starts(n)`).
  `files/dev_noflare` stops the autopilot blazing for jaguars.
- The Godot console wrapper can hang after an export finishes: wait for the APK
  timestamp to change, then stop the wrapper. Gradle sometimes takes ~10 min.
- **Renderer:** Android uses the Compatibility renderer (`rendering_method.mobile`).
  On the Tab A9 (Mali-G57) the Mobile renderer's fixed post-process cost alone
  is ~9 ms; Compatibility targets 60 fps. Verify pacing with
  `dumpsys SurfaceFlinger --latency '<SurfaceView layer>'` — every interval
  should be one vsync.
- **Dev switches:** `files/dev_pages` opens every page in turn and logs `[page] <name>`
  (for screenshots); `files/api_base` holds another server's address, e.g. a test API
  over `adb reverse`; `files/dev_light` (e.g. `0.3`) sets the starting light;
  `files/dev_untaught` shows every hint again; `files/dev_pack` keeps the pack
  at his heels. `files/dev_video` plays the promo-video sequence by itself
  (see `store/video/tools/README.md`). Debug builds log `[coach]` lessons and deaths (for scripted
  first-run checks).
- **Perf switches** (dev). While autopilot runs, logcat prints fps and the
  maximum frame delta, draw calls and primitives for each two-second window.
  Read `peak_draws` and `peak_prims` for budgets. The `draws` and `prims`
  fields sample a single frame. Flag files in `files/` toggle features without a rebuild.
  `perf_nomsaa`, `perf_noui`, `perf_noworld`, `perf_nograin`, `perf_novsync`,
  `perf_scale` (contents = 3D scale). Budget on the Tab A9: a locked 60 at
  at most 300 draws and 90k primitives. Measure continuous runs through
  400–500 m separately from scripted House resets.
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
  `files/dev_ads` turns the test ads on when the dev API isn't running;
  `files/dev_death` (a cause, as in `Falls.BY_CAUSE`) ends every run 25 m in that way.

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

- **2.1.0 (build 16 on both), Android sent for Play review 2026-12-31 (100% rollout), iOS still to build**: counts every
  screen, tap, setting, ad and purchase step for the new dashboard; proper Firebase
  Analytics and Crashlytics; an X on every page; the day's Offerings opening by
  themselves; Meet the developer; difficulty from the dashboard; the last English texts
  translated; the dashboard's live switches (`/config`: adOffers,
  adFreeRuns, adMinGapSeconds, firstRunAuto, reviewPrompt). Deploy sunstone-api first.
  The build number is in `project.godot` (`config/build`) and every export preset.
- **2.0.2 (build 15 on both)**: faster startup, nine deaths, more "Watch ad" offers.
  Android AAB built 2026-12-22 for the owner to upload (release notes in all 12
  languages: `store/release-notes/2.0.2.txt`). Android skipped 2.0.1. iOS 2.0.2 (15)
  IPA built on the Mac on 2026-12-25 and sent to App Review that day (2.0.1 was live
  by then).
- **2.0.1 (build 14 on both)**: the winged-sun Android notification icon
  (`tools/make_notification_icon.py`). iOS 2.0.1 (14) IPA built on the Mac on
  2026-12-17 and sent to App Review that day; approved and released. The Android AAB is still to be built on Windows.
- **2.0.0 (build 13 on both Android and iOS; keep the two build numbers equal
  from now on)**: the redesign (new runner, road, sky, HUD, icon and splash;
  jaguar attack, haze and stumble changes listed under Rules of the run).
  Android AAB sent for Play review on 2026-12-17 (100% rollout, release notes
  in all 12 languages: `store/release-notes/2.0.0.txt`), together with the new
  icon, screenshots and feature graphics for all 12 listing languages
  (`store/LISTING.md`). Merged to master and pushed. iOS steps:
  `IOS.md` → 2.0.0.
- **Android 1.4.3 (code 11)** was the Play release before (AAB built 2026-11-24, which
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
  release checklist: **`store/LISTING.md`**. Art, per Play listing locale:
  `store/screenshots/<locale>/{phone,tablet}/NN.jpg` and `feature.png`
  (the tablet set goes in both the 7- and 10-inch slots). Promo video + YouTube thumbnail: `store/video/`
  (tools and recipe in `store/video/tools/`). Store listing experiment assets: `store/experiments/`
  (icon B: `python tools/make_icon_variant.py`). Regenerate with `python tools/make_store_art.py [locale ...]`
  from raw shots in `store/raw/<locale>/{phone,tablet}/` (committed) and the
  captions in `store/captions.json`. The text is laid out by headless Chrome.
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
