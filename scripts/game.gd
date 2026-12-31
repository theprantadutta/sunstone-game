extends Node3D
## Sunstone — carry the sun through Xibalba. Owns the state machine (title →
## running → dying → results), the run itself (three lanes: swipe to move,
## jump and slide, tap to flare), the light, the jaguars and bats, the camera,
## and hands numbers to the UI.
##
## The thumb rests between moves. Swipes dodge: left and right change lane, up
## jumps low walls and pits, down slides under lintels. A tap flares the
## Sunstone — its light thrown far down the road, the jaguars frozen to stone —
## but each flare spends light, and light is all that keeps the dark away.
## Hitting a danger head-on ends the run.

enum State { TITLE, RUNNING, PAUSED, DYING, OFFER, RESULTS }

## The rules a run is played by, sent with it (sunstone-api RunRules): 1 was
## hold to blaze, 2 is the lanes. Bump it when old scores stop being comparable.
const RULESET := 2
const START_S := -3.0
const DRAIN := 0.02 ## light per second
const FLARE_COST := 0.15 ## light a flare spends
const FLARE_TIME := 2.2 ## seconds a flare burns
const FLARE_CD := 0.45 ## seconds before the next flare
const FLARE_R := 11.0 ## metres of light at the height of a flare...
const FLARE_AHEAD := 8.0 ## ...centred this far down the road
const GLOW := 2.1 ## the stone's own light, times the House's ember radius
const LANE_RATE := 35.0 ## about 86% of a lane after 100 ms
const JUMP_BUFFER := 0.115 ## seconds before a landing
const JUMP_V := 8.0 ## m/s up: a 1.2 m, 0.6 s leap
const GRAVITY := 26.0
const DIVE_V := -10.5 ## at most 105 ms to descend from the apex
const SLIDE_T := 0.65
const WALL_CLEAR := 0.5 ## feet higher than this clear a low wall
const STUMBLE_LIGHT := 0.12 ## light lost when he clips something
const RUNNER_HALF := 0.35 ## half his width, for clipping
const DASH_M := 300.0 ## the head start: metres the sun carries him...
const DASH_MUL := 2.6 ## ...at this many times his speed...
const DASH_Y := 3.1 ## ...this high, over every stela and lintel
const DROP_LIGHT := 0.014 ## a sun-drop keeps the stone burning, barely
const DAWN_GIFT := 0.35 ## light the sunrise gives back
const DROP_R := 0.85
const CATCH_R := 0.75
const JAG_CREEP := 3.0 ## m/s, a jaguar in the road coming at you
const JAG_WARN := 0.68 ## seconds to sidestep or flare before the leap
const JAG_LEAP := 0.4 ## seconds a jaguar is in the air, curb to lane
const SIGHT_MIN := 8.0 ## metres past the light he sees even with a dying stone...
const SIGHT_LIGHT := 14.0 ## ...and this much more with a full one
const PACK_FAR := 13.0 ## metres behind: out of sight
const PACK_NEAR := 1.9 ## right at his heels, in view
const PACK_CATCH := 0.7
const BAT_SPEED := 7.3
const BAT_STEAL := 0.2
const BAT_HIT_R := 0.75
const AMB_FULL := 60.0 ## radius of daylight: the whole screen
const STRING_BONUS := 3 ## extra sun-drops for taking a whole trail
## What drifts in the air of each House: colour, fall speed (+ rises), size.
const MOTES := {
	"jungle": [Color("#FFE08A"), 0.05, 0.09], "jaguars": [Color("#FFC860"), 0.05, 0.09],
	"bats": [Color("#C9A0FF"), 0.0, 0.08], "gloom": [Color("#C8CCD8"), -0.15, 0.07],
	"knives": [Color("#FF8A6A"), 0.1, 0.06], "cold": [Color("#FFFFFF"), -0.9, 0.08],
	"fire": [Color("#FFA040"), 0.9, 0.07],
}
const CAM_UP := 4.85
const CAM_BACK := 6.1
const CAM_AHEAD := 8.0
const SWIPE_MIN := [0.03, 0.045, 0.07] ## of the screen's short side, a swipe at each sensitivity (light, normal, firm)
const TAP_MAX_T := 0.3 ## seconds: a touch shorter than this, that didn't swipe, flares
const NIGHT_BG := Color("#523348")
const DUSK_BG := Color("#CB8B72")
const DAWN_BG := Color("#D7AC81")

var state := State.TITLE

var world: World
var runner: RunnerModel
var camera: Camera3D
var ui: GameUI
var online: Online
var ads: Ads
var store: Store
var review: InappReview
var updates: AppUpdates
var push: Push
var sfx: Sfx
var save := SaveData.new()

# --- the run ---
var s := START_S ## metres along the road
var x := 0.0 ## world x (across)
var y := 0.0 ## height, only while falling
var vy := 0.0
var speed := 0.0
var distance := 0.0
var coins := 0 ## sun-drops this run
var light := 1.0 ## the Sunstone's charge, 0..1
var blaze := 0.0 ## how much of a flare is burning, 0..1
var light_r := 2.0 ## metres of light around him right now
var amb := AMB_FULL ## daylight radius (dusk and dawn)
var daily_key := "" ## set while running the daily dusk ("yyyy-mm-dd")
var death_cause := ""
var _run_flares := 0 ## how many times he flared
var _jumps := 0
var _slides := 0
var _stumbles := 0
var _stumbled_on := {} ## kind of danger → times he clipped one
var _house_id := "dusk" ## the House he is in
var _house_time := {} ## House → seconds in it this run
var _lane := 0 ## the lane he's in or heading for: −1, 0, 1
var _lane_from := 0 ## the lane he left (a clip sends him back)
var _u := 0.0 ## metres across the road, easing toward his lane
var _slide_t := 0.0
var _flare_t := 0.0
var _flare_cd := 0.0
var _stumble_t := 99.0 ## seconds since the last stumble
var _light_c := Vector3.ZERO ## the centre of his circle of light
var _sight := 1000.0 ## metres past which the night swallows the road
var _pack := PACK_FAR ## how far behind him the jaguar pack runs
var _pack_nodes: Array[JaguarModel] = []
var _pack_u: Array[float] = [] ## each cat's place across the road, eased
var _pack_caught := false
var _dash_to := 0.0 ## > 0 while the head start carries him: where it ends
var _head_start := 0.0 ## metres the head start carried him this run
var _run_time := 0.0
var _second_wind_used := false
var _shield_t := 0.0
var _fell := false
var _caught := false
var _recovered := false ## nearly went out, then lit up again
var _was_low := false
var _death_t := 0.0
var _x_vel := 0.0
var _x_vel_s := 0.0 ## smoothed: what his heading and lean follow
var _yaw := 0.0
var _lean := 0.0
var _attraction := 0.0 ## how much the bats want you
var _house_key := ""
var _hints := {}
var _coach := "" ## the move being taught right now (time runs slow until it's made)
var _act_t := -9.0 ## when he last moved, jumped or slid (close calls)
var _close := 0 ## close calls this run
var _combo := 0 ## close calls in a row without a stumble
var _growl_cd := 0.0
var _jags: Array[Dictionary] = [] ## {node, pos, frozen, linger}
var _bats: Array[Dictionary] = [] ## {node, rel, vel, gone, flee, life}
var _lights := PackedVector4Array()
var _strings := {} ## trail id → drops taken from it
var _motes: CPUParticles3D
var _sparks: Array[CPUParticles3D] = []
var _spark_index := 0
var _mote_set := ""
var _shadow: MeshInstance3D
var _halo: MeshInstance3D
var _halo_mat: StandardMaterial3D
var _env: Environment
var _cam_x := 0.0
var _cam_lift := 0.0
var _cam_turn := 0.0
var _title_t := 0.0
var _intro_t := 1.0
var _shake := 0.0
var _time := 0.0

# --- touch ---
var _touch_index := -1
var _touch_from := Vector2.ZERO ## where the current swipe began
var _touch_t0 := 0.0
var _swiped := false
var _tap_possible := false
var _jump_queued := false
var _lane_velocity := 0.0
var _next_pulse := 0.0
var _slide_queued := false

## Dev-only: `-- --autopilot` (or `files/autopilot` on a device) plays by itself.
var _autopilot := OS.get_cmdline_user_args().has("--autopilot") or FileAccess.file_exists("user://autopilot")
## Dev: `files/dev_noflare` — the autopilot never flares.
var _dev_noflare := FileAccess.file_exists("user://dev_noflare")
## Dev: `files/dev_untaught` — every hint shows again, as for a new player.
var _dev_untaught := FileAccess.file_exists("user://dev_untaught")
## Dev: `files/dev_pack` — the pack runs at his heels the whole run.
## `files/dev_ads`: Google's test ads without the server; `files/dev_death`: a cause
## of death to play 25 m into every run (debug builds).
var _dev_ads := OS.is_debug_build() and FileAccess.file_exists("user://dev_ads")
var _dev_death := FileAccess.get_file_as_string("user://dev_death").strip_edges() if OS.is_debug_build() and FileAccess.file_exists("user://dev_death") else ""
var _dev_pack := FileAccess.file_exists("user://dev_pack")
## Dev: `files/dev_start` holding metres starts every run that far along.
var _dev_start := FileAccess.get_file_as_string("user://dev_start").to_float() if FileAccess.file_exists("user://dev_start") else 0.0
var _auto_cd := 0.0
## Profiling: a build with the "profile" feature (export preset "Android
## Profile") — or `files/profile_tour` on a debug build — tours every screen
## and runs through every House by itself, printing frame stats per phase
## ("[profile] ..." in logcat). The runner can't die during the tour.
var _tour := OS.has_feature("profile") or FileAccess.file_exists("user://profile_tour")
var _invincible := false
## Dev: `files/dev_shots` stages the store screenshots one by one (default
## look, no event, can't die), freezing each and printing "[shot] name" so
## the host can screencap it. The save is never touched.
var _shots := FileAccess.file_exists("user://dev_shots")
## Dev: `files/dev_video` plays the promo-video sequence (title, every House,
## the pack, dawn, the shop) by itself, printing "[video] name" at each cut.
var _video := FileAccess.file_exists("user://dev_video")
## Dev: `files/dev_pages` opens every page and dialog in turn, printing "[page] name"
## for the host to screencap (with `files/dev_lang`, in any language).
var _pages := OS.is_debug_build() and FileAccess.file_exists("user://dev_pages")
var _force_blaze := -1.0 ## >= 0 holds a flare at that strength (shots)
var _tour_seed := 0 ## the tour plays the same road every time
var _page_scaled := false
var _render_scale := 1.0
var _dev_scaled := false ## a perf_* flag file owns the 3D scale and MSAA
var _ph := ""
var _ph_frames := 0
var _ph_time := 0.0
var _ph_max := 0.0
var _ph_j20 := 0
var _ph_j33 := 0
var _ph_draws := 0.0
var _ph_prims := 0.0
var _ph_proc := 0.0
## What happened in a frame, so a slow one can say why ("[spike]" lines).
var _events: PackedStringArray = []
var _prev_events: PackedStringArray = []
var _attached_seen := 0
var _fps_t := 0.0
var _prof_n := 0
var _prof_draws := 0
var _prof_prims := 0
var _prof_max_dt := 0.0
var _prof_jit := 0.0 ## biggest frame-to-frame twist of his body (rad)
var _prof_last_rot := Vector3.ZERO

func _ready() -> void:
	save.load_from_disk()
	GameUI.apply_language(save.lang)
	# Dev: files/dev_lang (e.g. "hi") shows the game in that language, for screenshots.
	if OS.is_debug_build() and FileAccess.file_exists("user://dev_lang"):
		GameUI.apply_language(FileAccess.get_file_as_string("user://dev_lang").strip_edges())
	# The road first: it bakes on the worker threads while the rest is built.
	Themes.choose_event("")
	Tuning.load_saved()
	Tuning.use("", save.runs)
	world = World.new()
	add_child(world)
	world.chunk_added.connect(_on_chunk)
	world.reset(randi(), false)
	_road_dealt = true
	online = Online.new()
	add_child(online)
	online.firebase = Firebase.new()
	add_child(online.firebase)
	online.firebase.error_caught.connect(func(message: String, where: String):
		online.track("game_error", {"where": where, "message": message, "screen": ui.screen if ui else ""}))
	ads = Ads.new()
	add_child(ads)
	ads.happened.connect(online.track)
	store = Store.new()
	add_child(store)
	updates = AppUpdates.new()
	add_child(updates)
	updates.happened.connect(online.track)
	online.config_loaded.connect(func(c: Dictionary):
		ads.offers_on = c.get("adOffers", true)
		ads.first_runs_free = int(c.get("adFreeRuns", 3))
		ads.min_gap_seconds = float(c.get("adMinGapSeconds", 180))
		ads.configure(c.get("adsEnabled", false) or _dev_ads, int(c.get("interstitialEveryRuns", 4)), save.has_entitlement("no_ads"))
		updates.set_min_build(int(c.get("minBuild", 0)))
		# The server may switch a seasonal event on or off.
		Tuning.receive(c)
		ui.feel_every = int(c.get("feelEvery", 5))
		var before := Themes.event_id()
		Themes.choose_event(str(c.get("event", "")))
		if Themes.event_id() != before and state == State.TITLE:
			_spawn_runner()
			_go_title())
	if _dev_ads: # without waiting for the server
		get_tree().create_timer(2.5).timeout.connect(func(): ads.configure(true, 4, false))
	_boot_lap("services")
	_make_environment()
	_make_halo()
	_make_motes()
	_boot_lap("sky and particles")
	_spawn_runner()
	_boot_lap("runner")
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 52.0
	camera.near = 0.3
	camera.far = 140.0
	add_child(camera)
	sfx = Sfx.new()
	add_child(sfx)
	sfx.apply_settings(save)
	ui = GameUI.new()
	add_child(ui)
	ui.run_pressed.connect(_start_run)
	ui.daily_pressed.connect(_start_daily)
	ui.looks_changed.connect(_spawn_runner)
	# Signed out or deleted: a fresh save, then a new guest.
	ui.account_reset.connect(func():
		ads.no_ads = save.has_entitlement("no_ads")
		_spawn_runner()
		if state == State.TITLE:
			ui.show_title(save)
		online.start(save))
	ui.dash_pressed.connect(_dash)
	ui.second_wind_accepted.connect(_second_wind)
	ui.second_wind_by_ad.connect(func(): _second_wind(true))
	ui.second_wind_declined.connect(func():
		if state == State.OFFER:
			_finish_run())
	ui.pause_pressed.connect(_pause)
	ui.resume_pressed.connect(_resume)
	ui.home_pressed.connect(func():
		if state == State.RESULTS:
			_leave_results(_go_title)
		else:
			if state == State.PAUSED: # gave up on this run
				online.track("run_quit", {"mode": "daily" if daily_key != "" else "free", "distance": int(distance), "seconds": int(_run_time),
					"house": _house_id, "tuning": Tuning.version, "runs": save.runs})
			_go_title())
	ui.again_pressed.connect(func(): _leave_results(_restart))
	ui.settings_changed.connect(_on_settings_changed)
	ui.back_requested.connect(_on_back)
	ui.setup(save, online, ads, store)
	push = Push.new()
	add_child(push)
	ui.push = push
	push.changed.connect(func():
		# The Settings page shows the switch: redraw it with the answer.
		if ui._settings and is_instance_valid(ui._settings) and ui._settings.visible:
			ui._open_settings())
	updates.downloaded.connect(ui.show_update_ready)
	ui.update_pressed.connect(updates.restart_into_update)
	ui.set_flare_cost(_flare_cost() + 0.03)
	_boot_lap("UI")
	store.products_changed.connect(func():
		ads.no_ads = save.has_entitlement("no_ads")
		_describe_player())
	# Signed in to another account (or linked one): what it owns, its looks.
	online.account_changed.connect(func():
		_describe_player()
		store.restore_owned()
		ads.no_ads = save.has_entitlement("no_ads")
		if state == State.TITLE:
			_spawn_runner()
			ui.show_title(save))
	# Progress from another phone arrived: show it.
	online.save_merged.connect(func():
		if state == State.TITLE:
			_spawn_runner()
			ui.show_title(save))
	# First-launch funnel: open → title → (how to play) → lessons → first run.
	# Queued now, sent once the guest session exists.
	save.launches += 1
	save.save_to_disk()
	_describe_player()
	online.track("app_open", {"launches": save.launches, "runs": save.runs,
		"version": str(ProjectSettings.get_setting("application/config/version", ""))})
	online.start(save)
	if FileAccess.file_exists("user://perf_noui"):
		ui.visible = false
	if FileAccess.file_exists("user://perf_noworld"):
		world.visible = false
	_dev_perf_flags()
	_apply_graphics()
	if not FileAccess.file_exists("user://perf_hz"):
		_lock_refresh()
	_go_title()
	_boot_lap("title")
	_launch()
	if _shots:
		_run_shots()
	elif _video:
		_run_video()
	elif _tour:
		_run_tour()
	elif _pages:
		_run_pages()
	elif _autopilot:
		get_tree().create_timer(1.5).timeout.connect(_start_run)

## The splash flies into the title; a brand-new player (no run yet) then goes
## straight into their first run, where the lessons teach each swipe. Most
## first launches used to stop at the title without pressing Run.
const FIRST_RUN_BEAT := 0.7 ## seconds on the title first, to see the wordmark
var _left_at := 0.0 ## when the player last left the app; 0 while they're here
var _back_ms := 0 ## and came back (ticks)
var _run_frames := 0 ## frames drawn this run, and how long they took: its fps
var _run_ms := 0.0
var _first_run_armed := false ## a touch on the title before the beat cancels it

func _launch() -> void:
	# (Taps, screens and errors are tracked where they happen; see GameUI.SCREENS.)
	var first := save.runs == 0 and not (_pages or _shots or _video or _tour or _autopilot)
	_first_run_armed = first
	await ui.play_splash()
	_title_ready = true
	_boot_lap("ready to play")
	_warm_up()
	if not first:
		return
	await _wait(FIRST_RUN_BEAT)
	if _first_run_armed and online.config.get("firstRunAuto", true) and state == State.TITLE and daily_key == "" and not ui.page_open():
		_first_run_armed = false
		online.track("first_run_auto", {})
		_start_run()
	_first_run_armed = false

const OFFERING_BEAT := 1.2 ## seconds on the title before the day's gift opens
var _title_ready := false ## the splash is over
var _offer_look := 0.0

## The temple's gift opens by itself on the title, once each day, until it's
## taken: after a cold start, after a run, or when a new day begins while the
## game waits. Behind the icon alone, most players never found it.
func _offer_the_day(delta: float) -> void:
	_offer_look += delta
	if _offer_look < 0.4:
		return
	_offer_look = 0.0
	if not _title_ready or _title_t < OFFERING_BEAT or save.runs < 1 or ui.page_open() \
			or _shots or _tour or _video or _pages or _autopilot:
		return
	var today := MayaCalendar.today_local()
	if not save.offering_ready(today) or save.offering_shown == today:
		return
	save.offering_shown = today
	save.save_to_disk()
	online.track("offering_auto", {"day": save.offering_day + 1})
	ui._open_offerings()

## What kind of player this is, on every Analytics event and crash report.
func _describe_player() -> void:
	online.firebase.describe({
		"account": "guest" if online.is_guest() else "signed_in",
		"payer": "patron" if save.entitlements.has("patron") else ("no_ads" if save.entitlements.has("no_ads") else "no"),
		"sunstone_pass": "yes" if save.has_pass() else "no",
		"runs_band": _band(save.runs, [0, 1, 3, 10, 30, 100]),
		"best_band": _band(save.best, [0, 250, 500, 1000, 2000, 5000]),
		"game_language": TranslationServer.get_locale(),
		"battery_saver": "on" if save.saver else "off",
		"runner": save.character,
		"season": Themes.event_id() if Themes.event_id() != "" else "none",
	})

## Which step of [steps] a number has reached: 12 in [0, 1, 3, 10, 30] is "10+".
static func _band(n: int, steps: Array) -> String:
	var at := 0
	for v: int in steps:
		if n >= v:
			at = v
	return "%d+" % at

## Debug builds log where the launch goes ("[boot] ..." in logcat).
func _boot_lap(what: String) -> void:
	if OS.is_debug_build():
		print("[boot] %s at %d ms" % [what, Time.get_ticks_msec()])

## Everything the title itself doesn't need, a piece a frame once it's up: the
## first encounter must never build a whole animal on a gameplay frame.
func _warm_up() -> void:
	var frame := get_tree().process_frame
	while runner.build_chase_part():
		await frame
	var sentinel := JaguarModel.new()
	sentinel.scale = Vector3.ONE * 1.15
	add_child(sentinel)
	sentinel.frozen = true
	_drop_jaguar(sentinel)
	await frame
	sentinel.set_distant(true)
	await frame
	var bat := BatModel.new()
	add_child(bat)
	bat.queue_free()
	await frame
	store.setup(online, save)
	await frame
	push.setup(online, save)
	await frame
	review = InappReview.new()
	add_child(review)
	review.review_info_generated.connect(func(): review.launch_review_flow())
	_boot_lap("warm")

# ------------------------------------------------------------- states ---

var _road_dealt := false ## _ready has already started the first road

## [whole] false (the title) waits only for the road behind him, which is all
## that camera sees; the rest joins over the next frames.
func _reset_run(whole := true) -> void:
	for j in _jags:
		_drop_jaguar(j.node)
	_jags.clear()
	if not _road_dealt:
		_jag_queue.clear()
	for b in _bats:
		b.node.queue_free()
	_bats.clear()
	if not _road_dealt:
		if Tuning.stale(daily_key, save.runs):
			world.settle()
			Tuning.use(daily_key, save.runs)
			ui.set_flare_cost(_flare_cost() + 0.03)
		world.reset(MayaCalendar.seed_for(daily_key) if daily_key != "" else (_tour_seed if _tour_seed != 0 else randi()), whole)
	_road_dealt = false
	if not whole:
		world.finish_near(4.0)
	s = START_S
	x = 0.0
	y = 0.0
	vy = 0.0
	speed = 0.0
	distance = 0.0
	coins = 0
	light = FileAccess.get_file_as_string("user://dev_light").to_float() if FileAccess.file_exists("user://dev_light") else 1.0
	blaze = 0.0
	amb = AMB_FULL
	death_cause = ""
	_run_flares = 0
	_jumps = 0
	_slides = 0
	_stumbles = 0
	_house_time = {}
	_house_id = "dusk"
	_stumbled_on = {}
	_lane = 0
	_lane_from = 0
	_u = 0.0
	_lane_velocity = 0.0
	_jump_queued = false
	_next_pulse = 0.0
	_slide_t = 0.0
	_slide_queued = false
	_flare_t = 0.0
	_flare_cd = 0.0
	_stumble_t = 99.0
	_pack = PACK_FAR + 6.0
	_pack_caught = false
	_dash_to = 0.0
	_head_start = 0.0
	_sight = 1000.0
	_run_time = 0.0
	_second_wind_used = false
	_shield_t = 0.0
	_fell = false
	_caught = false
	_recovered = false
	_was_low = false
	_x_vel = 0.0
	_x_vel_s = 0.0
	_yaw = 0.0
	_lean = 0.0
	_attraction = 0.0
	_house_key = ""
	_strings.clear()
	_clear_pickups()
	_hints.clear()
	_end_coach()
	_jump_at = 0.0
	_slide_hold = 0.0
	_close = 0
	_combo = 0
	_act_t = -9.0
	_touch_index = -1
	_cam_x = 0.0
	_cam_lift = 0.0
	_cam_turn = 0.0
	_shake = 0.0
	_end_fall()
	runner.stand()
	runner.rotation = Vector3.ZERO
	runner.raise = 0.0
	for n in _pack_nodes:
		n.visible = false

func _go_title() -> void:
	# Also catch an event received during a run without recolouring it mid-stride.
	if _sky_event != Themes.event_id():
		_build_sky()
	get_tree().paused = false
	daily_key = ""
	_reset_run(false)
	state = State.TITLE
	runner.use_chase(false)
	_title_t = 0.0
	_set_motes("jungle")
	runner.pose = RunnerModel.Pose.IDLE
	_place_runner()
	# A look lent for a day goes back when its day is over.
	if save.check_trial():
		save.save_to_disk()
		_spawn_runner()
	ui.show_title(save)
	sfx.play_music()
	# After the second run, once: a reminder at dusk?
	if push and push.available() and not save.push_asked and save.runs >= 2 and not _shots and not _tour and not _video:
		save.push_asked = true
		save.save_to_disk()
		get_tree().create_timer(0.8).timeout.connect(func():
			if state == State.TITLE:
				ui.ask_for_push())

func _start_run() -> void:
	if state != State.TITLE:
		return
	state = State.RUNNING
	_intro_t = 0.0
	runner.pose = RunnerModel.Pose.RUN
	if _dev_start > 0.0:
		s = _dev_start
		x = world.center(s)
		world.ensure(s)
	ui.show_hud(MayaCalendar.tzolkin_name(daily_key) if daily_key != "" else "")
	sfx.play(Sfx.ROAR)
	# The head start is offered for the first moments (not on the daily dusk,
	# where everyone runs the same road from the same start).
	if save.boosts("dash") > 0 and daily_key == "" and not _shots and not _tour and not _autopilot:
		ui.show_dash(save.boosts("dash"))
		get_tree().create_timer(3.5).timeout.connect(ui.hide_dash)
	_run_frames = 0
	_run_ms = 0.0
	online.track("run_start", {"mode": "daily" if daily_key != "" else "free", "runs": save.runs, "runner": save.character, "tuning": Tuning.version, "gentle": Tuning.gentle})
	online.firebase.crash_keys({"mode": "daily" if daily_key != "" else "free", "road_seed": world.seed, "tuning": Tuning.version, "died_of": ""})
	if not _shots:
		get_tree().create_timer(0.9).timeout.connect(func():
			if state == State.RUNNING:
				_hint("swipe", tr("Swipe left and right to change lanes"), false, UiKit.HintStrip.BOTH_WAYS))

## The head start: the sun lifts him over the road and carries him DASH_M
## metres, then sets him down where the road is clear.
func _dash() -> void:
	if state != State.RUNNING or _dash_to > 0.0 or _head_start > 0.0 or s > 40.0:
		return
	if not save.use_boost("dash"):
		return
	save.save_to_disk()
	_dash_to = maxf(s, 0.0) + DASH_M
	_head_start = 0.0
	_jump_queued = false
	_slide_queued = false
	_jump_at = 0.0
	_slide_hold = 0.0
	_touch_index = -1
	ui.hide_dash()
	ui.flash_flare()
	sfx.play(Sfx.FLARE)
	online.track("boost", {"id": "dash"})

## Today's dusk: the same road for everyone, fixed for the whole run even if
## the date turns while running.
func _start_daily() -> void:
	if state != State.TITLE:
		return
	daily_key = MayaCalendar.today_utc()
	_reset_run()
	_place_runner()
	_start_run()

func _restart() -> void:
	get_tree().paused = false
	_reset_run()
	state = State.TITLE # _start_run needs TITLE
	_start_run()
	_intro_t = 1.0 # straight into the chase camera
	runner.use_chase(true)
	_update_camera(-1.0)

func _pause() -> void:
	if state != State.RUNNING:
		return
	state = State.PAUSED
	_jump_queued = false
	_touch_index = -1
	Engine.time_scale = 1.0
	get_tree().paused = true
	ui.show_pause()

func _resume() -> void:
	if state != State.PAUSED:
		return
	get_tree().paused = false
	state = State.RUNNING
	_touch_index = -1
	if _coach != "":
		Engine.time_scale = 0.3
	ui.show_hud(MayaCalendar.tzolkin_name(daily_key) if daily_key != "" else "")

func _die(cause: String, fell := false, caught := false) -> void:
	if state != State.RUNNING or _invincible:
		return
	state = State.DYING
	ui.danger_signs.reset()
	death_cause = cause
	online.firebase.crash_keys({"died_of": cause, "distance": int(s)})
	_end_coach()
	if _autopilot or OS.is_debug_build():
		print("[sunstone] died at %.0f m (%.1f m/s): %s" % [s, speed, cause])
	_fell = fell
	_caught = caught
	_death_t = 0.0
	vy = 0.0
	_begin_fall()
	sfx.vibrate(save, 160)
	ui.flash_danger()

## Second wind: pay sun-drops and rise again just past what ended the run —
## the jaguars driven off, the stone relit, a moment of safety.
## [paid_by_ad]: the player watched an ad instead of paying sun-drops.
func _second_wind(paid_by_ad := false) -> void:
	if state != State.OFFER:
		return
	if not paid_by_ad and not save.has_pass():
		if save.bank < Market.SECOND_WIND_COST:
			return
		save.bank -= Market.SECOND_WIND_COST
		save.save_to_disk()
	_second_wind_used = true
	online.track("second_wind", {"distance": int(distance), "by": "ad" if paid_by_ad else ("pass" if save.has_pass() else "drops"),
		"drops": 0 if paid_by_ad or save.has_pass() else Market.SECOND_WIND_COST})
	if _fell:
		# Past the far edge of the hole.
		s = maxf(s, float(_fall_pit.get("s1", s + World.ROW * 1.5)) + 0.6)
	_end_fall()
	for c in world.chunks():
		for o in c.obstacles:
			if absf(o.s - s) < 6.0:
				o["hit"] = true
	# Back on his feet in a lane with no hole under it.
	for lane in [_lane, 0, -1, 1]:
		if not world.in_pit(world.point(s, World.lane_u(lane)).x, -s):
			_lane = lane
			break
	_lane_from = _lane
	_u = World.lane_u(_lane)
	_lane_velocity = 0.0
	_jump_queued = false
	_slide_queued = false
	_slide_hold = 0.0
	_jump_at = 0.0
	_touch_index = -1
	x = world.point(s, _u).x
	_slide_t = 0.0
	_stumble_t = 99.0
	_pack = PACK_FAR + 6.0
	_pack_caught = false
	for j in _jags.duplicate():
		if Vector2(j.pos.x - x, j.pos.z + s).length() < 14.0:
			_drop_jaguar(j.node)
			_jags.erase(j)
	for b in _bats:
		b.flee = true
	y = 0.0
	vy = 0.0
	light = maxf(light, 0.6)
	_shield_t = 1.5
	_fell = false
	_caught = false
	runner.stand()
	runner.rotation = Vector3.ZERO
	state = State.RUNNING
	ui.show_hud(MayaCalendar.tzolkin_name(daily_key) if daily_key != "" else "")
	_update_camera(-1.0)
	sfx.play(Sfx.FLARE)
	ui.flash_flare()

## {"dusk": 17.2, "bats": 6.0} → "dusk:17 bats:6", for the server and Analytics.
static func _tally(d: Dictionary) -> String:
	var out := PackedStringArray()
	for k: String in d:
		out.append("%s:%d" % [k, roundi(d[k])])
	return " ".join(out)

## The run's place in the nights, as the results page and the leaderboards
## write it.
func _night_line() -> String:
	var at := Nights.locate(distance)
	if at.dawn:
		return tr("Night %d survived") % at.n
	var h: Dictionary = Nights.HOUSES[Nights.plan(at.n, world.seed)[at.house]]
	return tr("Night %d · %s") % [at.n, tr(h.name)]

func _finish_run() -> void:
	state = State.RESULTS
	var metres := int(distance)
	var is_best := metres > save.best
	if is_best:
		save.best = metres
	var dusk := clampf(Nights.progress(distance) / 3.0, 0.0, 1.0)
	save.record_run(metres, coins, _run_flares, dusk, _run_time, death_cause)
	var daily_info := {}
	if daily_key != "":
		var day_best := save.record_daily(daily_key, metres)
		daily_info = {"name": MayaCalendar.tzolkin_name(daily_key), "best": save.daily_best(daily_key), "is_best": day_best}
	var new_glyphs := Glyphs.evaluate(save, {
		"distance": metres, "drops": coins, "flares": _run_flares, "dusk": dusk,
		"daily": daily_key != "", "recovered": _recovered, "nights": Nights.progress(distance),
		"jumps": _jumps, "slides": _slides, "close": _close, "stumbles": _stumbles,
	})
	save.save_to_disk()
	ui.run_facts = {"house": _house_id, "cause": death_cause, "distance": metres, "tuning": Tuning.version,
		"mode": "daily" if daily_key != "" else "free", "runs": save.runs}
	ui.show_results(tr(death_cause), metres, coins, save.best, is_best, daily_info, new_glyphs, _night_line())
	_maybe_ask_review(is_best, metres)
	online.submit_run({
		"mode": "daily" if daily_key != "" else "free", "dailyKey": daily_key if daily_key != "" else null,
		"distance": metres, "drops": coins, "flares": _run_flares, "durationMs": int(_run_time * 1000.0),
		"dusk": snappedf(dusk, 0.001), "cause": death_cause,
		"ruleset": RULESET, "jumps": _jumps, "slides": _slides, "stumbles": _stumbles,
		"headStart": int(_head_start),
		"tuning": Tuning.version, "house": _house_id, "houses": _tally(_house_time),
	})
	online.track("run_end", {"mode": "daily" if daily_key != "" else "free", "distance": metres, "drops": coins,
		"flares": _run_flares, "cause": death_cause, "second_wind": _second_wind_used, "glyphs": new_glyphs.size(),
		"nights": snappedf(Nights.progress(distance), 0.01), "seconds": int(_run_time), "best": is_best, "runs": save.runs,
		"jumps": _jumps, "slides": _slides, "stumbles": _stumbles, "head_start": _head_start > 0.0,
		"tuning": Tuning.version, "gentle": Tuning.gentle, "house": _house_id, "houses": _tally(_house_time), "stumbled_on": _tally(_stumbled_on),
		"fps": roundi(_run_frames * 1000.0 / _run_ms) if _run_ms > 0.0 else 0})
	for id in new_glyphs:
		online.track("glyph_earned", {"id": id})
	_describe_player()
	online.queue_sync()
	sfx.play(Sfx.RESULTS)

## Asks for the store's rating sheet right after a proud moment — a new best
## of 500 m or more, once the player knows the game — at most once a month and
## three times ever. The store decides whether it actually shows.
func _maybe_ask_review(is_best: bool, metres: int) -> void:
	if not online.config.get("reviewPrompt", true):
		return
	if not is_best or metres < 500 or save.runs < 5 or save.review_asks >= 3 or OS.get_name() not in ["Android", "iOS"]:
		return
	var today := MayaCalendar.today_local()
	if save.review_last != "":
		var last := Time.get_unix_time_from_datetime_string(save.review_last + "T00:00:00")
		if Time.get_unix_time_from_datetime_string(today + "T00:00:00") - last < 30 * 86400:
			return
	save.review_asks += 1
	save.review_last = today
	save.save_to_disk()
	await get_tree().create_timer(1.6).timeout
	if OS.get_name() == "iOS":
		store.request_review()
	else:
		review.generate_review_info()
	online.track("review_prompt", {"distance": metres})

## Leaving a run's results: by the pacing rules, maybe an ad first. A rewarded
## interstitial is always announced by an intro the player can decline.
var _leaving := false
func _leave_results(then: Callable) -> void:
	if _leaving:
		return
	_leaving = true
	match ads.between_runs(save.runs):
		"offer":
			if await ui.show_reward_offer(Ads.BETWEEN_RUNS_REWARD) and await ads.show_rewarded_interstitial():
				save.bank += Ads.BETWEEN_RUNS_REWARD
				save.save_to_disk()
				online.queue_sync()
				online.track("ad_gift", {"reward": Ads.BETWEEN_RUNS_REWARD})
		"interstitial":
			ads.show_interstitial()
	_leaving = false
	then.call()

func _on_settings_changed() -> void:
	save.save_to_disk()
	_describe_player()
	sfx.apply_settings(save)
	_apply_graphics()

## Battery saver: the 3D world at 70% resolution without anti-aliasing, and
## no drifting motes. The UI stays sharp; the run plays the same.
func _apply_graphics() -> void:
	if _dev_scaled:
		return
	_render_scale = 0.7 if save.saver else 1.0
	get_viewport().scaling_3d_scale = 0.5 if _page_scaled else _render_scale
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if save.saver else Viewport.MSAA_4X
	if save.saver:
		_clear_pickups()
	if _motes:
		_motes.visible = not save.saver
		_motes.emitting = not save.saver

# -------------------------------------------------------------- frame ---

## Builds the explorer in his garb and the Sunstone in its hue. Called again
## when the player changes either in the Market.
func _spawn_runner() -> void:
	var old_pose := RunnerModel.Pose.IDLE
	if runner:
		old_pose = runner.pose
		runner.queue_free()
	var hue := Market.find(Market.HUES, save.hue)
	runner = Shop.dress(save.character, save.garb, save.hat, save.hue) if not _shots else Shop.dress("explorer", "explorer", "own", "sun")
	runner.prepare_chase = true
	runner.pose = old_pose
	runner.scale = Vector3.ONE * 1.2
	add_child(runner)
	if _halo_mat:
		_halo_mat.albedo_color = Color(hue.light, 0.34)
	Codex.set_stone_color(hue.light)
	if state == State.TITLE:
		_place_runner()

func _process(delta: float) -> void:
	_time += delta
	if _tour:
		# A frame's delta arrives one frame late: the work that made it slow
		# was logged in the frame before.
		_prev_events = _events
		_events = []
		_tour_frame(delta)
	world.spin(delta, camera.position.z)
	if _tour and world.attached != _attached_seen:
		_events.append("chunk")
		_attached_seen = world.attached
	elif _autopilot and state == State.RUNNING:
		_profile(delta)
	match state:
		State.TITLE:
			_title_t += delta
			_offer_the_day(delta)
			# The dashboard changed the game: build the road again before he runs it.
			if _title_ready and _title_t > 0.3 and daily_key == "" and Tuning.stale("", save.runs) and not ui.page_open() \
					and not (_first_run_armed or _shots or _tour or _video or _pages):
				_go_title()
			runner.raise = 0.0
			runner.animate(delta, 0.0)
			light_r = 4.0
			amb = AMB_FULL
			_update_camera(delta)
			_push_codex()
		State.RUNNING:
			_step_run(delta)
		State.DYING:
			_step_death(delta)
		State.OFFER, State.RESULTS:
			_death_t += delta
			runner.animate(delta, 0.0)
			_step_catch(delta)
			_place_dizzy()
			if state == State.OFFER or state == State.RESULTS:
				_update_camera(delta)
			_push_codex()
	_place_halo(delta)
	_place_motes()
	_apply_shake(delta)
	# Behind an open page the world is dimmed: render it at half resolution
	# and give the page the GPU.
	var page := ui.page_open()
	if page != _page_scaled:
		_page_scaled = page
		get_viewport().scaling_3d_scale = 0.5 if page else _render_scale

func _step_lane(delta: float) -> void:
	var target := World.lane_u(_lane)
	var offset := _u - target
	# An opposite swipe should change direction on the very next frame.
	if offset * _lane_velocity > 0.0:
		_lane_velocity = 0.0
	var slope := _lane_velocity + LANE_RATE * offset
	var decay := exp(-LANE_RATE * delta)
	_u = target + (offset + slope * delta) * decay
	_lane_velocity = (_lane_velocity - LANE_RATE * slope * delta) * decay
	if absf(_u - target) < 0.0001:
		_u = target
		_lane_velocity = 0.0

func _step_run(delta: float) -> void:
	if _dev_death != "" and s > _dev_start + 25.0:
		_pack_caught = "pack" in _dev_death
		_die(_dev_death, false, "pack" in _dev_death or "jaguar in" in _dev_death)
		return
	_run_time += delta
	_run_frames += 1
	_run_ms += delta * 1000.0 / Engine.time_scale
	# Keep the portrait through the front half of the opening orbit.
	if _intro_t < 0.72 and _intro_t + delta / 1.1 >= 0.72:
		runner.use_chase(true)
	_intro_t = minf(_intro_t + delta / 1.1, 1.0)
	var at := Nights.locate(maxf(s, 0.0))
	speed = Nights.speed(at.n, at.t)
	var dashing := _dash_to > 0.0
	if dashing:
		speed *= DASH_MUL
	var s_before := s
	s += speed * delta
	if dashing:
		_head_start += (s - s_before) * (1.0 - 1.0 / DASH_MUL)
		# Set down only where the road ahead is clear for a moment.
		if s >= _dash_to and not world.clear(s + 2.0, [-1, 0, 1], speed / DASH_MUL * 1.4):
			_dash_to = s + 4.0
		if s >= _dash_to:
			_dash_to = 0.0
			_shield_t = 1.2
	distance = maxf(s, 0.0)
	world.ensure(s)
	_house_id = "dusk" if s < 0.0 else Nights.house_id(s, world.seed)
	_house_time[_house_id] = _house_time.get(_house_id, 0.0) + delta
	var h: Dictionary = Themes.house(_house_id)

	if _autopilot:
		_drive(delta)
	# A flare burns for a moment, then the light falls back to the stone.
	_flare_t = maxf(_flare_t - delta, 0.0)
	_flare_cd = maxf(_flare_cd - delta, 0.0)
	var want := clampf(_flare_t / 0.6, 0.0, 1.0)
	if _force_blaze >= 0.0:
		want = _force_blaze
	blaze = lerpf(blaze, want, 1.0 - exp(-delta * (13.4 if want > blaze else 3.08)))

	# The light drains by itself; flares spend it in lumps.
	if s > 0.0 and not at.dawn and not dashing:
		light -= DRAIN * Tuning.mul("light_drain") * h.drain * Market.drain_scale(save) * delta
	light = clampf(light, 0.0, 1.0)
	var glow: float = h.ember * GLOW * (0.4 + 0.6 * sqrt(light))
	light_r = lerpf(glow, FLARE_R, blaze)
	_sight = light_r + (SIGHT_MIN + SIGHT_LIGHT * light) * h.ember / 2.05
	if light < 0.12:
		_was_low = true
	elif _was_low and light > 0.5:
		_recovered = true
	if s < 0.0:
		amb = AMB_FULL
	elif at.dawn:
		amb = smoothstep(0.05, 0.6, at.dawn_t) * AMB_FULL
	else:
		amb = (1.0 - smoothstep(0.0, 0.09 if at.n == 1 else 0.05, at.t)) * AMB_FULL

	# His lane, the leap and the slide.
	var old_x := x
	# Analytic critically damped lane response. Accelerate into the sidestep
	# and settle without overshooting, even if a render frame is late.
	if dashing:
		_lane = 0
		_lane_from = 0
	_step_lane(delta)
	x = world.point(s, _u).x
	if dashing:
		y = lerpf(y, DASH_Y, 1.0 - exp(-4.0 * delta))
		vy = 0.0
		_force_blaze = 1.0
	elif _force_blaze == 1.0 and _head_start > 0.0:
		_force_blaze = -1.0
		vy = -0.01 # fall back to the road
	var sliding := _slide_t > 0.0
	_slide_t = maxf(_slide_t - delta, 0.0)
	if not dashing and (y > 0.0 or vy != 0.0):
		# Carry any unused part of the landing frame into the next action.
		var next_y := y + (vy - 0.5 * GRAVITY * delta) * delta
		if next_y > 0.0:
			y = next_y
			vy -= GRAVITY * delta
		else:
			var impact := (vy + sqrt(vy * vy + 2.0 * GRAVITY * y)) / GRAVITY
			var leftover := clampf(delta - impact, 0.0, delta)
			y = 0.0
			vy = 0.0
			if _jump_queued:
				_jump_queued = false
				_jump()
				if vy > 0.0:
					y = (vy - 0.5 * GRAVITY * leftover) * leftover
					vy -= GRAVITY * leftover
			else:
				if _slide_queued:
					_slide()
					_slide_queued = false
					_slide_t = maxf(_slide_t - leftover, 0.0)
				else:
					runner.land()
	# A slide expiring just as a beam arrives should clear its back edge.
	if sliding and _slide_t == 0.0 and _slide_hold <= s:
		var beam := world.occupant(s, _lane, 0.6)
		if beam.get("kind") == "lintel":
			_slide_hold = float(beam.s) + float(World.DANGER.lintel.depth) * 0.5 + 0.3
	if _slide_hold > 0.0 and s < _slide_hold and not _slide_queued:
		_slide_t = maxf(_slide_t, minf(0.15, (_slide_hold - s) / maxf(speed, 1.0)))
	if _jump_at > 0.0 and s >= _jump_at and _dash_to <= 0.0 and y <= 0.0 and vy == 0.0:
		_jump()
	_stumble_t += delta
	_x_vel = (x - old_x) / maxf(delta, 0.0001)
	_x_vel_s = lerpf(_x_vel_s, _x_vel, 1.0 - exp(-16.0 * delta))

	_check_houses(at, h)
	_shield_t = maxf(_shield_t - delta, 0.0)
	_growl_cd = maxf(_growl_cd - delta, 0.0)
	if dashing:
		_shield_t = maxf(_shield_t, 0.3)
	if _shield_t <= 0.0 and _check_hazards():
		return
	_collect()
	_check_close()
	_spawn_queued_jaguar()
	_step_jaguars(delta, h, at)
	if state != State.RUNNING:
		return
	_step_bats(delta, h, at)
	if _invincible:
		light = maxf(light, 0.25)
	if light <= 0.0 and s > 0.0 and not at.dawn and save.use_boost("shield"):
		light = 0.4
		ui.pop(tr("Ember shield!"))
		ui.flash_flare()
		sfx.play(Sfx.FLARE)
	if _step_pack(delta, at):
		return
	_teach()
	if light < 0.35:
		_hint("drops", tr("Sun-drops feed the stone: run through them"))
	elif _run_time > 12.0:
		_hint("flare", tr("Tap to flare: the light reaches far ahead, but it costs light"), false, UiKit.HintStrip.TAP)

	if _slide_queued:
		runner.pose = RunnerModel.Pose.SLIDE
	elif y > 0.02:
		runner.pose = RunnerModel.Pose.JUMP
	elif _slide_t > 0.0:
		runner.pose = RunnerModel.Pose.SLIDE
	else:
		runner.pose = RunnerModel.Pose.RUN
	runner.raise = blaze if runner.pose != RunnerModel.Pose.SLIDE else 0.0
	runner.animate(delta, speed, vy)
	_place_runner(delta)
	_update_camera(delta)
	_mark_dangers()
	_push_codex()
	ui.set_run_numbers(int(distance), coins)
	ui.set_night(at.n, h.name, at.t, at.dawn)
	ui.set_light(light, 1.0 - amb / AMB_FULL, minf(_nearest_jaguar(), _pack + 1.0), _flare_cd / FLARE_CD)

## Entering a House, or dawn: a banner, a sound, and on the first nights a hint.
func _check_houses(at: Dictionary, h: Dictionary) -> void:
	var key := "%d:%d:%s" % [at.n, at.house, at.dawn]
	if key == _house_key:
		return
	var first := _house_key == ""
	_house_key = key
	_set_motes(h.decor)
	if _tour:
		_events.append("house")
	if at.dawn:
		ui.show_banner(tr("Dawn"), tr("Night %d survived") % at.n)
		sfx.play(Sfx.DAWN)
		light = minf(light + DAWN_GIFT, 1.0)
		for j in _jags:
			_drop_jaguar(j.node)
		_jags.clear()
		_jag_queue.clear()
		for b in _bats:
			b.flee = true
		return
	if at.n > 1 and at.house == 0:
		ui.show_banner(tr(h.name), tr("Night %d begins") % at.n)
	elif first and Themes.event().has("name"):
		ui.show_banner(tr(h.name), tr(Themes.event().name))
	else:
		ui.show_banner(tr(h.name), tr(h.sub))
	if not first:
		sfx.play(Sfx.GATE)
	if true:
		var id: String = Nights.plan(at.n, world.seed)[at.house]
		if id == "jaguars":
			_hint("jaguars", tr("Jaguars move only in the dark: flare and they turn to stone"), true, UiKit.HintStrip.TAP)
		elif id == "bats":
			_hint("bats", tr("Bats dive for your light: swipe down to slide under them"), true, Vector2.DOWN)

## Shows a hint until the player has learned it. [learned_on_show]: a fact,
## learned by reading it; otherwise a move, learned by making it ([_learn]).
## [gesture]: what the strip draws beside the text (see UiKit.HintStrip).
func _hint(key: String, text: String, learned_on_show := true, gesture := UiKit.HintStrip.NONE, held := false) -> void:
	if _hints.has(key) or (save.taught.has(key) and not _dev_untaught) or _shots or _autopilot:
		return
	_hints[key] = true
	if learned_on_show:
		save.taught[key] = true
	ui.show_hint(text, gesture, held)

## The move [key] was made: never teach it again, and if time was slowed to
## teach it, let it run.
func _learn(key: String) -> void:
	if not save.taught.has(key) and _hints.has(key):
		save.taught[key] = true
		online.track("lesson", {"key": key, "runs": save.runs})
		ui.dismiss_hint()
	if _coach == key:
		_end_coach()

## The first time each danger meets him in his lane, time slows and a hint
## says which swipe gets past it, until he makes it (or it's behind him).
## English source texts: translated where shown (tr() in _teach).
const COACH := {
	"jump": "Swipe up to jump", "slide": "Swipe down to slide under",
	"dodge": "Swipe left or right to go round",
}
func _teach() -> void:
	if _shots or _autopilot or _tour or _dash_to > 0.0:
		return
	if _coach != "":
		# The danger went by without the move: let time run again.
		if _coach_s < s - 0.5:
			_hints.erase(_coach)
			_end_coach()
		return
	# The nearest danger in his lane, a little ahead (scanning outward, so a
	# second one further on never takes its place).
	var near := {}
	var d := speed * 0.35
	while d < speed * 1.15 and near.is_empty():
		near = world.occupant(s + d, _lane, 0.25)
		d += 0.5
	# A jaguar that has leapt into his lane is a danger too (not part of the road).
	for j in _jags:
		var ahead: float = -(j.pos as Vector3).z - s
		var jlane: int = j.lane
		if j.state not in ["wait", "crouch"] and jlane == _lane and ahead > speed * 0.35 and ahead < speed * 1.15 \
				and (near.is_empty() or ahead < float(near.s) - s):
			near = {"kind": "jaguar", "s": s + ahead}
	if near.is_empty() or near.s - s < 3.0:
		return
	var key := "jump" if near.kind in ["wall", "pit"] else ("slide" if near.kind == "lintel" else "dodge")
	if (save.taught.has(key) and not _dev_untaught) or _hints.has(key):
		return
	var text: String = tr(COACH[key])
	var gesture: Vector2 = {"jump": Vector2.UP, "slide": Vector2.DOWN, "dodge": UiKit.HintStrip.BOTH_WAYS}[key]
	if key == "dodge":
		# Name the side that's clear: a stela can fill two lanes.
		var open := []
		for l in [_lane - 1, _lane + 1]:
			if l >= -1 and l <= 1 and world.occupant(near.s, l, 1.2).is_empty():
				open.append(l)
		if open.is_empty():
			return
		if open.size() == 1:
			var right: bool = open[0] > _lane
			text = tr("Swipe right to go round") if right else tr("Swipe left to go round")
			gesture = Vector2.RIGHT if right else Vector2.LEFT
	_hint(key, text, false, gesture, true)
	_coach = key
	_coach_s = near.s
	if OS.is_debug_build():
		print("[coach] %s %.1f m ahead, at %.1f m: %s" % [key, near.s - s, near.s, text])
	Engine.time_scale = 0.3

var _coach_s := 0.0 ## where the danger being taught stands
var _jump_at := 0.0 ## > 0: a taught jump waiting for its moment
var _slide_hold := 0.0 ## a taught slide stays down until here
func _end_coach() -> void:
	if _coach != "" and ui:
		ui.dismiss_hint()
	_coach = ""
	Engine.time_scale = 1.0

## English: death_cause stays English (saved, sent to the server); the
## results page gets tr(death_cause).
const CAUSES := {
	"stela": "Ran into a stela", "blades": "Cut on obsidian blades",
	"wall": "Tripped over a low wall", "lintel": "Hit a stone lintel",
}

## Returns true when the run just ended. Meeting a danger's front face in
## its lane ends the run; clipping one from the side while changing lanes is a
## stumble, and he's thrown back to the lane he left.
func _check_hazards() -> bool:
	if _invincible:
		return false
	var z := -s
	if y <= 0.05 and world.in_pit(x, z):
		_die("Fell into a pit", true)
		return true
	var step := speed * get_process_delta_time() * 1.5 + 0.15
	for c in world.chunks():
		if c.s1 < s - 2.0 or c.s0 > s + 2.0:
			continue
		for o in c.obstacles:
			if o.get("hit", false):
				continue
			var front: float = o.s - o.depth / 2.0
			if s < front or s > front + o.depth + 0.2:
				continue
			var d: Dictionary = World.DANGER[o.kind]
			if d.jump and y > WALL_CLEAR:
				continue
			if d.slide and _slide_t > 0.0 and y < 0.3:
				continue
			var head_on := s - front < step
			if o.lane == World.ALL:
				_blow_s = front
				_die(CAUSES[o.kind])
				return true
			var gap := absf(_u - World.lane_u(o.lane))
			if gap >= Nights.LANE_W * 0.4 + RUNNER_HALF:
				continue
			o["hit"] = true
			if head_on and gap < 0.8:
				_blow_s = front
				_die(CAUSES[o.kind])
				return true
			if _stumble(o.lane, o.kind):
				return true
	return false

## Clipped something: thrown back to the lane he came from, light knocked out
## of the stone. Twice in a short while and the dark has him. Returns true when
## that ended the run.
func _stumble(blocked_lane: int, on: String) -> bool:
	_stumbles += 1
	_stumbled_on[on] = _stumbled_on.get(on, 0) + 1
	_combo = 0
	# Bounce out of an occupied destination. If we were already dodging
	# away from this obstacle, keep going toward the clear lane.
	if _lane == blocked_lane:
		_lane = _lane_from
	_shake = 0.35
	sfx.play(Sfx.STUMBLE)
	sfx.vibrate(save, 50)
	ui.flash_danger()
	runner.stagger(World.lane_u(blocked_lane) - _u)
	if _stumble_t < Tuning.number("stumble_window_s"):
		_pack_caught = true
		_die("Stumbled, and the pack caught him", false, true)
		return true
	_stumble_t = 0.0
	light = maxf(0.0, light - STUMBLE_LIGHT)
	ui.pop(tr("Stumble!"))
	return false

## A danger he got past by a move made at the last moment — a lane change
## round it, a leap over it, a slide under it — is a close call: a sun-drop,
## and more for close calls in a row.
func _check_close() -> void:
	for c in world.chunks():
		if c.s1 < s - 3.0 or c.s0 > s + 1.0:
			continue
		for o in c.obstacles:
			if o.get("hit", false) or o.get("passed", false) or s < o.s + o.depth / 2.0:
				continue
			o["passed"] = true
			if _run_time - _act_t > 0.45:
				continue
			if o.lane != World.ALL and absf(_u - World.lane_u(o.lane)) > Nights.LANE_W * 1.2:
				continue
			_close += 1
			_combo += 1
			var pay := mini(_combo, 5)
			coins += pay
			light = minf(light + 0.01, 1.0)
			ui.pop(tr("Close!") if _combo < 2 else tr("Close!  ×%d") % _combo)
			sfx.play(Sfx.COIN)

func _collect() -> void:
	for c in world.chunks():
		if c.s1 < s - 2.0 or c.s0 > s + 2.0:
			continue
		for d in c.drops:
			if d.taken or absf(d.s - s) > 0.8:
				continue
			var p: Vector3 = d.pos
			if absf(world.u_of(p.x, p.z) - _u) < 0.9 and absf(p.y - (y + 0.7)) < 0.95:
				d.taken = true
				_spark_at(p)
				if not save.saver and not camera.is_position_behind(p):
					ui.collect_drop(camera.unproject_position(p))
				coins += 1
				light = minf(light + DROP_LIGHT * Tuning.mul("drop_light") * Market.drop_scale(save), 1.0)
				sfx.play(Sfx.COIN)
				# A whole line: a bonus for staying on it.
				var tid: int = d.get("trail", 0)
				if tid > 0:
					_strings[tid] = _strings.get(tid, 0) + 1
					if _strings[tid] == int(d.get("of", 5)):
						coins += STRING_BONUS
						light = minf(light + DROP_LIGHT * Tuning.mul("drop_light") * 3.0, 1.0)
						ui.pop(tr("Sun-string  +%d") % STRING_BONUS)
						sfx.play(Sfx.BLAZE)

func _is_lit(p: Vector3) -> bool:
	var d := Vector2(p.x - _light_c.x, p.z - _light_c.z).length()
	if d < light_r * 0.92 or Vector2(p.x - x, p.z + s).length() < amb:
		return true
	for l in _lights:
		if l.w > 0.0 and Vector2(p.x - l.x, p.z - l.z).length() < l.w:
			return true
	return false

func _on_chunk(c: World.Chunk) -> void:
	for spawn in c.jaguars:
		_jag_queue.append(spawn.pos)

## Jaguars wait in a queue and join one per frame; gone ones are kept to be
## used again rather than freed and rebuilt.
var _jag_queue: Array[Vector3] = []
var _jag_pool: Array[JaguarModel] = []

func _spawn_queued_jaguar() -> void:
	if not _jag_queue.is_empty():
		_add_jaguar(_jag_queue.pop_front())

func _drop_jaguar(node: JaguarModel) -> void:
	node.visible = false
	_jag_pool.append(node)

func _add_jaguar(pos: Vector3) -> void:
	if _tour:
		_events.append("jaguar")
	var node: JaguarModel
	if not _jag_pool.is_empty():
		node = _jag_pool.pop_back()
		node.visible = true
	else:
		node = JaguarModel.new()
		node.scale = Vector3.ONE * 1.15
		add_child(node)
	node.visible = -pos.z - s < 54.0
	node.set_distant(-pos.z - s > 18.0)
	node.position = pos
	node.rotation.y = PI + signf(world.u_of(pos.x, pos.z)) * -0.34
	node.crouch(0.0)
	node.frozen = true
	_jags.append({"node": node, "pos": pos, "frozen": true, "linger": 0.0, "state": "wait", "lane": 0, "t": 0.0,
		"from": pos, "to": pos})

## Reserve a clear crossing before the wind-up. A side step after the
## paw appears must always work, even if two jaguars share a row.
func _warn_jaguar(j: Dictionary, p: Vector3) -> void:
	# Show one warning at a time. Keep a paired sentinel at its curb so it
	# cannot target the lane the player just dodged into.
	for peer in _jags:
		if peer.state in ["crouch", "leap"] or (peer.state == "road" and absf(peer.from.z - p.z) < 5.0):
			return
	var side := 1 if world.u_of(p.x, p.z) > 0.0 else -1
	var over := range(mini(_lane, side), maxi(_lane, side) + 1)
	for back in [1.0, 3.0, 5.0]:
		var land: float = -p.z - back
		var target := world.point(land, World.lane_u(_lane))
		# Leave time to see the tell, clear the leap, then react on the road.
		if -target.z - s < speed * (_jag_warn() + JAG_LEAP + 0.39) + 0.8:
			break
		if not world.clear(land, over, 1.4):
			continue
		j.node.set_distant(false)
		j.state = "crouch"
		j.t = 0.0
		j.lane = _lane
		j.from = p
		j.to = target
		if _growl_cd <= 0.0:
			sfx.play(Sfx.ROAR)
			_growl_cd = 2.5
		return

## Render after updating the chase camera so the ring stays on its lane
## through a turn, jump or change in screen aspect.
func _mark_dangers() -> void:
	var signs := ui.danger_signs
	signs.reset()
	var nearest := INF
	for j in _jags:
		if j.state != "crouch" and j.state != "leap":
			continue
		var target: Vector3 = j.to
		var ahead := -target.z - s
		if ahead >= nearest or ahead <= 0.0 or camera.is_position_behind(target):
			continue
		var pos := camera.unproject_position(target)
		var edge := camera.unproject_position(target + world.right(-target.z))
		var progress: float = 0.7 * j.t if j.state == "crouch" else 0.7 + 0.3 * j.t
		signs.mark_pounce(pos, pos.distance_to(edge), progress)
		nearest = ahead
	nearest = INF
	for b in _bats:
		if b.gone or b.flee or b.life >= 3.5:
			continue
		var ahead: float = -b.rel.z
		if ahead > 11.0 or ahead < 1.2 or ahead >= nearest:
			continue
		signs.mark_bat(camera.unproject_position(b.node.position), clampf(1.0 - ahead / 11.0, 0.04, 1.0))
		nearest = ahead

## The stone jaguars by the road: frozen wherever there is light. In the dark
## one waits crouched at the curb until he comes near, then leaps into his
## lane and comes at him; light turns it back to stone where it stands, and a
## stone jaguar in the road is just one more thing to go round.
func _step_jaguars(delta: float, _h: Dictionary, _at: Dictionary) -> void:
	for j in _jags.duplicate():
		var p: Vector3 = j.pos
		var js := -p.z
		var ahead := js - s
		if ahead < -1.5:
			# Passed: gone, so nothing stands between him and the camera.
			_drop_jaguar(j.node)
			_jags.erase(j)
			continue
		# The fog ends 58 m from the camera. Wake the model just before
		# that limit, independently of the gameplay update distance.
		j.node.visible = ahead < 54.0
		j.node.set_distant(ahead > 18.0 and j.state == "wait")
		if ahead > 40.0:
			continue
		var lit := _is_lit(p)
		if lit:
			j.linger = Market.freeze_bonus(save)
		elif j.linger > 0.0:
			j.linger -= delta
			lit = true
		match j.state:
			"wait":
				if not lit and ahead < speed * 1.92 + 1.0 and ahead > speed * 1.45 and _dash_to <= 0.0:
					_warn_jaguar(j, p)
			"crouch":
				# A flare interrupts the wind-up. A late reveal or a dash
				# must never turn a skipped warning into an instant hit.
				if lit or _dash_to > 0.0 or -j.to.z - s < speed * JAG_LEAP + 0.8:
					j.state = "wait"
					j.t = 0.0
					j.node.crouch(0.0)
				else:
					j.t = minf(j.t + delta / _jag_warn(), 1.0)
					j.node.crouch(j.t)
					if j.t >= 1.0:
						j.state = "leap"
						j.t = 0.0
			"leap":
				lit = false # a leap, once begun, lands
				j.t = minf(j.t + delta / JAG_LEAP, 1.0)
				p = j.from.lerp(j.to, j.t)
				p.y = sin(PI * j.t) * 1.3
				if j.t >= 1.0:
					j.state = "road"
					p.y = 0.0
			"road":
				# Coming at him down its lane — but never through stone or over
				# a hole: it stops behind whatever stands in the way.
				var next := js - JAG_CREEP * delta
				if not lit and world.occupant(next - 1.1, j.lane, 0.1).is_empty():
					p = world.point(next, World.lane_u(j.lane))
		j.frozen = lit
		j.node.frozen = lit
		j.pos = p
		j.node.position = p
		if not lit:
			var to := Vector3(x, 0.0, -s) - p
			j.node.rotation.y = lerp_angle(j.node.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-10.0 * delta))
			if j.state == "road" or j.state == "leap":
				j.node.animate(delta, JAG_CREEP if j.state == "road" else 6.0)
		# In the road, where he is: head-on ends the run, a side clip stumbles.
		if j.state != "road" or j.get("hit", false) or absf(ahead) > 0.75 or _shield_t > 0.0 or _invincible:
			continue
		var gap := absf(_u - World.lane_u(j.lane))
		if gap >= Nights.LANE_W * 0.4 + RUNNER_HALF:
			continue
		j.hit = true
		if save.use_boost("ward"):
			# The ward: this one is stone for good, and out of the way.
			_drop_jaguar(j.node)
			_jags.erase(j)
			ui.pop(tr("Jaguar ward!"))
			ui.flash_flare()
			sfx.play(Sfx.FLARE)
			_shield_t = 1.0
			continue
		if gap < 0.8:
			if lit:
				_die("Ran into a stone jaguar")
			else:
				_die("Caught by a jaguar in the dark", false, true)
			return
		if _stumble(j.lane, "jaguar"):
			return

## The pack behind him: out of sight while the stone burns bright, closer as
## it dims, at his heels after a stumble. A flare turns them to stone and they
## fall back. When the light is gone they catch him. Returns true when they did.
func _step_pack(delta: float, at: Dictionary) -> bool:
	var want := PACK_FAR + 6.0
	if s > Nights.START_CLEAR and not at.dawn:
		want = lerpf(PACK_NEAR + 0.9, PACK_FAR, smoothstep(0.08, 0.5, light))
		if _stumble_t < Tuning.number("stumble_window_s"):
			want = minf(want, PACK_NEAR)
		if light <= 0.0:
			want = 0.0
	if _dev_pack:
		want = PACK_NEAR
	var frozen := blaze > 0.5
	if frozen:
		want = maxf(want, _pack) + 4.0
	var rate := 9.0 if want > _pack else (6.0 if light <= 0.0 else 2.6)
	_pack = move_toward(_pack, want, rate * delta)
	_place_pack(delta, frozen)
	if _pack < PACK_NEAR + 1.0 and _growl_cd <= 0.0 and not frozen:
		sfx.play(Sfx.ROAR)
		_growl_cd = 4.0
	if _pack <= PACK_CATCH and not _invincible:
		_pack_caught = true
		_die("The light went out, and the pack caught him", false, true)
		return true
	return false

## Three stone cats running at his heels, staggered across the lanes. They
## run the same road he did: round stelae and blades, over walls and holes,
## low under lintels — never through stone.
const PACK_SPOTS := [Vector2(-1.4, 0.4), Vector2(1.4, 1.0), Vector2(0.0, 1.8)]
func _place_pack(delta: float, frozen: bool) -> void:
	var show := _pack < PACK_FAR + 1.0 and state == State.RUNNING or _pack_caught
	if _pack_nodes.is_empty():
		if not show:
			return
		for i in PACK_SPOTS.size():
			var n := JaguarModel.new()
			n.scale = Vector3.ONE * 0.95
			add_child(n)
			_pack_nodes.append(n)
			_pack_u.append(_u + PACK_SPOTS[i].x)
	for i in _pack_nodes.size():
		var n: JaguarModel = _pack_nodes[i]
		n.visible = show
		if not show:
			continue
		var spot: Vector2 = PACK_SPOTS[i]
		var ps := s - _pack - spot.y
		var want_u := clampf(_u + spot.x, -Nights.ROAD_W / 2.0 + 0.5, Nights.ROAD_W / 2.0 - 0.5)
		var lane := clampi(roundi(want_u / Nights.LANE_W), -1, 1)
		var ahead: Dictionary = world.occupant(ps + 1.0, lane, 1.6)
		if not ahead.is_empty() and ahead.kind in ["stela", "blades"]:
			# Stone in its lane: swerve to the nearest lane that's clear.
			for l in [lane - 1, lane + 1, lane - 2, lane + 2]:
				if l >= -1 and l <= 1:
					var o: Dictionary = world.occupant(ps + 1.0, l, 1.6)
					if o.is_empty() or not o.kind in ["stela", "blades"]:
						want_u = World.lane_u(l)
						lane = l
						break
		if _pack_u.size() <= i:
			_pack_u.append(want_u)
		_pack_u[i] = lerpf(_pack_u[i], want_u, 1.0 - exp(-9.0 * delta))
		var hop := 0.0
		var squash := 1.0
		var here: Dictionary = world.occupant(ps, roundi(_pack_u[i] / Nights.LANE_W), 1.8)
		if not here.is_empty():
			var d: float = (ps - here.s) / 1.8
			if here.kind in ["wall", "pit"]:
				hop = maxf(0.0, 1.0 - d * d) * (1.0 if here.kind == "wall" else 0.8)
			elif here.kind == "lintel":
				squash = lerpf(1.0, 0.72, clampf(1.6 - absf(d) * 1.8, 0.0, 1.0))
		n.position = world.point(ps, _pack_u[i], hop)
		n.scale = Vector3(0.95, 0.95 * squash, 0.95)
		n.rotation.y = atan2(-world.slope(ps), 1.0)
		n.frozen = frozen
		if not frozen:
			n.animate(delta, speed)

func _nearest_jaguar() -> float:
	var best := 24.0
	for j in _jags:
		if not j.frozen and j.state != "wait":
			best = minf(best, Vector2(j.pos.x - x, j.pos.z + s).length())
	return best

## The bats of Camazotz: blaze long and they come; let go and they lose you.
## They live in the runner's frame, so a chase reads the same at any speed.
func _step_bats(delta: float, h: Dictionary, at: Dictionary) -> void:
	if s > Nights.START_CLEAR and not at.dawn:
		if blaze > 0.55:
			_attraction += delta * 0.42 * Tuning.mul("bats") * h.bat * (1.0 + 0.08 * (at.n - 1))
		else:
			_attraction = maxf(0.0, _attraction - delta * 0.8)
		if _attraction >= 1.0:
			_attraction = 0.3
			var node := BatModel.new()
			add_child(node)
			if _tour:
				_events.append("bat")
			_bats.append({"node": node, "rel": Vector3(randf_range(-6.0, 6.0), 4.5, -randf_range(16.0, 21.0)),
				"vel": Vector3.ZERO, "gone": false, "flee": false, "life": 0.0})
			sfx.play(Sfx.BAT)
	for b in _bats.duplicate():
		b.life += delta
		var size_factor := lerpf(0.15, 1.35, smoothstep(0.0, 0.42, b.life))
		var hit_radius := BAT_HIT_R * size_factor
		var hunting: bool = not b.gone and not b.flee and b.life < 3.5
		var rel: Vector3 = b.rel
		var vel: Vector3 = b.vel
		if hunting:
			var to := Vector3(0.0, 1.4, 0.0) - rel
			var dist := to.length()
			var sp: float = BAT_SPEED + 0.59 * (at.n - 1)
			vel = vel.lerp(to / maxf(dist, 0.01) * sp, 1.0 - exp(-3.0 * delta))
			if dist < hit_radius * 1.6 and _slide_t > 0.0:
				# Ducked under it: it sweeps over his back and away.
				b.gone = true
				vel = Vector3(randf_range(-3.0, 3.0), 4.0, 6.0)
			elif dist < hit_radius and _shield_t <= 0.0:
				light = maxf(0.0, light - BAT_STEAL)
				b.gone = true
				vel = Vector3(randf_range(-4.0, 4.0), 5.0, -3.0)
				runner.stagger(rel.x)
				ui.flash_danger()
				sfx.play(Sfx.STUMBLE)
				sfx.vibrate(save, 40)
		else:
			var away := Vector3(signf(rel.x + 0.01) * 7.0, 4.0, -5.0)
			vel = vel.lerp(away, 1.0 - exp(-2.0 * delta))
		rel += vel * delta
		b.rel = rel
		b.vel = vel
		var node: BatModel = b.node
		node.position = Vector3(x, 0.0, -s) + rel
		node.scale = Vector3.ONE * size_factor
		if vel.length() > 0.1:
			node.rotation.y = atan2(-vel.x, -vel.z)
		node.animate(delta, 1.5 if hunting else 1.0)
		if b.life > 0.5 and (rel.length() > 30.0 or rel.y > 14.0):
			node.queue_free()
			_bats.erase(b)

# ---------------------------------------------------------------- falls ---
# Falls (falls.gd) holds each fall's poses; here he moves along the road, the
# dust flies, the jaguars land and the camera comes in close.

const FALL_TILT := 0.5 ## radians the shot tips down, so he shows above the page
const PUFF := Color("#E9D2AE")
var _fall_kind := "trip"
var _fall_from := 0.0 ## metres along the road the fall starts from
var _fall_y := 0.0 ## how high he was when it began (a failed jump)
var _fall_reach := 1.0 ## a pit's fall ends in the middle of the hole
var _fall_pit := {}
var _fall_hits := 0 ## how many of its knocks have sounded
var _fall_stop := 0.0 ## held breath left at the blow
var _fall_high := false ## the camera looks down from above, over what's beside him
var _fall_side := 1.0 ## which side the camera comes round
var _blow_s := -1.0 ## front face of what he hit
var _cat: JaguarModel ## the jaguar that has him
var _cat_from := Vector3.ZERO
var _cats_from: Array[Vector3] = []
var _dust: CPUParticles3D
var _dizzy: Node3D

func _begin_fall() -> void:
	_fall_kind = Falls.kind_of(death_cause)
	var spec: Dictionary = Falls.KINDS[_fall_kind]
	_fall_from = s
	if spec.has("anchor") and _blow_s > 0.0:
		_fall_from = _blow_s - float(spec.anchor)
	_blow_s = -1.0
	_fall_y = y
	_fall_hits = 0
	_fall_stop = spec.stop
	_fall_side = -signf(_u) if absf(_u) > 0.5 else 1.0
	_fall_high = false
	if not spec.has("eye"):
		if not _side_open(_fall_side):
			if _side_open(-_fall_side):
				_fall_side = -_fall_side
			else:
				_fall_high = true # something tall either side: look over it
	_fall_reach = 1.0
	_fall_pit = {}
	if _fell:
		_fall_pit = world.pit_at(x, -s)
		if not _fall_pit.is_empty():
			_fall_reach = clampf((_fall_pit.s0 + _fall_pit.s1) / 2.0 + 0.1 - s, -0.8, 3.0)
		sfx.play(Sfx.FALL)
	elif not _caught:
		_shake = 0.6
		sfx.play(Sfx.CRASH)
	runner.start_fall(_fall_kind)
	_begin_catch()

## Puts away everything a fall brought out (a new run, a second wind).
func _end_fall() -> void:
	world.clear_s = INF
	_cat = null
	_cats_from.clear()
	_fall_pit = {}
	runner.scale = Vector3.ONE * 1.2
	if _dizzy:
		_dizzy.visible = false
	if _dust:
		_dust.emitting = false
		_dust.visible = false

func _step_death(delta: float) -> void:
	# The blow lands, and time holds its breath for a few frames.
	if _fall_stop > 0.0:
		_fall_stop -= delta
		delta *= 0.12
	_death_t += delta
	var spec: Dictionary = Falls.KINDS[_fall_kind]
	runner.animate(delta, 0.0)
	var f := runner.fall
	var along := _fall_from + f[Falls.ALONG] * (_fall_reach if _fell else 1.0)
	var up := f[Falls.UP] + _fall_y * (1.0 - smoothstep(0.0, 0.4, _death_t))
	runner.position = world.point(along, _u, up)
	world.clear_s = along
	runner.rotation = Vector3(0.0, lerp_angle(runner.rotation.y, atan2(-world.slope(along), 1.0), 1.0 - exp(-10.0 * delta)),
		runner.rotation.z * exp(-10.0 * delta))
	var flat := f[Falls.SQUASH]
	runner.scale = Vector3(1.2 / sqrt(flat), 1.2 / sqrt(flat), 1.2 * flat)
	var hits: Array = spec.hits
	while _fall_hits < hits.size() and _death_t >= float(hits[_fall_hits][0]):
		_knock(hits[_fall_hits][1])
		_fall_hits += 1
	_step_catch(delta)
	_place_dizzy()
	# The light sinks but doesn't leave him: you see how it ended.
	light_r = move_toward(light_r, 2.4 if _caught else 3.4, delta * 5.0)
	_sight = move_toward(_sight, 16.0, delta * 25.0)
	blaze = 0.0
	runner.raise = 0.0
	for b in _bats:
		b.flee = true
	_step_bats(delta, Nights.HOUSES["dusk"], {"n": 1, "dawn": true})
	_update_camera(delta)
	_push_codex()
	if _death_t > float(spec.end):
		if not _second_wind_used and (save.has_pass() or save.bank >= Market.SECOND_WIND_COST or ads.offers()):
			state = State.OFFER
			ui.show_second_wind(0 if save.has_pass() else Market.SECOND_WIND_COST, save.bank)
		else:
			_finish_run()

## One knock of a fall: its sound, its dust, its shake.
func _knock(what: String) -> void:
	match what:
		"roar":
			sfx.play(Sfx.ROAR)
			return
		"smack":
			_spark_at(runner.position + Vector3(0.0, 1.3, -0.25))
			return # _begin_fall has made the noise
		"thud":
			sfx.play(Sfx.CRASH if _fell or _caught else Sfx.STUMBLE)
			sfx.vibrate(save, 70)
			_shake = maxf(_shake, 0.5)
		"scrape":
			sfx.play(Sfx.SLIDE)
	_puff(runner.position + Vector3(0.0, 0.15, 0.0), what == "thud")

func _puff(pos: Vector3, big: bool) -> void:
	if save.saver:
		return
	if _dust == null:
		_dust = CPUParticles3D.new()
		_dust.emitting = false
		_dust.one_shot = true
		_dust.amount = 18
		_dust.lifetime = 0.7
		_dust.explosiveness = 0.95
		_dust.local_coords = false
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.vertex_color_use_as_albedo = true
		mat.albedo_texture = _halo_mat.albedo_texture
		var quad := QuadMesh.new()
		quad.material = mat
		_dust.mesh = quad
		_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_dust.emission_sphere_radius = 0.35
		_dust.direction = Vector3.UP
		_dust.spread = 85.0
		_dust.gravity = Vector3(0.0, -0.8, 0.0)
		_dust.damping_min = 2.5
		_dust.damping_max = 4.0
		var fade := Gradient.new()
		fade.set_color(0, Color(PUFF, 0.75))
		fade.set_color(1, Color(PUFF, 0.0))
		_dust.color_ramp = fade
		var grow := Curve.new()
		grow.add_point(Vector2(0.0, 0.45))
		grow.add_point(Vector2(1.0, 1.0))
		_dust.scale_amount_curve = grow
		_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_dust)
	_dust.initial_velocity_min = 1.0 if big else 0.5
	_dust.initial_velocity_max = 3.0 if big else 1.4
	_dust.scale_amount_min = 0.5 if big else 0.3
	_dust.scale_amount_max = 1.0 if big else 0.6
	_dust.global_position = pos
	_dust.visible = true
	_dust.restart()

## Little suns circling his head once he's down.
func _place_dizzy() -> void:
	var from: float = Falls.KINDS[_fall_kind].get("dizzy", INF)
	if _death_t < from or runner.fall.is_empty():
		return
	if _dizzy == null:
		_dizzy = Node3D.new()
		add_child(_dizzy)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_texture = (_sparks[0].mesh as QuadMesh).material.albedo_texture
		var quad := QuadMesh.new()
		quad.size = Vector2(0.24, 0.24)
		quad.material = mat
		for i in 4:
			var star := MeshInstance3D.new()
			star.mesh = quad
			star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_dizzy.add_child(star)
	_dizzy.visible = true
	_dizzy.global_position = runner.head_global() + Vector3(0.0, 0.34, 0.0)
	_dizzy.scale = Vector3.ONE * smoothstep(from, from + 0.25, _death_t)
	for i in _dizzy.get_child_count():
		var a := _death_t * 4.2 + i * TAU / _dizzy.get_child_count()
		_dizzy.get_child(i).position = Vector3(cos(a) * 0.46, 0.05 * sin(a * 2.0), sin(a) * 0.46)

## Which jaguar has him, and where each of them leaps from.
func _begin_catch() -> void:
	_cat = null
	_cats_from.clear()
	if not _caught:
		return
	if _pack_caught:
		if _pack_nodes.is_empty():
			_place_pack(0.0, false) # a second stumble before they ever showed
		_cat = _pack_nodes[2]
		for n in _pack_nodes:
			n.visible = true
			n.frozen = false
			_cats_from.append(n.position)
	else:
		var nearest := INF
		for j in _jags:
			var d := Vector2(j.pos.x - x, j.pos.z + s).length()
			if d < nearest:
				nearest = d
				_cat = j.node
		if _cat:
			_cat.set_distant(false)
			_cat.visible = true
			_cat.frozen = false
	if _cat:
		_cat_from = _cat.position

## The catch: one lands on him and stands there; the rest of the pack close in.
func _step_catch(delta: float) -> void:
	if _cat == null or runner.fall.is_empty():
		return
	var wait: float = Falls.KINDS[_fall_kind].get("wait", 0.0)
	var t := (_death_t - wait) / 0.38
	if _pack_caught and t < 0.0:
		# Out of the dark, eyes first.
		for i in _pack_nodes.size():
			_pack_nodes[i].animate(delta, 6.0)
			_pack_nodes[i].position = _cats_from[i].lerp(runner.position + Vector3(PACK_SPOTS[i].x * 1.2, 0.0, 1.9 + PACK_SPOTS[i].y * 0.5), smoothstep(-1.2, 0.0, t))
		return
	if _pack_caught and _cats_from[2] == _cat_from:
		_cat_from = _cat.position # where that run-up ended
		for i in _pack_nodes.size():
			_cats_from[i] = _pack_nodes[i].position
		_cats_from[2] = Vector3.INF
	# Forepaws on his chest, or his back.
	var k := clampf(t, 0.0, 1.0)
	var land := runner.position + Vector3(0.0, 0.2, 0.0)
	land.y = 0.2
	_cat.position = _cat_from.lerp(land, k * (2.0 - k))
	_cat.position.y += sin(PI * k) * 0.95
	_cat.rotation.y = lerp_angle(_cat.rotation.y, 0.0 if _pack_caught else PI, 1.0 - exp(-14.0 * delta))
	_cat.pounce(t, _death_t)
	if not _pack_caught:
		return
	for i in 2:
		var n: JaguarModel = _pack_nodes[i]
		var side := signf(PACK_SPOTS[i].x)
		var to := runner.position * Vector3(1, 0, 1) + Vector3(side * 1.75, 0.0, -0.35 + 0.5 * i)
		var near := smoothstep(0.0, 1.0, clampf(t / 1.7, 0.0, 1.0))
		n.position = _cats_from[i].lerp(to, near)
		var face := runner.position - n.position
		n.rotation.y = lerp_angle(n.rotation.y, atan2(-face.x, -face.z), 1.0 - exp(-7.0 * delta))
		if near < 1.0:
			n.animate(delta, 7.0)
		else:
			n.pounce(1.3, _death_t + i * 1.7)

## Nothing tall between him and a camera on that [side] of him.
func _side_open(side: float) -> bool:
	var lane := clampi(roundi(_u / Nights.LANE_W + side), -1, 1)
	for d in range(-4, 5):
		for l in [lane, clampi(roundi(_u / Nights.LANE_W), -1, 1)]:
			var o := world.occupant(_fall_from + d, l, 0.6)
			if o.get("kind", "") in ["stela", "blades"] and not (l != lane and d >= 0):
				return false
	return true

## The chase camera, drawn in to where he fell.
func _fall_shot(shot: Array) -> Array:
	var body := runner.position + Vector3(0.0, 0.45, 0.0)
	var from: Vector3 = Falls.KINDS[_fall_kind].get("eye", Vector3(1.7, 2.5, 4.3))
	var eye := body + from * Vector3(_fall_side, 1.0, 1.0)
	if _fell:
		# Over the edge, looking down after him.
		eye = world.point(_fall_from + _fall_reach, _u, 3.5) + Vector3(_fall_side * 0.5, 0.0, 1.9)
	elif _caught:
		eye = body + Vector3(_fall_side * 2.5, 2.6, 4.0)
	if _fall_high and not _fell:
		eye = body + Vector3(_fall_side * 0.7, 4.7, 2.2)
	var k := smoothstep(0.02, 0.7, _death_t) * 0.9
	return [shot[0].lerp(eye, k), shot[1].lerp(body, smoothstep(0.0, 0.45, _death_t))]

# ---------------------------------------------------------------- light ---

## Tells the codex shading where the light is this frame: the Sunstone, the
## nearest braziers, and the dusk/dawn flood.
func _push_codex() -> void:
	var cands: Array = []
	for c in world.chunks():
		if c.s1 < s - 20.0 or c.s0 > s + 44.0:
			continue
		for b in c.braziers:
			var p: Vector3 = b.pos
			cands.append(Vector4(p.x, p.y, p.z, b.r))
	cands.sort_custom(func(a: Vector4, b: Vector4): return absf(a.z + s) < absf(b.z + s))
	_lights.resize(Codex.MAX_LIGHTS)
	for i in Codex.MAX_LIGHTS:
		_lights[i] = cands[i] if i < cands.size() else Vector4.ZERO
	var day := clampf(amb / AMB_FULL, 0.0, 1.0)
	var at := Nights.locate(maxf(s, 0.0))
	var bg := NIGHT_BG.lerp(DAWN_BG if at.dawn else DUSK_BG, day)
	_sky_material.set_shader_parameter("horizon", bg)
	_sky_material.set_shader_parameter("day", day)
	_env.background_color = bg
	# A flare throws the circle of light down the road.
	_light_c = (Vector3(x, 0.0, -s) if runner.fall.is_empty() else runner.position * Vector3(1, 0, 1)) + world.forward(maxf(s, 0.0)) * FLARE_AHEAD * blaze
	Codex.update(Vector4(_light_c.x, 0.0, _light_c.z, light_r), amb, _lights, bg, _time, _sight if state != State.TITLE else 1000.0)

func _make_halo() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.9))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.25, Color(1, 1, 1, 0.45))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo_mat.no_depth_test = true
	_halo_mat.albedo_texture = tex
	_halo_mat.albedo_color = Color(1.0, 0.8, 0.45, 0.34)
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	_halo = MeshInstance3D.new()
	_halo.mesh = quad
	_halo.material_override = _halo_mat
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)
	# A soft contact shadow anchors him to the road without a shadow map.
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.albedo_texture = tex
	shadow_mat.albedo_color = Color("#291028", 0.8)
	_shadow = MeshInstance3D.new()
	_shadow.mesh = PlaneMesh.new()
	_shadow.material_override = shadow_mat
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)

## Motes drifting in the air around the road: fireflies, ash, snow, embers —
## whatever the House breathes. They glow, so they show in the dark.
func _make_motes() -> void:
	_motes = CPUParticles3D.new()
	_motes.amount = 46
	_motes.lifetime = 6.0
	_motes.preprocess = 6.0
	_motes.local_coords = false
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(11.0, 2.5, 16.0)
	_motes.direction = Vector3(0, 1, 0)
	_motes.spread = 180.0
	_motes.initial_velocity_min = 0.05
	_motes.initial_velocity_max = 0.35
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Near-camera snow and embers used to add up to white discs over the
	# road. Fade them before the camera and composite over the paving.
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 1.5
	mat.distance_fade_max_distance = 5.5
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.58)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _halo_mat.albedo_texture
	quad.material = mat
	_motes.mesh = quad
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	_motes.color_ramp = fade
	add_child(_motes)
	_set_motes("jungle")
	_make_sparks()

## Four overlapping bursts cover a full trail at top speed. Share the star
## mesh and reuse emitters so collecting a drop never constructs a node.
func _make_sparks() -> void:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for row in 32:
		for col in 32:
			var uv := (Vector2(col, row) - Vector2(15.5, 15.5)).abs() / 15.5
			var edge := sqrt(uv.x) + sqrt(uv.y)
			var color := Color("#F2D6A3").lerp(Color("#E19133"), smoothstep(0.42, 0.92, edge))
			color.a = 1.0 - smoothstep(0.89, 1.09, edge)
			image.set_pixel(col, row, color)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = ImageTexture.create_from_image(image)
	var star := QuadMesh.new()
	star.size = Vector2(0.23, 0.29)
	star.material = mat
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.52, Color.WHITE)
	for i in 4:
		var burst := CPUParticles3D.new()
		burst.emitting = false
		burst.one_shot = true
		burst.amount = 12
		burst.explosiveness = 1.0
		burst.lifetime = 0.32
		burst.mesh = star
		burst.color_ramp = fade
		burst.direction = Vector3.UP
		burst.spread = 74
		burst.flatness = 0.04
		burst.gravity = Vector3(0, -8, 0)
		burst.initial_velocity_min = 2.2
		burst.initial_velocity_max = 5.3
		burst.scale_amount_min = 0.55
		burst.scale_amount_max = 1.15
		burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(burst)
		_sparks.append(burst)

func _clear_pickups() -> void:
	for burst in _sparks:
		burst.emitting = false
		burst.visible = false
	if ui:
		ui.clear_drop_effects()

func _spark_at(pos: Vector3) -> void:
	if save.saver:
		return
	var burst := _sparks[_spark_index]
	_spark_index = (_spark_index + 1) % _sparks.size()
	burst.global_position = pos
	burst.visible = true
	burst.restart()

func _set_motes(set_id: String) -> void:
	var key := set_id + "/" + Themes.event_id()
	if key == _mote_set or not MOTES.has(set_id):
		return
	_mote_set = key
	var m: Array = Themes.motes(MOTES, set_id)
	_motes.color = m[0]
	_motes.gravity = Vector3(0.0, m[1], 0.0)
	_motes.scale_amount_min = m[2] * 0.7
	_motes.scale_amount_max = m[2] * (0.97 if set_id == "jungle" else 1.5)

func _place_motes() -> void:
	_motes.global_position = Vector3(x, 1.6, -s - 7.0)

## The Sunstone's glow in his hand: small embers low at his side, a blaze held
## high.
func _place_halo(_delta: float) -> void:
	_halo.global_position = runner.stone_global()
	var size := lerpf(0.9, 2.6, blaze) * (0.35 + 0.65 * light)
	if state == State.TITLE:
		size = 0.94 + sin(_title_t * 2.6) * 0.045
	elif state == State.DYING or state == State.OFFER or state == State.RESULTS:
		size = 0.4
	_halo.scale = Vector3.ONE * size
	_shadow.visible = not _fell and (y <= 0.0 or not world.in_pit(x, -s))
	_shadow.position = Vector3(x, 0.022, -s)
	if not runner.fall.is_empty(): # wherever the fall has thrown him
		_shadow.position = Vector3(runner.position.x, 0.022, runner.position.z)
	_shadow.scale = Vector3(0.65, 1.0, 0.54 + 0.28 * runner.slide_weight) * (1.0 - clampf(y * 0.3, 0.0, 0.7))

# --------------------------------------------------------------- input ---

## Any touch or key on the title before the first run starts by itself
## (opening a page, the shop, Settings...) leaves the player there.
## The HUD gets first refusal on a press. Once a run owns a finger, track
## it in _input so an up or cancellation over the pause button cannot stick.
func _input(event: InputEvent) -> void:
	if _first_run_armed and event.is_pressed() and not event.is_echo() \
			and (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey):
		_first_run_armed = false
	if state != State.RUNNING or _touch_index < 0:
		return
	if event is InputEventScreenDrag and event.index == _touch_index:
		_track_swipe(event.position, false)
	elif event is InputEventScreenTouch and event.index == _touch_index and not event.pressed:
		_touch_index = -1
		if not event.canceled:
			_track_swipe(event.position, true)

func _unhandled_input(event: InputEvent) -> void:
	if state == State.RUNNING and _dash_to <= 0.0 and event is InputEventScreenTouch and event.pressed:
		if _touch_index == -1 and not event.canceled:
			_touch_index = event.index
			_touch_from = event.position
			_touch_t0 = Time.get_ticks_msec() * 0.001
			_swiped = false
			_tap_possible = true
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A:
				_move(-1)
			KEY_RIGHT, KEY_D:
				_move(1)
			KEY_UP, KEY_W:
				_jump()
			KEY_DOWN, KEY_S:
				_slide()
			KEY_SPACE:
				_flare()
			KEY_ESCAPE, KEY_P:
				_pause()

## Commit one direction per contact. Let an ambiguous diagonal develop
## before locking its axis. A deliberate drag that falls short is never a tap.
func _track_swipe(pos: Vector2, released: bool) -> void:
	if _swiped:
		return
	var d := pos - _touch_from
	var size := get_viewport().get_visible_rect().size
	var width := minf(size.x, size.y)
	var elapsed := Time.get_ticks_msec() * 0.001 - _touch_t0
	if d.length_squared() > pow(width * 0.021, 2):
		_tap_possible = false
	var threshold: float = SWIPE_MIN[clampi(save.swipe, 0, 2)] * width
	var along := maxf(absf(d.x), absf(d.y))
	var across := minf(absf(d.x), absf(d.y))
	# Accept a short, fast flick on release, without lowering the threshold
	# for a resting thumb or a long, slow drag.
	if released and elapsed <= 0.105 and along >= across * 1.4:
		threshold *= 0.74
	if along < threshold:
		if released and _tap_possible and elapsed < TAP_MAX_T:
			_flare()
		return
	if not released and along < across * 1.18 and along < threshold * 1.5:
		return
	_swiped = true
	if absf(d.x) > absf(d.y):
		_move(1 if d.x > 0.0 else -1)
	elif d.y < 0.0:
		_jump()
	else:
		_slide()

func _confirm_move(direction: Vector2, pulse_ms: int, blocked := false) -> void:
	if _autopilot or _shots or _tour or _video:
		return
	ui.show_move(_lane, direction, blocked)
	if save.vibration and _run_time >= _next_pulse:
		_next_pulse = _run_time + 0.075
		sfx.vibrate(save, pulse_ms)

func _move(dir: int) -> void:
	if state != State.RUNNING or _dash_to > 0.0:
		return
	var to := clampi(_lane + dir, -1, 1)
	if to == _lane:
		_confirm_move(Vector2(signi(dir), 0), 20, true)
		return
	_lane_from = _lane
	_lane = to
	_confirm_move(Vector2(signi(dir), 0), 9)
	_act_t = _run_time
	sfx.play(Sfx.LANE)
	_learn("swipe")
	_learn("dodge")

func _jump() -> void:
	if state != State.RUNNING or _dash_to > 0.0:
		return
	if y > 0.0 or vy > 0.0:
		# A late up swipe survives touchdown. Never grant an extra jump
		# at the apex, and let a deliberate downward dive take priority.
		if vy < 0.0 and not _slide_queued and not _autopilot:
			var remaining := (vy + sqrt(vy * vy + 2.0 * GRAVITY * y)) / GRAVITY
			if remaining <= JUMP_BUFFER:
				_jump_queued = true
		return
	# Being taught to jump and swiped early: the leap waits for the moment
	# that clears it, so doing as told always works.
	if _coach == "jump":
		var best := speed * 0.22 + 0.4
		if _coach_s - s > best + 0.6:
			_jump_at = _coach_s - best
			_confirm_move(Vector2.UP, 12)
			_learn("jump")
			return
	if _jump_at <= 0.0:
		_confirm_move(Vector2.UP, 12)
	_jump_at = 0.0
	_jump_queued = false
	_slide_hold = 0.0
	_slide_t = 0.0
	_slide_queued = false
	vy = JUMP_V
	_jumps += 1
	_act_t = _run_time
	sfx.play(Sfx.JUMP)
	_learn("jump")

## On the ground: a slide. In the air: dive back down and slide on landing.
func _slide() -> void:
	if state != State.RUNNING or _dash_to > 0.0:
		return
	_jump_queued = false
	_jump_at = 0.0
	# A down swipe in midair ends coaching immediately. Remember the
	# beam before _learn clears the cue so the landing still gets the hold.
	if _coach == "slide":
		_slide_hold = _coach_s + 1.2
	if not _slide_queued:
		_confirm_move(Vector2.DOWN, 14)
	if y > 0.0 or vy > 0.0:
		vy = minf(vy, DIVE_V)
		_slide_queued = true
		_learn("slide")
		return
	if _slide_t <= 0.0:
		_slides += 1
		sfx.play(Sfx.SLIDE)
	_slide_t = SLIDE_T
	_act_t = _run_time
	_learn("slide")

func _flare_cost() -> float:
	return FLARE_COST * Tuning.mul("flare_cost")

func _jag_warn() -> float:
	return JAG_WARN * Tuning.mul("jaguar_warning")

## A tap: the Sunstone flares, throwing its light far down the road. It costs
## light, so with too little left it only fizzles.
func _flare() -> void:
	if state != State.RUNNING or _dash_to > 0.0 or _flare_cd > 0.0:
		return
	_flare_cd = FLARE_CD
	if light <= _flare_cost() + 0.03 and not _invincible:
		sfx.play(Sfx.FIZZLE)
		ui.pop(tr("Too little light"))
		return
	light = maxf(light - _flare_cost(), 0.02)
	_flare_t = FLARE_TIME
	_run_flares += 1
	_confirm_move(Vector2.ZERO, 23)
	sfx.play(Sfx.FLARE)
	_learn("flare")

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			_pause()
			# An ad covers the game too: that isn't leaving it.
			if what == NOTIFICATION_APPLICATION_PAUSED and online and ui and not ads.on_screen():
				_left_at = Time.get_unix_time_from_system()
				online.track("app_leave", {"screen": ui.screen, "seconds": int((Time.get_ticks_msec() - _back_ms) / 1000.0)})
			if online:
				online.flush_now()
		NOTIFICATION_APPLICATION_RESUMED:
			if _left_at > 0.0:
				if Time.get_unix_time_from_system() - _left_at > 300.0:
					online.refresh_config()
				online.track("app_return", {"away": int(Time.get_unix_time_from_system() - _left_at)})
				_left_at = 0.0
				_back_ms = Time.get_ticks_msec()
			# Notifications may have been allowed in the phone's settings meanwhile.
			if push:
				push.register()
			# Android forgets a surface's frame-rate wish when it comes back.
			if not FileAccess.file_exists("user://perf_hz"):
				_lock_refresh()

## Android back (routed through the UI layer, which keeps listening while the
## tree is paused): pause, resume, close a modal, or leave.
func _on_back() -> void:
	if ui.close_modal():
		return
	if state == State.RUNNING:
		_pause()
	elif state == State.PAUSED:
		_resume()
	elif state == State.TITLE:
		get_tree().quit()
	elif state == State.OFFER:
		_finish_run() # back declines the second wind
	elif state == State.RESULTS:
		_leave_results(_go_title)

# -------------------------------------------------------------- placing ---

## [delta] < 0 snaps everything into place (title, restarts).
func _place_runner(delta := -1.0) -> void:
	runner.position = Vector3(x, y, -s)
	if state == State.TITLE:
		runner.rotation = Vector3.ZERO
		return
	# He faces the way he's actually moving: down the road, plus his drift.
	# Both follow a smoothed velocity, eased again, so frame-time noise never
	# reaches his body.
	var dxds := clampf(_x_vel_s / maxf(speed, 1.0), -1.0, 1.0)
	var target_yaw := atan2(-dxds * 0.45, 1.0)
	var target_lean := clampf(-_x_vel_s * 0.025, -0.22, 0.22)
	if delta < 0.0:
		_yaw = target_yaw
		_lean = target_lean
	else:
		_yaw = lerp_angle(_yaw, target_yaw, 1.0 - exp(-12.0 * delta))
		_lean = lerpf(_lean, target_lean, 1.0 - exp(-13.0 * delta))
	runner.rotation = Vector3(0.0, _yaw, _lean)

# --------------------------------------------------------------- camera ---

## Ease toward the lane, anticipate the bend and follow a fraction of a jump.
## At dash height lift the whole shot so the landing is still in view.
func _chase(delta: float) -> Array:
	var center := world.center(s)
	var want := lerpf(center, x, 0.58)
	var turn := (world.center(s + CAM_AHEAD) - center) * 0.65
	var lift := maxf(y * 0.19, y - 1.35)
	var ease := 1.0 if delta < 0.0 else 1.0 - exp(-5.0 * delta)
	# A double swipe or a fast bend can outrun a plain follow spring.
	# Keep some room on screen outside the runner even at maximum speed.
	_cam_x = lerpf(_cam_x, want, ease)
	# Ease into the framing limit on double swipes.
	var gap := _cam_x - x
	var framed := _cam_x
	if absf(gap) > 1.45:
		framed = x + signf(gap) * (1.45 + 0.60 * tanh((absf(gap) - 1.45) / 0.60))
	_cam_turn = lerpf(_cam_turn, turn, ease)
	_cam_lift = lerpf(_cam_lift, lift, ease)
	# Pivot about the runner so steering into a bend never pushes him to the edge.
	var base := Vector3(framed, _cam_lift, -s)
	var turn_offset := _cam_turn * CAM_BACK / CAM_AHEAD
	return [base + Vector3(-turn_offset, CAM_UP, CAM_BACK), base + Vector3(_cam_turn, 0, -CAM_AHEAD)]

## Dev: `files/dev_face` puts the title camera right at his face.
var _dev_face := FileAccess.file_exists("user://dev_face")

## The title shot: low, in front of him, the temple rising behind.
func _title_shot() -> Array:
	var sway := sin(_title_t * 0.36) * 0.17
	var base := Vector3(x, 0.0, -s)
	if _dev_face:
		return [base + Vector3(0.2, 1.55, -1.0), base + Vector3(0.0, 1.5, 0.0)]
	var viewport := get_viewport().get_visible_rect().size
	var zoom := maxf(1.0, viewport.aspect() * 1.61)
	return [base + Vector3(0.74 + sway, 1.17, -3.5 * zoom), base + Vector3(0, 0.88, 0)]

func _update_camera(delta: float) -> void:
	var shot: Array
	if state == State.TITLE:
		shot = _title_shot()
	else:
		shot = _chase(delta)
		if _intro_t < 1.0:
			var t := _intro_t * _intro_t * (3.0 - 2.0 * _intro_t)
			var from := _title_shot()
			# Sweep around his shoulder. A straight blend crosses the runner and
			# turns the camera almost vertically down halfway through the shot.
			var arc := sin(PI * t)
			# Aim at the runner's plane throughout the swing. Interpolating
			# distant aim points makes him slide from edge to edge on screen.
			var aim: Vector3 = shot[0].lerp(shot[1], CAM_BACK / (CAM_BACK + CAM_AHEAD))
			shot = [from[0].lerp(shot[0], t) + Vector3(3.6, 0.7, 0) * arc,
				from[1].lerp(aim, t)]
	if not runner.fall.is_empty():
		shot = _fall_shot(shot)
	camera.position = shot[0]
	camera.look_at(shot[1])
	if not runner.fall.is_empty():
		# As the page opens, lift him into the free part of the screen above it.
		var end: float = Falls.KINDS[_fall_kind].end
		camera.rotate_object_local(Vector3.RIGHT, -FALL_TILT * smoothstep(end - 0.35, end + 0.45, _death_t))

func _apply_shake(delta: float) -> void:
	if _shake <= 0.0:
		return
	_shake = maxf(_shake - delta * 1.6, 0.0)
	var m := _shake * _shake * 0.35
	camera.position += Vector3(sin(_time * 51.0), sin(_time * 67.0), 0.0) * m

# ----------------------------------------------------------- environment ---

func _make_environment() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = DUSK_BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = false
	env.fog_enabled = false
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# The page: bark-paper grain, multiplied in by the world's own shader (a
	# separate full-screen layer cost a whole pass of fill on big phones).
	# 256 px of grain per tile at the UI's scale.
	var ui_scale := get_viewport().get_visible_rect().size.x / 720.0
	Codex.set_grain(_grain_texture(), 0.0 if FileAccess.file_exists("user://perf_nograin") else 0.25, 256.0 * maxf(ui_scale, 1.0) * float(DisplayServer.screen_get_size().x) / get_viewport().get_visible_rect().size.x)
	_build_sky()

## Draw the sky in the environment background pass. It does not need a
## camera-centred mesh or a per-frame transform.
var _sky_material: ShaderMaterial
var _sun_clouds: MeshInstance3D
var _sky_event: String

func _build_sky() -> void:
	if not _sky_material:
		_sky_material = ShaderMaterial.new()
		_sky_material.shader = preload("res://scripts/sky.gdshader")
		_sky_material.set_shader_parameter("ridges", _ridgeline())
		_env.sky = Sky.new()
		_env.sky.radiance_size = Sky.RADIANCE_SIZE_32
		_env.sky.sky_material = _sky_material
		_env.background_mode = Environment.BG_SKY
		_sun_clouds = MeshInstance3D.new()
		_sun_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		_sun_clouds.material_override = mat
		add_child(_sun_clouds)
	_sky_event = Themes.event_id()
	var bands := Themes.sky()
	var sky := Mesher.new()
	Models.sky(sky, Models.at(Vector3(0, 0, 81)), Themes.event().get("sky", []))
	_sun_clouds.mesh = sky.commit()
	_sky_material.set_shader_parameter("sunset", bands[3])
	_sky_material.set_shader_parameter("zenith", bands[7])

## Two layers of hills and stepped temples in one lookup along the horizon.
## Generated once, with no extra geometry or random numbers from the run.
static func _ridgeline() -> Texture2D:
	var img := Image.create(1024, 1, false, Image.FORMAT_RG8)
	for i in img.get_width():
		var u := 2.0 * i / img.get_width() - 1.0
		var far := 0.45 + 0.13 * sin(u * 22.0) + 0.09 * sin(u * 42.0) + 0.025 * cos(u * 137.0)
		var close := 0.22 + 0.07 * cos(u * 33.0) + 0.035 * sin(u * 70.0)
		for center in [-0.72, -0.29, 0.18, 0.55]:
			var offset := absf(u - center)
			var step := floorf(offset / 0.018)
			var peak := 0.76 if offset < 0.023 else 0.7 - step * 0.076
			close = maxf(close, peak)
		img.set_pixel(i, 0, Color(far, close, 0))
	return ImageTexture.create_from_image(img)

## White paper with the fibres and specks of beaten bark: multiplied over the
## world it leaves colours alone and adds the grain.
static func _grain_texture() -> Texture2D:
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	img.fill(Color(1, 1, 1))
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in 2600:
		var v := r.randf_range(0.84, 0.95)
		img.set_pixel(r.randi() % n, r.randi() % n, Color(v, v * 0.97, v * 0.92))
	for i in 90:
		var px := r.randi() % n
		var py := r.randi() % n
		var len := r.randi_range(8, 30)
		var v := r.randf_range(0.9, 0.96)
		for k in len:
			img.set_pixel(posmod(px + k, n), posmod(py + int(k * r.randf_range(-0.2, 0.2)), n), Color(v, v * 0.97, v * 0.93))
	return ImageTexture.create_from_image(img)

# ------------------------------------------------------------ autopilot ---

## A simple bot for device checks: reads each lane ahead, changes lane round
## what blocks it, jumps walls and pits, slides under lintels, takes sun-drop
## lines when it's safe, and flares when a jaguar wakes.
func _drive(delta: float) -> void:
	_auto_cd = maxf(_auto_cd - delta, 0.0)
	var look := speed * 0.8 + 3.0
	# Per lane: [metres to the nearest danger, what it needs].
	var lanes := {-1: [99.0, ""], 0: [99.0, ""], 1: [99.0, ""]}
	var drops := {-1: 99.0, 0: 99.0, 1: 99.0}
	for c in world.chunks():
		if c.s1 < s - 2.0 or c.s0 > s + look + 2.0:
			continue
		for o in c.obstacles:
			if o.get("hit", false):
				continue
			var ahead: float = o.s - o.depth / 2.0 - s
			if ahead < -o.depth - 0.3 or ahead > look:
				continue
			var d: Dictionary = World.DANGER[o.kind]
			var need := "jump" if d.jump else ("slide" if d.slide else "block")
			for lane in ([-1, 0, 1] if o.lane == World.ALL else [o.lane]):
				if ahead < lanes[lane][0]:
					lanes[lane] = [ahead, need]
		for pit in c.pits:
			var ahead: float = pit.s0 - s
			if ahead < -World.ROW or ahead > look:
				continue
			var lane: int = pit.c0 / 2 - 1
			if ahead < lanes[lane][0]:
				lanes[lane] = [ahead, "jump"]
		for d in c.drops:
			var ahead: float = d.s - s
			if not d.taken and ahead > 0.5 and ahead < look:
				var lane := clampi(roundi(world.u_of(d.pos.x, d.pos.z) / Nights.LANE_W), -1, 1)
				drops[lane] = minf(drops[lane], ahead)
	var wakes := false
	for j in _jags:
		var ahead: float = -j.pos.z - s
		if j.state == "wait":
			wakes = wakes or (ahead > 2.0 and ahead < speed * 1.3 + 4.0)
		elif ahead > -1.0 and ahead < look and ahead < lanes[j.lane][0]:
			lanes[j.lane] = [ahead, "block"]
	var here: Array = lanes[_lane]
	# Blocked ahead: go round, to the side lane that's clear longest.
	if here[1] == "block":
		var best := _lane
		var best_d := -1.0
		for to in [_lane - 1, _lane + 1]:
			if to < -1 or to > 1:
				continue
			var l: Array = lanes[to]
			var free: float = 99.0 if l[1] != "block" else l[0]
			if l[0] < 1.0 and l[0] > -2.0 and l[1] == "block":
				continue # alongside it: changing now would clip it
			if free > best_d:
				best_d = free
				best = to
		if best != _lane:
			_move(best - _lane)
			_auto_cd = 0.25
	elif here[1] == "jump" and here[0] < speed * 0.2 + 0.4 and here[0] > -0.5:
		_jump()
	elif here[1] == "slide" and here[0] < speed * 0.3 + 0.6:
		_slide()
	elif _auto_cd <= 0.0 and drops[_lane] > 50.0:
		# Nothing here: drift toward a line of sun-drops if its lane is clear.
		for to in [_lane - 1, _lane + 1]:
			if to < -1 or to > 1:
				continue
			if drops[to] < look and lanes[to][0] > drops[to] + 4.0 and absf(lanes[to][0]) > 2.0:
				_move(to - _lane)
				_auto_cd = 0.6
				break
	if not _dev_noflare and blaze < 0.2 and (wakes or (light > 0.7 and randf() < delta * 0.2)):
		_flare()

# --------------------------------------------------------------- profiling ---

func _tour_frame(delta: float) -> void:
	if _ph == "":
		return
	_ph_frames += 1
	_ph_time += delta
	if delta > 0.025:
		print("[spike] %5.1fms %-12s %s" % [delta * 1000.0, _ph, ",".join(_prev_events) if not _prev_events.is_empty() else "-"])
	_ph_max = maxf(_ph_max, delta)
	if delta > 0.020:
		_ph_j20 += 1
	if delta > 0.034:
		_ph_j33 += 1
	_ph_draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_ph_prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	_ph_proc += Performance.get_monitor(Performance.TIME_PROCESS)

## Ends the phase being measured (printing it) and starts [name].
func _phase(name: String) -> void:
	if _ph != "" and _ph_frames > 0:
		var n := float(_ph_frames)
		print("[profile] %-16s fps %5.1f  avg %5.1fms  worst %5.1fms  >20ms %3d  >34ms %3d  draws %4d  prims %4dk  script %4.1fms  mem %dMB" % [
			_ph, n / _ph_time, _ph_time / n * 1000.0, _ph_max * 1000.0, _ph_j20, _ph_j33,
			int(_ph_draws / n), int(_ph_prims / n / 1000.0), _ph_proc / n * 1000.0,
			int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)])
	_ph = name
	_ph_frames = 0
	_ph_time = 0.0
	_ph_max = 0.0
	_ph_j20 = 0
	_ph_j33 = 0
	_ph_draws = 0.0
	_ph_prims = 0.0
	_ph_proc = 0.0

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

## The tour: title, every shop shelf, every page, runs through each House
## (and a dawn), the results page — twice, so the second lap shows the game
## warm (shaders compiled, caches full).
func _run_tour() -> void:
	print("[profile] screen %s, refresh %.0f Hz, renderer %s" % [
		str(DisplayServer.screen_get_size()), DisplayServer.screen_get_refresh_rate(),
		RenderingServer.get_current_rendering_method()])
	await _wait(3.0)
	_tour_seed = 777
	for lap in 2:
		print("[profile] --- lap %d ---" % (lap + 1))
		_phase("title")
		await _wait(5.0)
		for i in ui.market_tabs.size():
			ui._market_tab = i
			if i == 0:
				ui._open_market()
			else:
				ui._fill_market()
			_phase("shop:" + Shop.SHELVES[i])
			await _wait(3.0)
		ui._market.visible = false
		ui._free_preview()
		for page in [["glyphs", ui._open_glyphs], ["records", ui._open_records], ["daily", ui._open_daily],
				["offerings", ui._open_offerings], ["settings", ui._open_settings], ["ranks", ui._open_ranks]]:
			page[1].call()
			_phase(page[0])
			await _wait(3.0)
			ui.close_modal()
		_phase("title-again")
		await _wait(2.0)
		_autopilot = true
		_invincible = true
		for start in [0.0, 140.0, 280.0, 400.0, 455.0, 625.0, 795.0]:
			_dev_start = start
			_start_run()
			_phase("run@%dm" % int(start))
			await _wait(12.0)
			_phase("")
			_go_title()
			await _wait(1.0)
		# The end of a run: the results page.
		_invincible = false
		_dev_start = 30.0
		_start_run()
		await _wait(2.0)
		_die("Profiling")
		await _wait(1.4)
		if state == State.OFFER or state == State.DYING:
			_finish_run()
		_phase("results")
		await _wait(4.0)
		_phase("")
		_autopilot = false
		_go_title()
		await _wait(1.0)
	# What the GPU spends its time on: the same stretch of road with one
	# feature off at a time.
	print("[profile] --- experiments (same road) ---")
	_autopilot = true
	_invincible = true
	for exp in ["base", "msaa-2x", "no-msaa", "no-grain", "no-ink", "scale-0.8", "base"]:
		_set_experiment(exp, true)
		_dev_start = 140.0
		_start_run()
		await _wait(1.5)
		_phase("exp:" + exp)
		await _wait(9.0)
		_phase("")
		_set_experiment(exp, false)
		_go_title()
		await _wait(1.0)
	_autopilot = false
	_invincible = false
	print("[profile] done")

func _set_experiment(name: String, on: bool) -> void:
	match name:
		"no-msaa":
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED if on else Viewport.MSAA_4X
		"msaa-2x":
			get_viewport().msaa_3d = Viewport.MSAA_2X if on else Viewport.MSAA_4X
		"no-grain":
			Codex.set_grain(_grain_texture(), 0.0 if on else 1.0)
		"no-ink":
			Codex.world().next_pass = null if on else Codex.outline()
			Codex.glow().next_pass = null if on else Codex.outline()
		"scale-0.8":
			get_viewport().scaling_3d_scale = 0.8 if on else 1.0

# ------------------------------------------------------------ promo video ---

## Live footage for the store video: the autopilot runs (it can't die) through
## each House of the first two nights, then the pack, dawn and the shop. The
## host screen-records and cuts at the "[video]" marks. The save is never
## written (no run ends).
func _run_video() -> void:
	Themes.choose_event("none")
	_spawn_runner()
	_tour_seed = 2024
	await _wait(3.0)
	_go_title()
	print("[video] title")
	await _wait(6.0)
	_autopilot = true
	_invincible = true
	for n in [1, 2]:
		var plan := Nights.plan(n, _tour_seed)
		var starts := Nights.house_starts(n)
		for k in plan.size():
			_go_title()
			_dev_start = starts[k] + (5.0 if n == 1 and k == 0 else 1.0)
			_start_run()
			print("[video] house:%s" % plan[k])
			await _wait(11.0)
	# The light failing, the pack at his heels.
	_go_title()
	_dev_start = 120.0
	_dev_pack = true
	_start_run()
	print("[video] pack")
	await _wait(2.0)
	light = 0.2
	await _wait(7.0)
	_dev_pack = FileAccess.file_exists("user://dev_pack")
	# Through the last House into the sunrise.
	_go_title()
	_dev_start = Nights.start(2) - 40.0
	_start_run()
	print("[video] dawn")
	await _wait(10.0)
	_autopilot = false
	_invincible = false
	_dev_start = 0.0
	_go_title()
	await _wait(1.5)
	ui._market_tab = 0
	ui._open_market()
	print("[video] shop")
	await _wait(6.0)
	for i in [1, 2, 3]:
		ui._market_tab = i
		ui._fill_market()
		print("[video] shop:" + Shop.SHELVES[i])
		await _wait(2.5)
	ui._market.visible = false
	ui._free_preview()
	ui._open_glyphs()
	print("[video] glyphs")
	await _wait(4.0)
	ui.close_modal()
	ui._open_daily()
	print("[video] daily")
	await _wait(4.0)
	ui.close_modal()
	print("[video] done")

# ------------------------------------------------------------ store shots ---

func _run_pages() -> void:
	await _wait(5.0)
	ui.feel_every = 1
	for page: Array in [["settings", ui._open_settings], ["developer", ui._open_developer], ["language", ui._open_language],
			["howto", ui._open_howto], ["legal", ui._open_legal], ["account", ui._open_account], ["email", ui._open_email],
			["push", ui.ask_for_push], ["records", ui._open_records], ["daily", ui._open_daily], ["glyphs", ui._open_glyphs],
			["offerings", ui._open_offerings], ["ranks", ui._open_ranks], ["shop", ui._open_market],
			["gift", ui.show_reward_offer.bind(50)], ["wind", ui.show_second_wind.bind(100, 500)], ["pause", ui.show_pause],
			["results", ui.show_results.bind("Hit a stone wall", 12420, 80, 14900, false, {}, [] as Array[String], "Night 2, 40% to dawn")]]:
		page[1].call()
		await _wait(1.6)
		print("[page] ", page[0])
		await _wait(1.6)
		if page[0] == "push":
			ui._confirm_page.visible = false # closing it properly would turn reminders off
		ui.close_modal()
	ui.show_title(save)
	print("[page] done")

## Freezes the frame for the host to capture, then carries on.
func _hold(name: String) -> void:
	get_tree().paused = true
	print("[shot] " + name)
	await get_tree().create_timer(3.0, true, false, true).timeout
	get_tree().paused = false

func _shot_run(start: float, blaze: float, light_v: float) -> void:
	_go_title()
	_dev_start = start
	_autopilot = true
	_invincible = true
	_force_blaze = blaze
	_start_run()
	_intro_t = 1.0
	runner.use_chase(true)
	light = light_v

## Waits (up to [timeout] seconds) until [cond] holds.
func _until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while t < timeout and not cond.call():
		await get_tree().process_frame
		t += get_process_delta_time()

## Jaguars staged round the runner: [offsets] are (across, ahead) metres.
## [on_road]: x is a place across the road (u) rather than from him.
func _shot_jaguars(offsets: Array, on_road := false) -> void:
	for o in offsets:
		_add_jaguar(world.point(s + o.y, o.x) if on_road else Vector3(x + o.x, 0.0, -(s + o.y)))

func _run_shots() -> void:
	Themes.choose_event("none")
	_spawn_runner()
	_tour_seed = 2024
	await _wait(4.0)
	_go_title()
	await _wait(4.0)
	await _hold("01_title")
	# A leap over a low wall, mid-air.
	_shot_run(70.0, 0.35, 0.85)
	await _wait(2.5) # past the House banner
	await _until(func(): return y > 0.75 and vy > 0.0 and world.occupant(s + 1.0, _lane, 0.6).get("kind", "") in ["wall", "pit"], 25.0)
	await _hold("02_leap")
	# A flare in the House of Jaguars: they stand frozen in the light.
	_shot_run(186.0, 1.0, 0.95)
	await _wait(3.6) # past the House banner
	# In the lanes he isn't in, so none stands where he runs.
	var others: Array = [-1, 0, 1].filter(func(l): return l != _lane)
	_shot_jaguars([Vector2(World.lane_u(others[0]), 8.0), Vector2(World.lane_u(others[1]), 10.0),
		Vector2(World.lane_u(others[0]), 15.0), Vector2(World.lane_u(_lane), 19.0)], true)
	await _wait(0.15)
	await _hold("03_flare")
	# The light failing, the pack at his heels.
	_shot_run(120.0, 0.0, 0.18)
	_dev_pack = true
	_pack = PACK_NEAR
	await _wait(2.6)
	light = 0.18
	await _hold("04_pack")
	_dev_pack = FileAccess.file_exists("user://dev_pack")
	# The House of Fire, wherever this seed puts it.
	var fire_s := 0.0
	for n in range(2, 6):
		var plan := Nights.plan(n, _tour_seed)
		var k := plan.find("fire")
		if k >= 0:
			fire_s = Nights.house_starts(n)[k] + 30.0
			break
	_shot_run(fire_s, 0.6, 0.9)
	await _wait(3.5)
	await _hold("05_fire")
	# Dawn.
	_shot_run(Nights.start(2) - 22.0, 0.0, 0.7)
	await _wait(0.9)
	await _hold("06_dawn")
	_force_blaze = -1.0
	_invincible = false
	_autopilot = false
	_go_title()
	await _wait(1.5)
	# The shop, Ixchel in the preview.
	ui._market_tab = 0
	ui._shop_sel["Runners"] = "ixchel"
	ui._open_market()
	await _wait(2.5)
	await _hold("07_shop")
	ui._market.visible = false
	ui._free_preview()
	ui._open_glyphs()
	await _wait(1.5)
	await _hold("08_glyphs")
	ui.close_modal()
	print("[shot] done")

func _profile(delta: float) -> void:
	_fps_t += delta
	_prof_n += 1
	_prof_draws = maxi(_prof_draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	_prof_prims = maxi(_prof_prims, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	_prof_max_dt = maxf(_prof_max_dt, delta)
	if state == State.RUNNING:
		var rot := runner.rotation
		_prof_jit = maxf(_prof_jit, maxf(absf(angle_difference(rot.y, _prof_last_rot.y)), absf(rot.z - _prof_last_rot.z)))
		_prof_last_rot = rot
	if _fps_t > 2.0:
		var vp := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		print("[sunstone] fps %d cpu %.1fms gpu %.1fms proc %.1fms maxdt %.1fms draws %d prims %dk s %.0f jit %.3f peak_draws %d peak_prims %d" % [
			Engine.get_frames_per_second(),
			RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
			RenderingServer.viewport_get_measured_render_time_gpu(vp),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			_prof_max_dt * 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, s, _prof_jit, _prof_draws, _prof_prims])
		_prof_draws = 0
		_prof_prims = 0
		_prof_jit = 0.0
		_fps_t = 0.0
		_prof_n = 0
		_prof_max_dt = 0.0

## Asks a 90/120 Hz screen to run at 60 Hz, so every frame shows for the
## same time (a game rendering 60–80 fps on a 90 Hz screen judders).
func _lock_refresh() -> void:
	var hz := DisplayServer.screen_get_refresh_rate()
	if hz > 61.0 and Engine.has_singleton("SunstoneGoogleSignIn"):
		# (Android plugin objects don't list their methods to has_method().)
		var plugin := Engine.get_singleton("SunstoneGoogleSignIn")
		var rates := str(plugin.call("setRefreshRate", 60.0))
		print("[sunstone] display offers %s Hz; asked for 60" % rates)
		if "60" in rates.split(","):
			# The screen will run at 60: render exactly that, evenly.
			Engine.max_fps = 60

## Dev-only perf switches, read from user:// flag files so a device build can be
## profiled without rebuilding: perf_nomsaa, perf_novsync, perf_scale (file
## contents = 3D render scale, e.g. 0.8), perf_nograin.
func _dev_perf_flags() -> void:
	_dev_scaled = FileAccess.file_exists("user://perf_nomsaa") or FileAccess.file_exists("user://perf_scale")
	if FileAccess.file_exists("user://perf_nomsaa"):
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	if FileAccess.file_exists("user://perf_novsync"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if FileAccess.file_exists("user://perf_scale"):
		_render_scale = clampf(FileAccess.get_file_as_string("user://perf_scale").to_float(), 0.5, 1.0)
		get_viewport().scaling_3d_scale = _render_scale
