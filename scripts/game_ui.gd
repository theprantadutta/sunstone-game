class_name GameUI
extends CanvasLayer
## Every screen, composed from UiKit's codex pieces: title, HUD, pause,
## settings, results. The 3D world is always the background; menus are codex
## pages that unfold over it.
##
## Layout is anchor-based throughout, so it holds on any aspect ratio (tall
## 20:9 phones included) and re-flows if the window changes size.

signal run_pressed
signal daily_pressed
signal pause_pressed
signal dash_pressed
signal update_pressed
signal resume_pressed
signal home_pressed
signal again_pressed
signal settings_changed
signal back_requested
signal account_reset ## signed out or deleted: the phone starts fresh
signal looks_changed
signal second_wind_accepted
signal second_wind_declined
signal second_wind_by_ad

var _save: SaveData
var _online: Online
var _ads: Ads
var _store: Store
var _ranks: Control
var _ranks_board := "dusk"
var _ranks_body: Control
var _account: Control
var _email: Control
var _legal: Control
var _legal_doc := "privacy"
var _top := 28.0 ## below the status bar / camera cutout

var _title: Control
var _wordmark: UiKit.Wordmark
var _best: UiKit.ScoreChip
var _free_btn: UiKit.GlyphButton
var _hud: Control
var _move_cue: MoveCue
var danger_signs: DangerSigns
var _distance: Label ## "Night 2"
var _house: Label
var _metres: Label
var _dawn: DawnTrack
var _banner: Banner
var _drops: Label
var _meter: UiKit.SunMeter
var _hint: UiKit.HintStrip
var _dash_btn: UiKit.GlyphButton
var _update_btn: UiKit.GlyphButton
var _danger: UiKit.DangerFlash
var _pause: Control
var _settings: Control
var _developer: Control
var _language: Control
var _results: Control
var feel_every := 5 ## "How was that run?" after every so many runs (0 = never; from /config)
var run_facts := {} ## what the last run was, for that question's answer
var _records: Control
var _howto: Control
var _confirm_page: Control
var push: Push ## set by the game: the Settings switch and the ask page
var _daily: Control
var _glyphs: Control
var _offerings: Control
var _bank: UiKit.ScoreChip
var _menu_icons := {} ## page name → GlyphIcon, for badges
var _market: Control
var _market_body: Control
var _market_tab := 0
var _title_tracked := false ## title_shown is sent once per session
var _market_note: Label
var _offer: Control
var _day_tag: Label
var _dark: TextureRect
var _flare_rect: ColorRect

## A freehand cinnabar rule between two registers of a page.
class Rule:
	extends Control
	var seed := 0
	func _init(s := 0) -> void:
		seed = s
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		UiKit.draw_rule(self, Vector2(0, size.y / 2.0), Vector2(size.x, size.y / 2.0), UiKit.CINNABAR, 3.0, seed)

## A number written in Maya bar-and-dot numerals.
class MayaNumber:
	extends Control
	var value := 0
	var unit := 9.0
	var color := UiKit.CINNABAR
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_value(v: int) -> void:
		value = v
		queue_redraw()
	func _draw() -> void:
		UiKit.draw_maya_number(self, Vector2.ZERO, value, unit, color)

## The way to dawn. Gold marks the distance run and each dot starts a House.
class DawnTrack:
	extends Control
	var sheet: Texture2D
	var t := 0.0
	var dawn := false
	var _word: Label

	func _ready() -> void:
		_word = UiKit.label(tr("Dawn"), UiKit.text_font(900), 22, UiKit.IVORY, 5, UiKit.PLUM)
		_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UiKit.fit(_word, 150, 14)
		add_child(_word)
		GameUI._pin(_word, GameUI.TOP_RIGHT, Rect2(-166, -12, 160, 36))

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_progress(v: float, at_dawn: bool) -> void:
		if absf(v - t) > 0.001 or at_dawn != dawn:
			t = v
			if at_dawn != dawn:
				dawn = at_dawn
				_word.label_settings.font_color = UiKit.GOLD if dawn else UiKit.IVORY
			queue_redraw()
	func _draw() -> void:
		var y := size.y - 14.0
		var x0 := 6.0
		var x1 := size.x - 6.0
		var start := Vector2(x0, y)
		var end := Vector2(x1, y)
		draw_line(start, end, UiKit.PLUM, 14.0, true)
		draw_line(start, end, Color("#686799"), 6.0, true)
		var xp := lerpf(x0, x1, clampf(t, 0.0, 1.0))
		draw_line(start, Vector2(xp, y), UiKit.GOLD, 7.0, true)
		for f in [1.0 / 3.0, 2.0 / 3.0]:
			var hx := lerpf(x0, x1, f)
			draw_circle(Vector2(hx, y), 9.0, UiKit.PLUM, true, -1, true)
			draw_circle(Vector2(hx, y), 5.5, UiKit.GOLD if t >= f else UiKit.IVORY, true, -1, true)
		UiKit.HudArt.stamp(self, sheet, UiKit.HudArt.DAWN, Vector2(xp, y))

## A handful of sparks curve toward the counter. Draw them together, under
## the labels, with no hit boxes or per-pickup nodes. Scoring is immediate.
class DropFlight extends Control:
	var sheet: Texture2D
	const DURATION := 0.42
	const LIMIT := 5
	var target: Control
	var _origins := PackedVector2Array()
	var _ages := PackedFloat32Array()
	var _next := 0
	var _flash := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		process_mode = Node.PROCESS_MODE_PAUSABLE
		_origins.resize(LIMIT)
		_ages.resize(LIMIT)
		clear()

	func clear() -> void:
		_ages.fill(DURATION)
		_flash = 0.0
		set_process(false)
		queue_redraw()

	func launch(pos: Vector2) -> void:
		_origins[_next] = get_global_transform_with_canvas().affine_inverse() * pos
		_ages[_next] = 0.0
		_next = (_next + 1) % LIMIT
		set_process(true)

	func _process(delta: float) -> void:
		_flash = maxf(0.0, _flash - delta * 5.0)
		var moving := false
		for i in LIMIT:
			if _ages[i] < DURATION:
				_ages[i] += delta
				if _ages[i] >= DURATION:
					_flash = 1.0
				moving = true
		queue_redraw()
		set_process(moving or _flash > 0.0)

	func _draw() -> void:
		if not target:
			return
		var end := target.position + target.size * 0.5
		if _flash > 0.0:
			draw_arc(end, 17.0 + 19.0 * (1.0 - _flash), 0.0, TAU, 24, Color(UiKit.GOLD, _flash), 3.0, true)
		for i in LIMIT:
			var t := _ages[i] / DURATION
			if t >= 1.0:
				continue
			var start := _origins[i]
			var bend := Vector2(size.x * 0.97, start.y - 68.0)
			var p := start.bezier_interpolate(bend, Vector2(bend.x, end.y + 85.0), end, t)
			for k in range(1, 6):
				var u := maxf(0.0, t - k * 0.018)
				var dot_pos := start.bezier_interpolate(bend, Vector2(bend.x, end.y + 85.0), end, u)
				UiKit.HudArt.stamp(self, sheet, UiKit.HudArt.DOT, dot_pos,
						(7.0 - k) / 9.0, Color(UiKit.GOLD, 0.68 - k * 0.11))
			var glow := 8.0 + 3.0 * sin(t * PI)
			UiKit.HudArt.stamp(self, sheet, UiKit.HudArt.SPARK, p, glow / 10.0)

var _flights: DropFlight

func clear_drop_effects() -> void:
	if _flights:
		_flights.clear()

func collect_drop(screen_position: Vector2) -> void:
	_flights.launch(screen_position)

## A short callout that names the House you just entered, then fades.
class Banner:
	extends Control
	signal finished
	var _title := ""
	var _sub := ""
	var _life := 0.0
	var _t := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		modulate.a = 0.0
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	func show_banner(title: String, sub: String, life := 2.8) -> void:
		_title = title
		_sub = sub
		_life = life
		_t = 0.0
		queue_redraw()
	func _process(delta: float) -> void:
		if _life > 0.0:
			_life -= delta
			_t += delta
			modulate.a = clampf(minf(_t / 0.25, _life / 0.5), 0.0, 1.0)
			pivot_offset = size / 2.0
			scale = Vector2.ONE * (1.0 + 0.04 * maxf(0.0, 1.0 - _t / 0.25))
			if _life <= 0.0:
				finished.emit()
		elif modulate.a > 0.0:
			modulate.a = 0.0
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var face := UiKit.glyph_block(r, 0, 0.0)
		draw_colored_polygon(face, Color(UiKit.PLUM, 0.89))
		UiKit.draw_ink(self, face, Color(UiKit.GOLD, 0.85), 2.0)
		var big := UiKit.display_font()
		var small := UiKit.text_font(900)
		# Shrunk to fit: House names run long in some languages.
		var bs := 34
		while bs > 22 and big.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, bs).x > size.x - 40:
			bs -= 1
		var ss := 26
		while ss > 16 and small.get_string_size(_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x > size.x - 40:
			ss -= 1
		draw_string(big, Vector2(0, size.y * 0.46), _title, HORIZONTAL_ALIGNMENT_CENTER, size.x, bs, UiKit.IVORY)
		draw_string(small, Vector2(0, size.y * 0.46 + 36), _sub, HORIZONTAL_ALIGNMENT_CENTER, size.x, ss, UiKit.GOLD)

func _ready() -> void:
	UiKit.on_tap = _on_tap
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_top = _safe_top() + 28.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_BACK:
		_back()
		get_viewport().set_input_as_handled()

## Android delivers one press of back both as a key and as a request, and a
## heavy frame (rebuilding the world) can push the second a frame or more
## later. Count it once: ignore anything within a few frames or 300 ms.
var _last_back := -1000
var _last_back_frame := -1000
func _back() -> void:
	var now := Time.get_ticks_msec()
	var frame := Engine.get_process_frames()
	if now - _last_back < 300 or frame - _last_back_frame <= 4:
		return
	_last_back = now
	_last_back_frame = frame
	back_requested.emit()

# ------------------------------------------------- what players look at ---
#
# Screens and taps are noticed here, in one place, so a new page only needs a
# line in SCREENS and a new button only an id.

## Page variable → its name in our analytics, topmost first.
const SCREENS := {"_gift": "gift_offer", "_confirm_page": "confirm", "_language": "language", "_howto": "howto",
	"_legal": "legal", "_email": "email", "_account": "account", "_developer": "developer", "_settings": "settings", "_records": "records",
	"_daily": "daily_dusk", "_glyphs": "glyphs", "_offerings": "offerings", "_market": "shop", "_ranks": "ranks",
	"_pause": "pause", "_offer": "second_wind", "_results": "results", "_hud": "run", "_title": "title"}
const LOOK_EVERY := 0.2 ## seconds between looks at which screen is up

var screen := "" ## the screen the player is on
var _gift: Control ## the between-runs gift offer, while it's up
var _look_t := 0.0
var _looked_ms := 0
var _stay := 0.0 ## seconds on this screen, time in the background left out
var _offers_seen := {} ## ad placements counted as shown on this screen

func _screen_now() -> String:
	for v: String in SCREENS:
		var page: Variant = get(v)
		if is_instance_valid(page) and page.visible and not page.is_queued_for_deletion():
			return SCREENS[v]
	return ""

func _watch_screen(delta: float) -> void:
	_look_t += delta
	if _look_t < LOOK_EVERY or _online == null:
		return
	_look_t = 0.0
	var now := Time.get_ticks_msec()
	_stay += minf((now - _looked_ms) / 1000.0, 1.0)
	_looked_ms = now
	var name := _screen_now()
	if name == screen or name == "":
		return
	_online.track("screen_open", {"name": name, "from": screen, "stay": int(_stay)})
	screen = name
	if _online.firebase:
		_online.firebase.crash_keys({"screen": name})
	_stay = 0.0
	_offers_seen.clear()

## Every tap on a button (UiKit.tapped). The page is read off the button
## itself: the watcher may be a moment behind.
func _on_tap(button: Control, id: String) -> void:
	var on := ""
	for v: String in SCREENS:
		var page: Variant = get(v)
		if is_instance_valid(page) and page.is_ancestor_of(button):
			on = SCREENS[v]
			break
	_online.track("tap", {"button": id if id != "" else "unnamed", "screen": on})

## Counts an ad button once per visit to a screen, when it's really drawn.
func _count_offer(button: UiKit.GlyphButton, placement: String) -> void:
	button.draw.connect(func():
		if not _offers_seen.has(placement):
			_offers_seen[placement] = true
			_online.track("ad_offer", {"placement": placement}))

## True while a page covers the world (any menu page, pause, results).
func page_open() -> bool:
	for page in [_confirm_page, _language, _howto, _legal, _email, _account, _developer, _settings, _records, _daily, _glyphs, _offerings, _market, _ranks, _pause, _results]:
		if page and is_instance_valid(page) and page.visible:
			return true
	return false

## Closes the page on top (settings, records...), as its X would; true when one was open.
func close_modal() -> bool:
	for page in [_gift, _confirm_page, _language, _howto, _legal, _email, _account, _developer, _settings, _records, _daily, _glyphs, _offerings, _market, _ranks]:
		if page and is_instance_valid(page) and page.visible and not page.is_queued_for_deletion():
			var close: Callable = page.get_meta("close")
			close.call()
			return true
	return false

## Draws every letter once, invisibly, at the sizes the game uses, so a
## banner, a pop or the results page never stalls rasterising glyphs mid-run.
## One size a frame, after the splash: all at once held up the first frame.
class FontWarmup:
	extends Control
	const DISPLAY := [52, 46, 30, 34, 38, 28, 26, 24, 88, 92, 48, 42, 36, 32, 22, 21, 19, 16]
	const TEXT := [24, 26, 28, 22, 30, 32, 21, 23, 20, 34]
	var _text := ""
	var _step := 0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		var text := ""
		for c in range(32, 127):
			text += char(c)
		text += "áéíóúñ·’—…"
		# Every letter the current language uses (each once), from its translations.
		var tr_obj := TranslationServer.get_translation_object(TranslationServer.get_locale())
		if tr_obj:
			var seen := {}
			for m in tr_obj.get_translated_message_list():
				for c in m:
					if c.unicode_at(0) > 126 and not seen.has(c):
						seen[c] = true
						text += c
		_text = text
	func _draw() -> void:
		var font: Font = UiKit.display_font()
		var size := 0
		if _step < DISPLAY.size():
			size = DISPLAY[_step]
		else:
			var k := _step - DISPLAY.size()
			if k >= TEXT.size() * 2:
				return
			font = UiKit.text_font(900 if k % 2 == 0 else 800)
			size = TEXT[k / 2]
		draw_string(font, Vector2(0, 10), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1, 0.004))
	func _process(_delta: float) -> void:
		_step += 1
		if _step > DISPLAY.size() + TEXT.size() * 2:
			queue_free()
		else:
			queue_redraw()

func setup(save: SaveData, online: Online, ads: Ads, store: Store) -> void:
	_save = save
	_online = online
	_ads = ads
	_store = store
	_store.purchase_finished.connect(func(_id: String, message: String):
		if _market and is_instance_valid(_market) and _market.visible:
			_fill_market()
			if message != "" and _market_note:
				_market_note.text = message
		_refresh_title())
	_build_title()
	_build_hud()
	_danger = UiKit.DangerFlash.new()
	_root().add_child(_danger)
	_danger.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Darkness at the edges: a radial vignette, faded in as the light fails.
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.02, 0.06, 0.0))
	grad.set_color(1, Color(0.02, 0.02, 0.06, 0.95))
	grad.add_point(0.55, Color(0.02, 0.02, 0.06, 0.15))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.55)
	tex.fill_to = Vector2(1.05, 1.05)
	tex.width = 256
	tex.height = 256
	_dark = TextureRect.new()
	_dark.texture = tex
	_dark.stretch_mode = TextureRect.STRETCH_SCALE
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.modulate.a = 0.0
	_dark.visible = false
	_root().add_child(_dark)
	_root().move_child(_dark, 0)
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flare_rect = ColorRect.new()
	_flare_rect.color = Color("#FFE6A8")
	_flare_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flare_rect.modulate.a = 0.0
	_flare_rect.visible = false
	_root().add_child(_flare_rect)
	_flare_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## The camera-cutout (notch, Dynamic Island) inset, in UI units.
func _safe_top() -> float:
	var safe := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	var vp := get_viewport().get_visible_rect().size
	if screen.y <= 0 or OS.get_name() not in ["Android", "iOS"]:
		return 0.0
	return safe.position.y * vp.y / float(screen.y)

var _root_control: Control
func _root() -> Control:
	if _root_control == null:
		_root_control = Control.new()
		_root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_root_control)
		_root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return _root_control

## A full-screen screen layer.
func _layer() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root().add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

## Pins [c] by anchors (0..1 of the parent) plus pixel offsets.
static func _pin(c: Control, anchors: Rect2, offsets: Rect2) -> void:
	c.anchor_left = anchors.position.x
	c.anchor_top = anchors.position.y
	c.anchor_right = anchors.position.x + anchors.size.x
	c.anchor_bottom = anchors.position.y + anchors.size.y
	c.offset_left = offsets.position.x
	c.offset_top = offsets.position.y
	c.offset_right = offsets.position.x + offsets.size.x
	c.offset_bottom = offsets.position.y + offsets.size.y

const TOP_LEFT := Rect2(0, 0, 0, 0)
const TOP_RIGHT := Rect2(1, 0, 0, 0)
const TOP_CENTER := Rect2(0.5, 0, 0, 0)
const BOTTOM_CENTER := Rect2(0.5, 1, 0, 0)
const CENTER := Rect2(0.5, 0.5, 0, 0)

func _hide_all() -> void:
	for c in [_title, _hud, _pause, _settings, _results, _offer]:
		if c:
			c.visible = false

# ---------------------------------------------------------------- title ---

## Keep text readable over bright scenery without a screen-sized overlay.
func _shade(parent: Control, bottom: bool) -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(UiKit.NIGHT, 0.0))
	grad.set_color(1, Color(UiKit.NIGHT, 0.96 if bottom else 0.74))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 2
	tex.height = 128
	tex.fill_from = Vector2(0, 0 if bottom else 1)
	tex.fill_to = Vector2(0, 1 if bottom else 0)
	var rect := TextureRect.new()
	rect.texture = tex
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	if bottom:
		_pin(rect, Rect2(0, 1, 1, 0), Rect2(0, -500, 0, 500))
	else:
		_pin(rect, Rect2(0, 0, 1, 0), Rect2(0, 0, 0, _top + 265))

func _build_title() -> void:
	_title = _layer()
	_shade(_title, true)
	_wordmark = UiKit.Wordmark.new()
	_title.add_child(_wordmark)
	_pin(_wordmark, TOP_CENTER, Rect2(-320, _top + 6, 640, 300))

	var run := UiKit.GlyphButton.new(tr("Run"), UiKit.GlyphButton.Kind.PRIMARY)
	run.id = "run"
	run.font_size = 54
	_title.add_child(run)
	_pin(run, BOTTOM_CENTER, Rect2(-210, -400, 420, 120))
	run.pressed.connect(func(): run_pressed.emit())

	_best = UiKit.ScoreChip.new()
	_title.add_child(_best)
	_free_btn = _free_drops_button()
	_free_btn.font_size = 26
	_title.add_child(_free_btn)
	_pin(_free_btn, BOTTOM_CENTER, Rect2(8, -268, 312, 78))
	_free_btn.visible = false
	_ads.rewarded_ready_changed.connect(func(_ready: bool): _place_free_button())
	_place_free_button()

	# The menu: one glyph per page of the codex, labelled underneath.
	var menu := [
		[UiKit.GlyphIcon.Icon.DAILY, "Daily dusk", _open_daily],
		[UiKit.GlyphIcon.Icon.OFFERINGS, "Offerings", _open_offerings],
		[UiKit.GlyphIcon.Icon.MARKET, "Shop", _open_market],
		[UiKit.GlyphIcon.Icon.GLYPHS, "Glyphs", _open_glyphs],
		[UiKit.GlyphIcon.Icon.RANKS, "Ranks", _open_ranks],
		[UiKit.GlyphIcon.Icon.RECORDS, "Records", _open_records],
	]
	var gap := 116.0
	var x0 := -gap * (menu.size() - 1) / 2.0
	for i in menu.size():
		var item: Array = menu[i]
		var b := UiKit.GlyphIcon.new(item[0])
		_title.add_child(b)
		_pin(b, BOTTOM_CENTER, Rect2(x0 + gap * i - 42, -158, 84, 84))
		b.pressed.connect(item[2])
		_menu_icons[item[1]] = b
		var l := UiKit.label(tr(item[1]), UiKit.text_font(900), 22, UiKit.IVORY, 4, UiKit.PLUM)
		UiKit.fit(l, 110.0, 14) # translations run longer than the gap between icons
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_title.add_child(l)
		_pin(l, BOTTOM_CENTER, Rect2(x0 + gap * i - 58, -70, 116, 34))

	# The sun-drops you hold.
	_bank = UiKit.ScoreChip.new(true)
	_title.add_child(_bank)
	# The first wing starts at _top + 70, independent of viewport width.
	_pin(_bank, TOP_LEFT, Rect2(24, _top, 184, 52))
	var bank_glyph := UiKit.DropGlyph.new(30)
	_bank.add_child(bank_glyph)
	bank_glyph.position = Vector2(15, 11)

	var gear := UiKit.GlyphIcon.new(UiKit.GlyphIcon.Icon.SETTINGS)
	_title.add_child(gear)
	_pin(gear, TOP_RIGHT, Rect2(-108, _top, 84, 84))
	gear.pressed.connect(_open_settings)

	# A downloaded update, waiting for a restart (AppUpdates).
	_update_btn = UiKit.GlyphButton.new(tr("Restart to update"), UiKit.GlyphButton.Kind.SECONDARY)
	_update_btn.id = "restart_to_update"
	_update_btn.font_size = 26
	_title.add_child(_update_btn)
	_pin(_update_btn, TOP_CENTER, Rect2(-190, _top + 312, 380, 76))
	_update_btn.pressed.connect(func(): update_pressed.emit())
	_update_btn.visible = false

func show_title(save: SaveData) -> void:
	# Shown again while already up (progress synced, a look changed): no replay.
	var already := _title.visible and not _hud.visible
	if not _title_tracked and _online:
		_title_tracked = true
		_online.track("title_shown", {"runs": save.runs, "launches": save.launches, "ms": Time.get_ticks_msec()})
	_hide_all()
	if save.best > 0:
		_best.set_text(tr("Best %s m") % UiKit.thousands(save.best), save.best)
	else:
		_best.set_text(tr("Carry the sun to dawn"))
	_title.visible = true
	if not already:
		_wordmark.replay()
	_refresh_title()

## The free sun-drops sit beside the best score while there's an ad to watch.
func _place_free_button() -> void:
	_free_btn.visible = _free_drops_left()
	_pin(_best, BOTTOM_CENTER, Rect2(-320, -258, 312, 58) if _free_btn.visible else Rect2(-170, -258, 340, 58))

## Bank and menu badges: what's waiting since you last looked.
func _refresh_title() -> void:
	_place_free_button()
	_bank.set_text(UiKit.thousands(_save.bank))
	_menu_icons["Offerings"].badge = _save.offering_ready(MayaCalendar.today_local())
	_menu_icons["Glyphs"].badge = Glyphs.unclaimed(_save) > 0
	var today := MayaCalendar.today_utc()
	_menu_icons["Daily dusk"].badge = _save.daily_best(today) < 0

## One projection layer tracks the road. Show only the closest landing so a
## pair hunting the same lane cannot double the badge or hide the runner.
class DangerSigns:
	extends Control
	var paw := Vector2.ZERO
	var radius := 0.0
	var charge := 0.0
	var bat := Vector2.ZERO
	var dive := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func reset() -> void:
		if radius > 0.0 or dive > 0.0:
			radius = 0.0
			dive = 0.0
			queue_redraw()

	func mark_pounce(pos: Vector2, extent: float, progress: float) -> void:
		paw = pos
		radius = clampf(extent, 23.0, 95.0)
		charge = progress
		queue_redraw()

	func mark_bat(pos: Vector2, progress: float) -> void:
		bat = pos
		dive = progress
		queue_redraw()

	func _draw() -> void:
		if radius > 0.0:
			var r := radius
			var heat := UiKit.GOLD.lerp(Color("#FF6943"), charge)
			var rim := UiKit.ellipse(paw, r, r * 0.36, 0.0, 32)
			draw_colored_polygon(rim, Color(UiKit.PLUM, 0.48))
			draw_polyline(UiKit.closed(rim), UiKit.PLUM, 6.0, true)
			draw_polyline(UiKit.closed(rim), heat, 3.5, true)
			# A paw stamp and a closing ring show where and when it lands.
			var c := paw + Vector2.UP * (r * 0.36 + 21.0)
			draw_line(paw, c, heat, 3.0, true)
			draw_circle(c, 21.0, UiKit.PLUM, true, -1, true)
			draw_arc(c, 19.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.035, charge), 32, heat, 3.5, true)
			draw_colored_polygon(UiKit.ellipse(c + Vector2.DOWN * 5, 8.0, 6.1, 0.0, 16), heat)
			for side in [-1.0, 1.0]:
				draw_circle(c + Vector2(4 * side, -8), 3.2, heat, true, -1, true)
				draw_circle(c + Vector2(10 * side, -3), 2.8, heat, true, -1, true)
		if dive > 0.0:
			var p := bat + Vector2.DOWN * 35.0
			var chevron := PackedVector2Array([p + Vector2(-13, -6), p + Vector2(0, 4), p + Vector2(13, -6)])
			draw_polyline(chevron, UiKit.PLUM, 10, true)
			draw_polyline(chevron, UiKit.GOLD.lerp(Color("#FF7045"), dive), 5.5, true)

## A short acknowledgement near the thumb, below the playing field.
## Use the three lane marks as a frame of reference for every move.
class MoveCue:
	extends Control
	var lane := 0
	var direction := Vector2.ZERO
	var blocked := false
	var age := 0.0
	const DURATION := 0.42

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		hide()
		set_process(false)

	func pulse(target: int, move: Vector2, at_edge: bool) -> void:
		lane = target
		direction = move
		blocked = at_edge
		age = 0.0
		modulate.a = 1.0
		show()
		set_process(true)
		queue_redraw()

	func clear() -> void:
		hide()
		set_process(false)

	func _process(delta: float) -> void:
		age += delta
		if age >= DURATION:
			clear()
			return
		modulate.a = 1.0 - smoothstep(0.21, DURATION, age)
		if age < 0.2:
			queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var accent := Color("#FF8666") if blocked else UiKit.JADE
		var kick := 1.0 - smoothstep(0.0, 0.14, age)
		var left := center + Vector2.LEFT * 52.0
		var right := center + Vector2.RIGHT * 52.0
		var plate := PackedVector2Array()
		for i in 13:
			plate.append(right + Vector2.UP.rotated(i * PI / 12.0) * 27.0)
		for i in 13:
			plate.append(left + Vector2.DOWN.rotated(i * PI / 12.0) * 27.0)
		draw_colored_polygon(plate, UiKit.PLUM)
		for i in [-1, 0, 1]:
			var p: Vector2 = center + Vector2.RIGHT * (48.0 * i)
			if i != lane:
				draw_circle(p, 5, UiKit.IVORY, true, -1, true)
				continue
			draw_circle(p, 20 + kick * 3, accent if direction != Vector2.ZERO else UiKit.GOLD, true, -1, true)
			if direction == Vector2.ZERO:
				UiKit.draw_kin(self, p, 13, 1.0, 2.0)
			elif blocked:
				var edge := p + direction * 8.0
				draw_line(edge + Vector2.UP * 10, edge + Vector2.DOWN * 10, UiKit.PLUM, 4, true)
				draw_line(p - direction * 10.0, p + direction * 3.0, UiKit.PLUM, 4, true)
			else:
				var wing := direction.orthogonal() * 9.0
				var tip := p + direction * (7.0 - kick * 5.0)
				var base := tip - direction * 10.0
				draw_polyline(PackedVector2Array([base + wing, tip, base - wing]), UiKit.PLUM, 5, true)

# ------------------------------------------------------------------ hud ---

static func _drop_region(sheet: Texture2D) -> AtlasTexture:
	var icon := AtlasTexture.new()
	icon.atlas = sheet
	icon.region = Rect2((UiKit.HudArt.DROP.position + Vector2(2, 2)) * 2, Vector2(68, 68))
	return icon

func _build_hud() -> void:
	_hud = _layer()
	_shade(_hud, false)
	danger_signs = DangerSigns.new()
	_hud.add_child(danger_signs)
	danger_signs.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_move_cue = MoveCue.new()
	_hud.add_child(_move_cue)
	_pin(_move_cue, BOTTOM_CENTER, Rect2(-90, -103, 180, 68))
	var sheet := UiKit.HudArt.build(self)
	_flights = DropFlight.new()
	_flights.sheet = sheet
	_hud.add_child(_flights)
	_flights.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_distance = UiKit.label("", UiKit.display_font(), 40, UiKit.IVORY, 6, UiKit.PLUM)
	_hud.add_child(_distance)
	_pin(_distance, TOP_LEFT, Rect2(28, _top, 240, 60))
	_house = UiKit.label("", UiKit.text_font(900), 24, UiKit.GOLD, 4, UiKit.PLUM)
	_hud.add_child(_house)
	_pin(_house, TOP_LEFT, Rect2(30, _top + 58, 244, 36))
	_metres = UiKit.label("", UiKit.text_font(900), 30, UiKit.IVORY, 4, UiKit.PLUM)
	_hud.add_child(_metres)
	_pin(_metres, TOP_LEFT, Rect2(30, _top + 95, 232, 44))

	var glyph := TextureRect.new()
	glyph.texture = _drop_region(sheet)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hud.add_child(glyph)
	_flights.target = glyph
	_pin(glyph, TOP_RIGHT, Rect2(-238, _top + 24, 34, 34))
	_drops = UiKit.label("", UiKit.text_font(900), 30, UiKit.GOLD, 5, UiKit.PLUM)
	_drops.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hud.add_child(_drops)
	_pin(_drops, TOP_RIGHT, Rect2(-196, _top + 17, 82, 48))

	# During a daily dusk, the day's name sits below the distance.
	_day_tag = UiKit.label("", UiKit.text_font(900), 24, UiKit.OCHRE_LIGHT, 8)
	_hud.add_child(_day_tag)
	_pin(_day_tag, TOP_LEFT, Rect2(32, _top + 136, 300, 36))

	_meter = UiKit.SunMeter.new()
	_meter.sheet = sheet
	_hud.add_child(_meter)
	_pin(_meter, TOP_CENTER, Rect2(-75, _top - 10, 150, 190))

	var pause := UiKit.GlyphIcon.new(UiKit.GlyphIcon.Icon.PAUSE)
	pause.pause_sheet = sheet
	_hud.add_child(pause)
	_pin(pause, TOP_RIGHT, Rect2(-108, _top, 84, 84))
	pause.pressed.connect(func(): pause_pressed.emit())

	_dawn = DawnTrack.new()
	_dawn.sheet = sheet
	_hud.add_child(_dawn)
	_pin(_dawn, Rect2(0, 0, 1, 0), Rect2(28, _top + 176, -56, 44))

	_pop = UiKit.label("", UiKit.display_font(), 34, UiKit.OCHRE_LIGHT, 10)
	_pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop.hide()
	_hud.add_child(_pop)
	_pin(_pop, TOP_CENTER, Rect2(-260, _top + 270, 520, 60))
	_pop.pivot_offset = Vector2(260, 30)
	_banner = Banner.new()
	_banner.finished.connect(_next_pop)
	_hud.add_child(_banner)
	# Above the vanishing point so the first hazard stays visible.
	_pin(_banner, TOP_CENTER, Rect2(-260, _top + 242, 520, 104))

	_hint = UiKit.HintStrip.new()
	_hud.add_child(_hint)
	_pin(_hint, Rect2(0.5, 0.74, 0, 0), Rect2(-270, 0, 540, 112))

	# The head start, offered for the first moments of a run.
	_dash_btn = UiKit.GlyphButton.new(tr("Head start"))
	_dash_btn.id = "head_start"
	_hud.add_child(_dash_btn)
	_pin(_dash_btn, Rect2(0.5, 0.88, 0, 0), Rect2(-170, -50, 340, 96))
	_dash_btn.pressed.connect(func(): dash_pressed.emit())
	_dash_btn.visible = false

## A new version has downloaded: the title offers to restart into it.
func show_update_ready() -> void:
	_update_btn.visible = true

## Offers the head start ([count] held) for a few seconds.
func show_dash(count: int) -> void:
	_dash_btn.text = tr("Head start  ×%d") % count if count > 1 else tr("Head start")
	if _dash_btn._label:
		_dash_btn._label.text = _dash_btn.text
	_dash_btn.modulate.a = 1.0
	_dash_btn.visible = true

func hide_dash() -> void:
	if not _dash_btn.visible:
		return
	var tw := _dash_btn.create_tween()
	tw.tween_property(_dash_btn, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func(): _dash_btn.visible = false)

## [day_name] is the tzolk'in day during a daily dusk, "" otherwise.
func show_hud(day_name := "") -> void:
	_hide_all()
	_day_tag.text = tr("Daily dusk: %s") % day_name if day_name != "" else ""
	_day_tag.label_settings.font_size = 24
	UiKit.fit(_day_tag, 300.0, 16)
	_flights.clear()
	_last_metres = -1
	_last_drops = -1
	_move_cue.clear()
	danger_signs.reset()
	_clear_pops()
	_last_night = -1
	_last_house = ""
	_hud.visible = true

func show_move(lane: int, direction: Vector2, blocked: bool) -> void:
	_move_cue.pulse(lane, direction, blocked)

func set_run_numbers(metres: int, drop_count: int) -> void:
	if metres != _last_metres:
		_last_metres = metres
		_metres.text = tr("%s m") % UiKit.thousands(metres)
	if drop_count != _last_drops:
		if drop_count > _last_drops and _last_drops >= 0:
			if _pickup:
				_pickup.kill()
			_drops.pivot_offset = Vector2(0, 24)
			_drops.scale = Vector2.ONE * 1.18
			_pickup = _drops.create_tween()
			_pickup.tween_property(_drops, "scale", Vector2.ONE, 0.21).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_last_drops = drop_count
		_drops.text = str(drop_count)
		_drops.label_settings.font_size = 30
		UiKit.fit(_drops, 74.0, 14)

var _last_metres := -1
var _last_drops := -1
var _pickup: Tween
var _last_night := -1
var _last_house := ""
var _at_dawn := false

## Which night, which House, and how far to dawn (0..1).
func set_night(n: int, house: String, t: float, dawn: bool) -> void:
	if n != _last_night:
		_last_night = n
		_distance.text = tr("Night %d") % n
		_distance.label_settings.font_size = 40
		UiKit.fit(_distance, 240.0, 16)
	if house != _last_house or dawn != _at_dawn:
		_last_house = house
		_at_dawn = dawn
		_house.text = tr("The sun is rising") if dawn else tr(house)
		_house.label_settings.font_size = 24
		UiKit.fit(_house, 244.0, 14)
	_dawn.set_progress(1.0 if dawn else t, dawn)

## The launch: the boot splash's sun glyph (same image, same place) rises
## and settles into the title wordmark while the plum behind it fades away,
## then the wings unfurl above the wordmark. The world's first frames are drawn
## behind the plum; it leaves as soon as they're through.
const FLIGHT := 0.55
func play_splash() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var splash := Splash.new()
	layer.add_child(splash)
	splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wordmark.sun = UiKit.Wordmark.Sun.HIDDEN
	for i in 3:
		await get_tree().process_frame
	if OS.is_debug_build():
		print("[boot] title drawn at %d ms" % Time.get_ticks_msec())
	var target := _wordmark.global_position + Vector2(320, 96)
	var tw := splash.create_tween()
	tw.tween_method(func(t: float): splash.fly(t, target), 0.0, 1.0, FLIGHT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	_wordmark.sun = UiKit.Wordmark.Sun.PLACED
	_wordmark.replay()
	layer.queue_free()
	_root().add_child(FontWarmup.new())

## The splash overlay: the launch splash's plum and its glyph, drawn exactly
## where the system drew them. On Android that's the system splash (Godot's
## boot image is off there, so Android keeps its splash up until the game runs):
## the glyph centred, its marks reaching 80 / 91 / 94 dp by screen width
## (tools/make_splash.py). Elsewhere it's the boot image, fitted and centred.
class Splash:
	extends Control
	const GLYPH_R := 150.0 / 1024.0 ## the glyph's radius in the image (tools/make_splash.py)
	const OUTER := 1.0 + 26.0 / 58.0 ## the marks' outer edge, in glyph radii
	const BG := Color(0.1647, 0.1059, 0.2392)
	var _tex: Texture2D = preload("res://assets/icon/splash.png")
	var _t := 0.0
	var _to := Vector2.ZERO

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP # no taps reach the title mid-flight

	## [t] 0..1 along the flight to [target] (the wordmark's sun centre).
	func fly(t: float, target: Vector2) -> void:
		_t = t
		_to = target
		queue_redraw()

	## The side the splash image is drawn at, at the start of the flight.
	func _start_side() -> float:
		if OS.get_name() != "Android":
			return minf(size.x, size.y)
		var screen := Vector2(DisplayServer.screen_get_size())
		var density := DisplayServer.screen_get_dpi() / 160.0
		if screen.x <= 0.0 or density <= 0.0:
			return minf(size.x, size.y)
		var sw := minf(screen.x, screen.y) / density # smallest width, dp
		var outer_dp := 80.0 if sw < 400.0 else (91.0 if sw < 600.0 else 94.0)
		var px_per_unit := screen.x / size.x
		return outer_dp / OUTER * density / px_per_unit / GLYPH_R

	func _draw() -> void:
		var d := _start_side()
		var from := size / 2.0
		var c := from.lerp(_to, _t) if _t > 0.0 else from
		# Shrinks to the wordmark's glyph (radius 58).
		var k := lerpf(1.0, 58.0 / (GLYPH_R * d), _t)
		var fade := 1.0 - smoothstep(0.15, 0.85, _t)
		draw_rect(Rect2(Vector2.ZERO, size), Color(BG, fade))
		var side := d * k
		draw_texture_rect(_tex, Rect2(c - Vector2(side, side) / 2.0, Vector2(side, side)), false)

## One slot below the meter. The banner owns it through the entire fade.
## Keep only the two most recent notices so an old bonus cannot trail a
## busy stretch of road for several seconds.
var _pop: Label
var _pop_tween: Tween
var _pending_pops: Array[String] = []

func _clear_pops() -> void:
	if _pop_tween:
		_pop_tween.kill()
	_pop.hide()
	_pending_pops.clear()

func pop(text: String) -> void:
	if _pending_pops.size() >= 2:
		_pending_pops.pop_front()
	_pending_pops.append(text)
	_next_pop()

func _next_pop() -> void:
	if _pop.visible or _banner._life > 0.0 or _pending_pops.is_empty() or not _hud.visible:
		return
	_pop.text = _pending_pops.pop_front()
	_pop.label_settings.font_size = 34
	UiKit.fit(_pop, 510.0)
	_pop.size = Vector2(520, 60)
	_pop.position.y = _top + 270
	_pop.scale = Vector2.ONE * 0.6
	_pop.modulate.a = 1.0
	_pop.show()
	_pop_tween = _pop.create_tween()
	_pop_tween.tween_property(_pop, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_property(_pop, "position:y", _top + 240, 0.72)
	_pop_tween.parallel().tween_property(_pop, "modulate:a", 0.0, 0.26).set_delay(0.46)
	_pop_tween.tween_callback(_pop.hide)
	_pop_tween.tween_callback(_next_pop)

func show_banner(title: String, sub: String) -> void:
	_clear_pops()
	_banner.show_banner(tr(title), tr(sub))

## The Sunstone's charge, how far night has fallen, and how close the jaguars are.
## The least light a flare needs (marked on the sun meter's ring).
func set_flare_cost(value: float) -> void:
	_meter.cost = value

func set_light(value: float, night: float, chaser_gap: float, cooldown := 0.0) -> void:
	_meter.cooldown = cooldown
	_meter.light = value
	_meter.night = night
	_meter.gap = chaser_gap
	# The world closes in from the edges as the light fails at night.
	_dark.modulate.a = clampf((0.45 - value) / 0.45, 0.0, 1.0) * lerpf(0.5, 0.9, night)
	# A full-screen layer costs a whole pass of fill even when clear: draw it
	# only when it shows.
	_dark.visible = _dark.modulate.a > 0.01

func show_hint(text: String, dir: Vector2, held := false) -> void:
	_hint.show_hint(text, dir, held)

func dismiss_hint() -> void:
	_hint.dismiss()

func flash_danger() -> void:
	_danger.flash()

## A short amber wash keeps the road visible during a flare.
func flash_flare() -> void:
	_flare_rect.modulate.a = 0.21
	_flare_rect.visible = true
	var tw := create_tween()
	tw.tween_property(_flare_rect, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func(): _flare_rect.visible = false)

# ------------------------------------------------------------- watch ads ---
# Every ad the player can choose goes through _ad_button: it always says
# "Watch ad", shows when one is loading or there's none, and pays only for an
# ad watched to the end.

const FREE_DROPS_A_DAY := 5
const FREE_BOOSTS_A_DAY := 3

## A button that plays a rewarded ad and then calls [reward]. [again]: it stays
## for another go. Place and size it before adding it to the page.
func _ad_button(text: String, placement: String, reward: Callable, kind := UiKit.GlyphButton.Kind.SECONDARY, again := false) -> UiKit.GlyphButton:
	var b := UiKit.GlyphButton.new(text, kind)
	b.id = "ad_" + placement
	b.plays_ad = true
	b.font_size = 24
	_count_offer(b, placement)
	var busy := [false]
	b.pressed.connect(func():
		if busy[0]:
			return
		busy[0] = true
		var words := b.text
		b.text = tr("Loading ad…")
		var result: Ads.Result = await _watch(placement)
		# Watched is watched: it pays even if the page has closed meanwhile.
		if result == Ads.Result.EARNED:
			reward.call()
		if not is_instance_valid(b):
			return
		if result == Ads.Result.EARNED:
			if not again:
				b.visible = false
				return
		else:
			b.text = tr("No ad right now") if result == Ads.Result.UNAVAILABLE else tr("Watch it all to get it")
			await get_tree().create_timer(1.8).timeout
			if not is_instance_valid(b):
				return
		b.text = words
		busy[0] = false)
	return b

func _watch(placement: String) -> Ads.Result:
	var result: Ads.Result = await _ads.watch(placement)
	_online.track("ad_watch", {"placement": placement, "result": Ads.Result.keys()[result].to_lower()})
	return result

## Pays sun-drops into the bank.
func _pay(drops: int) -> void:
	_save.bank += drops
	_save.save_to_disk()
	_online.queue_sync()
	_refresh_title()

func _free_drops_left() -> bool:
	return _ads.offers() and _save.ads_left("free_drops", FREE_DROPS_A_DAY, MayaCalendar.today_local()) > 0

## Sun-drops for an ad, a few times a day: title, shop and results share it.
func _free_drops_button(after := Callable()) -> UiKit.GlyphButton:
	return _ad_button(tr("Watch ad: +%d") % Ads.FREE_DROPS, "free_drops", func():
		_save.count_ad("free_drops", MayaCalendar.today_local())
		_pay(Ads.FREE_DROPS)
		if after.is_valid():
			after.call(), UiKit.GlyphButton.Kind.SECONDARY, true)

# ---------------------------------------------------------------- pages ---

## A dimmed backdrop plus a centred codex page; returns [layer, page].
##
## Every page has the same X in its top corner: a page can't be built without
## one. [close] is what it does (and what the back button does); on its own it
## just puts the page away.
func _modal(height: float, dim := 0.55, close := Callable()) -> Array:
	var root := _layer()
	if not close.is_valid():
		close = func(): root.visible = false
	root.set_meta("close", close)
	var shade := ColorRect.new()
	shade.color = Color(UiKit.NIGHT, dim)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := UiKit.Page.new()
	root.add_child(page)
	_pin(page, CENTER, Rect2(-300, -height / 2.0, 600, height))
	# A long page on a short screen (a tablet) shrinks until all of it shows.
	var room := get_viewport().get_visible_rect().size.y - 24.0
	if height > room:
		page.pivot_offset = Vector2(300, height / 2.0)
		page.scale = Vector2.ONE * (room / height)
	_close_button(page, 474, close)
	return [root, page]

func _close_button(page: Control, x: float, close: Callable) -> UiKit.GlyphIcon:
	var b := UiKit.GlyphIcon.new(UiKit.GlyphIcon.Icon.CLOSE)
	b.custom_minimum_size = Vector2(76, 76)
	page.add_child(b)
	b.position = Vector2(x, 36)
	b.size = Vector2(76, 76)
	b.pressed.connect(func(): close.call())
	return b

func _headline(page: Control, text: String, width := 406.0) -> void:
	var l := UiKit.label(text, UiKit.display_font(), 46, UiKit.INK)
	UiKit.fit(l, width) # clear of the X
	l.position = Vector2(56, 44)
	page.add_child(l)
	_rule(page, 122, 1)

func _rule(page: Control, y: float, seed: int) -> void:
	var r := Rule.new(seed)
	r.position = Vector2(48, y - 6)
	r.size = Vector2(504, 12)
	page.add_child(r)

func _settings_rows(page: Control, y: float) -> float:
	var i := 0
	var rows := [["Music", "music"], ["Sound", "sound"], ["Vibration", "vibration"], ["Battery saver", "saver"]]
	if push and push.available():
		rows.append(["Notifications", "push_on"])
	for row in rows:
		var key: String = row[1]
		var t := UiKit.Toggle.new(tr(row[0]), _save.get(key))
		t.position = Vector2(56, y)
		t.size = Vector2(488, 76)
		t.toggled.connect(func(on: bool):
			if key == "push_on":
				# Asks Android when it must; the page redraws with the answer.
				_online.track("setting", {"name": "notifications", "value": "on" if on else "off"})
				push.turn_on() if on else push.turn_off()
				return
			_save.set(key, on)
			_online.track("setting", {"name": key, "value": "on" if on else "off"})
			settings_changed.emit())
		page.add_child(t)
		y += 84
		i += 1
	# How long a swipe must be before it counts.
	var swipe_l := UiKit.label(tr("Swipe"), UiKit.text_font(900), 30, UiKit.INK)
	swipe_l.position = Vector2(58, y + 18)
	page.add_child(swipe_l)
	var tabs: Array[UiKit.GlyphButton] = []
	for k in 3:
		var b := UiKit.GlyphButton.new([tr("Light"), tr("Normal"), tr("Firm")][k],
			UiKit.GlyphButton.Kind.PRIMARY if _save.swipe == k else UiKit.GlyphButton.Kind.SECONDARY)
		b.id = "swipe_" + ["light", "normal", "firm"][k]
		b.font_size = 19
		b.position = Vector2(206 + k * 114, y + 6)
		b.size = Vector2(108, 66)
		tabs.append(b)
		page.add_child(b)
	for k in 3:
		tabs[k].pressed.connect(func():
			_save.swipe = k
			_online.track("setting", {"name": "swipe", "value": ["light", "normal", "firm"][k]})
			for j in 3:
				tabs[j].set_kind(UiKit.GlyphButton.Kind.PRIMARY if j == k else UiKit.GlyphButton.Kind.SECONDARY)
			settings_changed.emit())
	y += 84
	_rule(page, y + 8, 7)
	return y + 16

func show_pause() -> void:
	_hide_all()
	if _pause:
		_pause.queue_free()
	var m := _modal(978 + (84 if push and push.available() else 0), 0.55, func(): resume_pressed.emit())
	_pause = m[0]
	var page: UiKit.Page = m[1]
	_headline(page, tr("Paused"))
	var y := _settings_rows(page, 140)
	var resume := UiKit.GlyphButton.new(tr("Resume"), UiKit.GlyphButton.Kind.PRIMARY)
	resume.id = "resume"
	resume.position = Vector2(56, y + 18)
	resume.size = Vector2(488, 112)
	resume.pressed.connect(func(): resume_pressed.emit())
	page.add_child(resume)
	var home := UiKit.GlyphButton.new(tr("Home"), UiKit.GlyphButton.Kind.SECONDARY)
	home.id = "home"
	home.font_size = 30
	home.position = Vector2(56, y + 140)
	home.size = Vector2(488, 96)
	home.pressed.connect(func(): home_pressed.emit())
	page.add_child(home)
	var how := UiKit.GlyphButton.new(tr("How to play"), UiKit.GlyphButton.Kind.SECONDARY)
	how.id = "how_to_play"
	how.font_size = 26
	how.position = Vector2(56, y + 246)
	how.size = Vector2(488, 76)
	how.pressed.connect(_open_howto)
	page.add_child(how)
	page.open()

func _open_settings() -> void:
	if _settings:
		_settings.queue_free()
	var m := _modal(1090 + (64 if _ads.privacy_options_required() else 0) + (84 if push and push.available() else 0))
	_settings = m[0]
	var page: UiKit.Page = m[1]
	_headline(page, tr("Settings"))
	var y := _settings_rows(page, 140)
	var who: String = _online.player.get("name", "")
	var acc := UiKit.label(tr("Your runner") if who != "" else tr("Not signed in yet"), UiKit.text_font(900), 24, UiKit.CINNABAR)
	acc.position = Vector2(58, y + 6)
	page.add_child(acc)
	var name_l := UiKit.label(who if who != "" else tr("Offline"), UiKit.display_font(), 26, UiKit.INK)
	name_l.position = Vector2(58, y + 40)
	# Long names stop short of the Account button.
	name_l.size = Vector2(300, 44)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	page.add_child(name_l)
	var account := UiKit.GlyphButton.new(tr("Account"), UiKit.GlyphButton.Kind.SECONDARY)
	account.id = "account"
	account.font_size = 24
	account.position = Vector2(384, y + 18)
	account.size = Vector2(160, 72)
	account.pressed.connect(_open_account)
	page.add_child(account)
	if _ads.privacy_options_required():
		var privacy := UiKit.GlyphButton.new(tr("Ad privacy"), UiKit.GlyphButton.Kind.SECONDARY)
		privacy.id = "ad_privacy"
		privacy.font_size = 22
		privacy.position = Vector2(384, y + 88)
		privacy.size = Vector2(160, 60)
		privacy.pressed.connect(func(): _ads.show_privacy_options())
		page.add_child(privacy)
		y += 64
	var how := UiKit.GlyphButton.new(tr("How to play"), UiKit.GlyphButton.Kind.SECONDARY)
	how.id = "how_to_play"
	how.font_size = 22
	how.position = Vector2(56, y + 112)
	how.size = Vector2(238, 80)
	how.pressed.connect(_open_howto)
	page.add_child(how)
	var rate := UiKit.GlyphButton.new(tr("Rate Sunstone"), UiKit.GlyphButton.Kind.SECONDARY)
	rate.id = "rate_sunstone"
	rate.font_size = 22
	rate.position = Vector2(306, y + 112)
	rate.size = Vector2(238, 80)
	rate.pressed.connect(_rate)
	page.add_child(rate)
	y += 92
	var lang := UiKit.GlyphButton.new(tr("Language: %s") % language_name(TranslationServer.get_locale()), UiKit.GlyphButton.Kind.SECONDARY)
	lang.id = "language"
	lang.font_size = 24
	lang.position = Vector2(56, y + 112)
	lang.size = Vector2(488, 80)
	lang.pressed.connect(_open_language)
	page.add_child(lang)
	y += 92
	var dev := UiKit.GlyphButton.new(tr("Meet the developer"), UiKit.GlyphButton.Kind.SECONDARY)
	dev.id = "meet_the_developer"
	dev.font_size = 24
	dev.position = Vector2(56, y + 112)
	dev.size = Vector2(488, 80)
	dev.pressed.connect(_open_developer)
	page.add_child(dev)
	y += 92
	var legal := UiKit.GlyphButton.new(tr("Privacy & terms"), UiKit.GlyphButton.Kind.SECONDARY)
	legal.id = "privacy_terms"
	legal.font_size = 24
	legal.position = Vector2(56, y + 112)
	legal.size = Vector2(488, 80)
	legal.pressed.connect(_open_legal)
	page.add_child(legal)
	page.open()

# ------------------------------------------------------------ developer ---

const WEBSITE := "https://pranta.dev"
const SUPPORT := "https://sunstone.pranta.dev/support"
const PLAY_GAMES := "https://play.google.com/store/apps/developer?id=PRANTA+Dutta"
const APP_STORE_GAMES := "https://apps.apple.com/developer/id6778280012"

## A picture set in a glyph block, like a scribe's portrait at the end of a codex.
class Portrait:
	extends Control
	var picture: Texture2D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var edge := UiKit.glyph_block(r, 23)
		var base := UiKit.glyph_block(Rect2(Vector2(0, 7), size), 23)
		draw_colored_polygon(base, UiKit.INK)
		var uvs := PackedVector2Array()
		for p in edge:
			uvs.append((p / size).clamp(Vector2.ZERO, Vector2.ONE))
		draw_colored_polygon(edge, Color.WHITE, uvs, picture)
		UiKit.draw_ink(self, edge, UiKit.INK, 5.0)
		UiKit.draw_ink(self, UiKit.glyph_block(r.grow(-8), 28, 0.6), UiKit.OCHRE_LIGHT, 2.5)

## Who makes Sunstone, in their own words, and the ways to reach them.
func _open_developer() -> void:
	if _developer:
		_developer.queue_free()
	var m := _modal(886)
	_developer = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 23
	_headline(page, tr("Meet the developer"))
	var portrait := Portrait.new()
	portrait.picture = load("res://assets/ui/developer.jpg")
	portrait.position = Vector2(58, 150)
	portrait.size = Vector2(170, 170)
	page.add_child(portrait)
	# A person's name: never translated.
	var name_l := UiKit.label("Pranta Dutta", UiKit.display_font(), 42, UiKit.INK)
	name_l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	UiKit.fit(name_l, 290.0)
	name_l.position = Vector2(254, 182)
	page.add_child(name_l)
	var role := UiKit.label(tr("Independent developer"), UiKit.text_font(900), 26, UiKit.CINNABAR)
	UiKit.fit(role, 290.0)
	role.position = Vector2(256, 240)
	page.add_child(role)
	var note := UiKit.wrapped(tr("Hi, I'm Pranta. I make Sunstone on my own, and every update starts with what players tell me. If something feels off, or you have an idea, I'd love to hear it."),
		UiKit.text_font(800), 26, UiKit.INK, Vector2(58, 344), 486, 186)
	UiKit.fit_wrapped(note, 186.0, 18)
	page.add_child(note)
	var thanks := UiKit.wrapped(tr("To everyone who plays, rates and writes in: thank you."),
		UiKit.text_font(900), 26, UiKit.CINNABAR, Vector2(58, 540), 486, 72)
	UiKit.fit_wrapped(thanks, 72.0, 18)
	page.add_child(thanks)
	_rule(page, 632, 89)
	var ways := [
		["Send feedback", "send_feedback", func(): OS.shell_open(SUPPORT)],
		["Rate Sunstone", "rate_sunstone", _rate],
		["Website", "website", func(): OS.shell_open(WEBSITE)],
		["More games", "more_games", func(): OS.shell_open(APP_STORE_GAMES if OS.get_name() == "iOS" else PLAY_GAMES)],
	]
	for i in ways.size():
		var way: Array = ways[i]
		var b := UiKit.GlyphButton.new(tr(way[0]), UiKit.GlyphButton.Kind.PRIMARY if i == 0 else UiKit.GlyphButton.Kind.SECONDARY)
		b.id = way[1]
		b.font_size = 24
		b.position = Vector2(56 + (i % 2) * 250, 656 + (i / 2) * 96)
		b.size = Vector2(238, 84)
		b.pressed.connect(way[2])
		page.add_child(b)
	page.open()

# ------------------------------------------------------------- language ---

## The game's languages, each named in itself. "" = follow the phone.
const LANGUAGES := [["", "Phone language"], ["en", "English"], ["hi", "हिन्दी"], ["bn", "বাংলা"],
	["ar", "العربية"], ["pt", "Português"], ["id", "Bahasa Indonesia"], ["es", "Español"],
	["tr", "Türkçe"], ["ru", "Русский"], ["de", "Deutsch"], ["it", "Italiano"], ["vi", "Tiếng Việt"]]

## Sets the language: [code] from LANGUAGES, or "" for the phone's own.
static func apply_language(code: String) -> void:
	TranslationServer.set_locale(code if code != "" else OS.get_locale())
	UiKit.use_script_fonts(TranslationServer.get_locale())

## [locale]'s name in its own language ("pt_BR" -> "Português"); English otherwise.
static func language_name(locale: String) -> String:
	var lang := locale.split("_")[0]
	for l in LANGUAGES:
		if l[0] == lang:
			return l[1]
	return "English"

func _open_language() -> void:
	if _language:
		_language.queue_free()
	var rows := ceili(LANGUAGES.size() / 2.0)
	var m := _modal(300 + rows * 84)
	_language = m[0]
	var page: UiKit.Page = m[1]
	_headline(page, tr("Language"))
	for i in LANGUAGES.size():
		var code: String = LANGUAGES[i][0]
		var label: String = tr(LANGUAGES[i][1]) if code == "" else LANGUAGES[i][1]
		var b := UiKit.GlyphButton.new(label,
			UiKit.GlyphButton.Kind.PRIMARY if code == _save.lang else UiKit.GlyphButton.Kind.SECONDARY)
		# Each name stays in its own language: never through tr().
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.id = "language_" + (code if code != "" else "phone")
		b.font_size = 24
		b.position = Vector2(56 + (i % 2) * 250, 150 + (i / 2) * 84)
		b.size = Vector2(238, 72)
		b.pressed.connect(func():
			_save.lang = code
			_save.save_to_disk()
			_online.track("setting", {"name": "language", "value": code if code != "" else "phone"})
			_online.keep_events() # the scene starts over
			apply_language(code)
			# Every page was built in the old language: start the title over.
			get_tree().reload_current_scene())
		page.add_child(b)
	var close := UiKit.GlyphButton.new(tr("Close"), UiKit.GlyphButton.Kind.SECONDARY)
	close.id = "close"
	close.position = Vector2(56, 170 + rows * 84)
	close.size = Vector2(488, 80)
	close.pressed.connect(func(): _language.visible = false)
	page.add_child(close)
	page.open()

# ---------------------------------------------------------------- daily ---

## Today's dusk: the day named in the Maya count, today's best, the streak.
func _open_daily() -> void:
	if _daily:
		_daily.queue_free()
	var today := MayaCalendar.today_utc()
	var day := MayaCalendar.tzolkin(today)
	var m := _modal(760)
	_daily = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 37
	_headline(page, tr("Daily dusk"))

	# The day, as a scribe would write it: its number in Maya numerals beside
	# its name, in a glyph block.
	var block := DayBlock.new()
	block.number = day[0]
	block.position = Vector2(56, 150)
	block.size = Vector2(150, 150)
	page.add_child(block)
	var name_l := UiKit.label("%d %s" % [day[0], day[1]], UiKit.display_font(), 54, UiKit.INK)
	name_l.position = Vector2(232, 160)
	UiKit.fit(name_l, 312.0) # "13 Chikchan" is wider than the page at 54
	page.add_child(name_l)
	var date_l := UiKit.label(_friendly_date(today), UiKit.text_font(900), 26, UiKit.CINNABAR)
	date_l.position = Vector2(236, 238)
	page.add_child(date_l)

	var note := UiKit.wrapped(tr("One causeway for everyone, all day. A new one at midnight UTC."),
		UiKit.text_font(800), 26, UiKit.INK, Vector2(58, 320), 486, 80)
	page.add_child(note)
	_rule(page, 418, 41)

	var best := _save.daily_best(today)
	var best_l := UiKit.label(tr("Today's best: %s m") % UiKit.thousands(best) if best >= 0 else tr("Not run yet today"),
		UiKit.text_font(900), 30, UiKit.INK)
	best_l.position = Vector2(58, 438)
	page.add_child(best_l)
	var streak := _save.live_streak(today)
	if streak > 1:
		var st := UiKit.label(tr("%d days in a row") % streak, UiKit.display_font(), 26, UiKit.CINNABAR)
		st.position = Vector2(58, 482)
		page.add_child(st)

	var run := UiKit.GlyphButton.new(tr("Run today's dusk"), UiKit.GlyphButton.Kind.PRIMARY)
	run.id = "run_today_s_dusk"
	run.font_size = 32
	run.position = Vector2(56, 540)
	run.size = Vector2(488, 112)
	run.pressed.connect(func():
		_daily.visible = false
		daily_pressed.emit())
	page.add_child(run)
	var close := UiKit.GlyphButton.new(tr("Close"), UiKit.GlyphButton.Kind.SECONDARY)
	close.id = "close"
	close.font_size = 28
	close.position = Vector2(56, 662)
	close.size = Vector2(488, 76)
	close.pressed.connect(func(): _daily.visible = false)
	page.add_child(close)
	page.open()

const MONTHS := ["January", "February", "March", "April", "May", "June", "July",
	"August", "September", "October", "November", "December"]

## "2026-10-01" → "1 October 2026".
static func _friendly_date(key: String) -> String:
	var p := key.split("-")
	return "%d %s %s" % [p[2].to_int(), TranslationServer.translate(MONTHS[p[1].to_int() - 1]), p[0]]

## A day's number in a glyph block, written in Maya numerals.
class DayBlock:
	extends Control
	var number := 1
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var b := UiKit.glyph_block(r, 43)
		UiKit.draw_paper(self, b, Color(1.0, 0.93, 0.78))
		UiKit.draw_ink(self, b, UiKit.INK, 5.0)
		UiKit.draw_ink(self, UiKit.glyph_block(r.grow(-11), 45, 0.6), UiKit.CINNABAR, 2.0)
		var u := 11.0
		var h := UiKit.maya_height(number, u)
		UiKit.draw_maya_number(self, Vector2(size.x / 2.0 - u * 2.0, (size.y - h) / 2.0), number, u, UiKit.INK)

# ---------------------------------------------------------------- glyphs ---

## The collection: twenty glyphs in a grid; tap one to read it, and take its
## sun-drops once it's earned.
const GLYPH_TILE := 100.0 ## a glyph tile's side (its minimum size)
const GLYPH_PITCH := 106.0 ## row to row: 6 rows from y 140 end at 770, above the rule at 790

func _open_glyphs() -> void:
	if _glyphs:
		_glyphs.queue_free()
	var m := _modal(1070)
	_glyphs = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 53
	_headline(page, tr("Glyphs"), 260.0)
	var count := UiKit.label(tr("%d of %d") % [_save.glyphs.size(), Glyphs.DEFS.size()], UiKit.text_font(900), 26, UiKit.CINNABAR)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiKit.fit(count, 130.0)
	count.position = Vector2(328, 58)
	count.size = Vector2(130, 36)
	page.add_child(count)

	var title := UiKit.label("", UiKit.display_font(), 30, UiKit.INK)
	title.position = Vector2(58, 806)
	page.add_child(title)
	var text := UiKit.wrapped("", UiKit.text_font(800), 26, UiKit.INK, Vector2(58, 848), 486, 70)
	page.add_child(text)
	var take := UiKit.GlyphButton.new(tr("Take"), UiKit.GlyphButton.Kind.PRIMARY)
	take.id = "take"
	take.font_size = 30
	take.position = Vector2(56, 940)
	take.size = Vector2(300, 100)
	page.add_child(take)
	# Once a glyph is taken, its place offers the same again for an ad.
	var twice: Array[UiKit.GlyphButton] = []
	var close := UiKit.GlyphButton.new(tr("Close"), UiKit.GlyphButton.Kind.SECONDARY)
	close.id = "close"
	close.font_size = 28
	close.position = Vector2(370, 940)
	close.size = Vector2(174, 100)
	close.pressed.connect(func(): _glyphs.visible = false)
	page.add_child(close)
	_rule(page, 790, 59)

	var tiles: Array[UiKit.GlyphTile] = []
	var show := func(i: int) -> void:
		var d: Dictionary = Glyphs.DEFS[i]
		var st: String = _save.glyphs.get(d.id, "")
		for b in twice:
			b.queue_free()
		twice.clear()
		for t in tiles:
			t.selected = t.index == i
		title.text = tr(d.title)
		text.text = tr("%s  Pays %d sun-drops.") % [tr(d.text), d.reward] if st != "claimed" else tr("%s  Taken.") % tr(d.text)
		# Two lines fit above the buttons; longer languages get a smaller font.
		text.label_settings.font_size = 26
		UiKit.fit_wrapped(text, 86.0, 18)
		take.visible = st == "earned"
		take.text = tr("Take %d") % d.reward
	for i in Glyphs.DEFS.size():
		var d: Dictionary = Glyphs.DEFS[i]
		var tile := UiKit.GlyphTile.new()
		tile.index = i
		tile.state = _save.glyphs.get(d.id, "")
		# Six rows of four must end above the rule at 790 (the detail text below).
		tile.position = Vector2(65 + (i % 4) * 124, 140 + (i / 4) * GLYPH_PITCH)
		tile.size = Vector2(GLYPH_TILE, GLYPH_TILE)
		tile.chosen.connect(func():
			_online.track("glyph_view", {"id": d.id, "state": str(_save.glyphs.get(d.id, "locked"))})
			show.call(i))
		page.add_child(tile)
		tiles.append(tile)
	take.pressed.connect(func():
		for t in tiles:
			if t.selected:
				var id: String = Glyphs.DEFS[t.index].id
				var paid := _save.claim_glyph(id)
				if paid > 0:
					_save.save_to_disk()
					_online.track("glyph_claim", {"id": id, "reward": paid})
					_online.queue_sync()
					t.state = "claimed"
					t.queue_redraw()
					show.call(t.index)
					_refresh_title()
					if _ads.offers():
						var more := _ad_button(tr("Watch ad: +%d") % paid, "double_glyph", _pay.bind(paid))
						more.position = Vector2(56, 940)
						more.size = Vector2(300, 100)
						page.add_child(more)
						twice.append(more)
				return)
	# Open on the first glyph waiting to be taken, else the first not yet earned.
	var start := 0
	for i in Glyphs.DEFS.size():
		if _save.glyphs.get(Glyphs.DEFS[i].id, "") == "earned":
			start = i
			break
	show.call(start)
	page.open()

# ------------------------------------------------------------- offerings ---

## The temple's gifts: seven days, one each day you come back; the cycle waits
## for you rather than starting over if you miss a day.
func _open_offerings() -> void:
	if _offerings:
		_offerings.queue_free()
	var today := MayaCalendar.today_local()
	var ready := _save.offering_ready(today)
	var m := _modal(820)
	_offerings = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 61
	_headline(page, tr("Offerings"))
	page.add_child(UiKit.wrapped(tr("The temple leaves a gift each day you return. Miss a day and it waits for you."),
		UiKit.text_font(800), 26, UiKit.INK, Vector2(58, 136), 486, 70))
	var days: Array[UiKit.OfferingDay] = []
	for i in SaveData.OFFERINGS.size():
		var d := UiKit.OfferingDay.new()
		d.day = i + 1
		d.reward = SaveData.OFFERINGS[i]
		var cycle_pos := _save.offering_day
		if i < cycle_pos:
			d.state = "taken"
		elif i == cycle_pos and ready:
			d.state = "today"
		var row := 0 if i < 4 else 1
		var col := i if i < 4 else i - 4
		var x0 := 58.0 if row == 0 else 58.0 + 62.0
		d.position = Vector2(x0 + col * 124, 226 + row * 172)
		d.size = Vector2(110, 150)
		page.add_child(d)
		days.append(d)
	_rule(page, 572, 67)
	var take := UiKit.GlyphButton.new(
		tr("Take today's gift") if ready else tr("Come back tomorrow"),
		UiKit.GlyphButton.Kind.PRIMARY if ready else UiKit.GlyphButton.Kind.SECONDARY)
	take.id = "take_gift" if ready else "come_back_tomorrow"
	take.font_size = 30
	take.position = Vector2(56, 596)
	take.size = Vector2(488, 112)
	page.add_child(take)
	take.pressed.connect(func():
		if not _save.offering_ready(today):
			_offerings.visible = false
			return
		var got := _save.take_offering(today)
		_save.save_to_disk()
		_online.track("offering_take", {"reward": got, "day": _save.offering_day})
		_online.queue_sync()
		for d in days:
			if d.state == "today":
				d.state = "taken"
				d.queue_redraw()
		take.text = tr("+%d sun-drops") % got
		_refresh_title()
		if _ads.offers():
			var twice := _ad_button(tr("Watch ad: double it"), "double_offering", func():
				_pay(got)
				if is_instance_valid(take):
					take.text = tr("+%d sun-drops") % (got * 2))
			twice.position = Vector2(56, 716)
			twice.size = Vector2(488, 76)
			page.add_child(twice)
		else:
			get_tree().create_timer(0.9).timeout.connect(func(): _offerings.visible = false))
	page.open()

# ----------------------------------------------------------------- ranks ---

const RANK_BOARDS := [["dusk", "Dusk"], ["day", "Today"], ["week", "Week"], ["all", "All"]]

## The temple's records: the best distances on each board, and your place.
func _open_ranks() -> void:
	if _ranks:
		_ranks.queue_free()
	var m := _modal(1080)
	_ranks = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 97
	_headline(page, tr("Ranks"))
	_ranks_body = Control.new()
	_ranks_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ranks_body.size = Vector2(600, 1080)
	page.add_child(_ranks_body)
	var close := UiKit.GlyphButton.new(tr("Close"), UiKit.GlyphButton.Kind.SECONDARY)
	close.id = "close"
	close.font_size = 28
	close.position = Vector2(56, 970)
	close.size = Vector2(488, 84)
	close.pressed.connect(func(): _ranks.visible = false)
	page.add_child(close)
	page.open()
	_fill_ranks()

func _fill_ranks() -> void:
	for c in _ranks_body.get_children():
		c.queue_free()
	var body := _ranks_body
	for i in RANK_BOARDS.size():
		var b: Array = RANK_BOARDS[i]
		var tab := UiKit.GlyphButton.new(tr(b[1]), UiKit.GlyphButton.Kind.PRIMARY if b[0] == _ranks_board else UiKit.GlyphButton.Kind.SECONDARY)
		tab.id = "board_" + str(b[0])
		tab.font_size = 22
		tab.position = Vector2(56 + i * 124, 138)
		tab.size = Vector2(116, 70)
		tab.pressed.connect(func():
			_ranks_board = b[0]
			_fill_ranks())
		body.add_child(tab)
	var period_note := {
		"dusk": tr("Today's dusk: %s") % MayaCalendar.tzolkin_name(MayaCalendar.today_utc()),
		"day": tr("Free runs today (UTC)"), "week": tr("Free runs this week"), "all": tr("Every free run, ever"),
	}
	var note := UiKit.label(period_note[_ranks_board], UiKit.text_font(900), 24, UiKit.CINNABAR)
	note.position = Vector2(58, 220)
	body.add_child(note)
	var reading := UiKit.label(tr("Reading the records…"), UiKit.text_font(800), 26, UiKit.INK)
	reading.position = Vector2(58, 280)
	body.add_child(reading)
	var board := _ranks_board
	var period := MayaCalendar.today_utc() if board == "dusk" else ""
	var data := await _online.leaderboard(board, period)
	if not is_instance_valid(body) or board != _ranks_board:
		return
	reading.queue_free()
	if data.is_empty():
		body.add_child(UiKit.wrapped(tr("The temple's records can't be reached right now. Your runs are kept and sent when they can be."),
			UiKit.text_font(800), 26, UiKit.INK, Vector2(58, 280), 486, 120))
		return
	var top: Array = data.get("top", [])
	if top.is_empty():
		body.add_child(UiKit.wrapped(tr("No one has run this yet. Be the first name in the codex."),
			UiKit.text_font(800), 26, UiKit.INK, Vector2(58, 280), 486, 80))
	var y := 266.0
	for row in top.slice(0, 10):
		_rank_row(body, row, y)
		y += 56.0
	var me: Variant = data.get("me")
	var in_top := false
	for row in top.slice(0, 10):
		if row.get("isMe", false):
			in_top = true
	if me is Dictionary and not in_top:
		_rule(body, y + 10, 101)
		_rank_row(body, me, y + 26)
	elif not me is Dictionary:
		var hint := UiKit.label(tr("Run to take your place here."), UiKit.text_font(800), 24, UiKit.INK)
		hint.position = Vector2(58, maxf(y + 20, 520))
		body.add_child(hint)
	var players := int(data.get("players", 0))
	var count := UiKit.label(tr("%s runner") % UiKit.thousands(players) if players == 1 else tr("%s runners") % UiKit.thousands(players), UiKit.text_font(900), 22, UiKit.CINNABAR)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.position = Vector2(344, 222)
	count.size = Vector2(200, 30)
	body.add_child(count)

func _rank_row(body: Control, row: Dictionary, y: float) -> void:
	var mine: bool = row.get("isMe", false)
	var color := UiKit.CINNABAR if mine else UiKit.INK
	var rank := UiKit.label("%d" % int(row.get("rank", 0)), UiKit.display_font(), 26, color)
	rank.position = Vector2(58, y)
	body.add_child(rank)
	var n := UiKit.label(tr("%s  (you)") % str(row.get("name", "")) if mine else str(row.get("name", "")), UiKit.text_font(900), 26, color)
	n.position = Vector2(140, y + 2) # room for a four-digit rank
	n.size = Vector2(220, 40)
	n.clip_text = true
	body.add_child(n)
	var d := UiKit.label(tr("%s m") % UiKit.thousands(int(row.get("distance", 0))), UiKit.display_font(), 26, color)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	d.position = Vector2(364, y)
	d.size = Vector2(180, 40)
	body.add_child(d)

# --------------------------------------------------------------- account ---

## Your runner name, how your progress is kept (guest, Google / Apple, or
## email, and signing out), and deleting the account.
func _open_account() -> void:
	if _account:
		_account.queue_free()
	var guest := _online.is_guest()
	var m := _modal(1004 if guest else 904)
	_account = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 103
	_headline(page, tr("Account"))
	var label := UiKit.label(tr("Your name on the ranks"), UiKit.text_font(900), 24, UiKit.CINNABAR)
	label.position = Vector2(58, 140)
	page.add_child(label)
	var field := UiKit.text_field(str(_online.player.get("name", "")))
	field.position = Vector2(56, 180)
	field.size = Vector2(488, 72)
	page.add_child(field)
	var status := UiKit.wrapped("", UiKit.text_font(800), 24, UiKit.CINNABAR, Vector2(58, 262), 486, 34)
	page.add_child(status)
	var save_name := UiKit.GlyphButton.new(tr("Save name"), UiKit.GlyphButton.Kind.PRIMARY)
	save_name.id = "save_name"
	save_name.font_size = 28
	save_name.position = Vector2(56, 304)
	save_name.size = Vector2(488, 96)
	save_name.pressed.connect(func():
		status.text = tr("Saving…")
		var err := await _online.rename(field.text.strip_edges())
		_online.track("rename", {"ok": err == ""})
		status.text = err if err != "" else tr("Saved."))
	page.add_child(save_name)
	_rule(page, 426, 107)
	# How progress is kept: a guest's lives on this phone only.
	var kept := UiKit.wrapped(_online.linked_summary() if not guest
			else tr("Your progress lives on this phone. Sign in to keep it on any phone."),
		UiKit.text_font(800), 24, UiKit.INK, Vector2(58, 440), 486, 64)
	page.add_child(kept)
	var y := 528.0
	if guest:
		var provider := _online.provider_name()
		var link: Control # a GlyphButton, or Apple's own button on iOS; both emit `pressed`
		if provider == "Apple":
			link = _apple_button()
		else:
			var google := UiKit.GlyphButton.new(tr("Sign in with Google"), UiKit.GlyphButton.Kind.PRIMARY)
			google.id = "sign_in_with_google"
			google.font_size = 26
			link = google
		link.position = Vector2(56, y)
		link.size = Vector2(488, 88)
		link.connect("pressed", func():
			kept.text = tr("Asking %s…") % provider
			var err := await _online.link_account()
			_online.track("sign_in", {"method": provider.to_lower(),
				"result": "failed" if err != "" else ("cancelled" if _online.is_guest() else "ok")})
			if err == "" and not _online.is_guest():
				_after_account_change()
			else:
				kept.text = err if err != "" else tr("Your progress lives on this phone. Sign in to keep it on any phone."))
		page.add_child(link)
		var email := UiKit.GlyphButton.new(tr("Use email"), UiKit.GlyphButton.Kind.SECONDARY)
		email.id = "use_email"
		email.font_size = 26
		email.position = Vector2(56, y + 100)
		email.size = Vector2(488, 80)
		email.pressed.connect(_open_email)
		page.add_child(email)
		y += 206
	else:
		var sign_out := UiKit.GlyphButton.new(tr("Sign out"), UiKit.GlyphButton.Kind.SECONDARY)
		sign_out.id = "sign_out"
		sign_out.font_size = 26
		sign_out.position = Vector2(56, y)
		sign_out.size = Vector2(488, 80)
		sign_out.pressed.connect(func(): _confirm(tr("Sign out?"),
			tr("Your progress is saved to your account first. Sign in again any time to get it back on this phone."),
			tr("Sign out"), func():
			kept.text = tr("Saving your progress…")
			_online.track("sign_out")
			var err := await _online.sign_out()
			if err != "":
				kept.text = err
				return
			_save.reset_all()
			_save.save_to_disk()
			kept.text = tr("Signed out. Sign in again any time to get your progress back.")
			account_reset.emit()
			await get_tree().create_timer(1.6).timeout
			if is_instance_valid(page):
				_account.visible = false))
		page.add_child(sign_out)
		y += 106
	_rule(page, y, 109)
	page.add_child(UiKit.wrapped(tr("Deleting your account removes your runs, ranks and cloud save from the server and starts this phone fresh."),
		UiKit.text_font(800), 24, UiKit.INK, Vector2(58, y + 16), 486, 90))
	var delete := UiKit.GlyphButton.new(tr("Delete account"), UiKit.GlyphButton.Kind.SECONDARY)
	delete.id = "delete_account"
	delete.font_size = 23
	delete.position = Vector2(56, y + 134)
	delete.size = Vector2(300, 84)
	page.add_child(delete)
	var close := UiKit.GlyphButton.new(tr("Close"), UiKit.GlyphButton.Kind.SECONDARY)
	close.id = "close"
	close.font_size = 26
	close.position = Vector2(370, y + 134)
	close.size = Vector2(174, 84)
	close.pressed.connect(func(): _account.visible = false)
	page.add_child(close)
	delete.pressed.connect(func(): _confirm(tr("Delete account?"),
		tr("Your runs, ranks and cloud save are removed from the server and this phone starts fresh. This can't be undone."),
		tr("Delete"), func():
		status.text = tr("Deleting…")
		if await _online.delete_account():
			_save.reset_all()
			_save.save_to_disk()
			status.text = tr("Deleted. This phone starts fresh.")
			account_reset.emit()
			await get_tree().create_timer(1.4).timeout
			_account.visible = false
			if _settings:
				_settings.visible = false
		else:
			status.text = tr("Can't reach the temple right now.")))
	page.open()

## A small glyph block with an inked eye: tap to show the password, tap
## again to hide it (the eye struck through while it's hidden).
class EyeToggle:
	extends Control
	signal toggled(shown: bool)
	var shown := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE

	var _down := false

	func _gui_input(event: InputEvent) -> void:
		# A tap arrives as a touch and again as an emulated click: act once.
		if event is InputEventScreenTouch or event is InputEventMouseButton:
			if event.pressed:
				_down = true
			elif _down:
				_down = false
				shown = not shown
				toggled.emit(shown)
				queue_redraw()
			accept_event()

	func _draw() -> void:
		var block := UiKit.glyph_block(Rect2(Vector2.ZERO, size), 17)
		UiKit.draw_paper(self, block, Color.WHITE)
		UiKit.draw_ink(self, block, UiKit.INK, 4.0)
		var c := size / 2.0
		# The eye: two arcs, an iris, a pupil.
		var top := PackedVector2Array()
		var bottom := PackedVector2Array()
		for i in 13:
			var t := float(i) / 12.0
			var x := lerpf(-20.0, 20.0, t)
			var h := sin(t * PI) * 12.0
			top.append(c + Vector2(x, -h))
			bottom.append(c + Vector2(x, h))
		draw_polyline(top, UiKit.INK, 3.5, true)
		draw_polyline(bottom, UiKit.INK, 3.5, true)
		draw_circle(c, 7.0, UiKit.OCHRE if shown else UiKit.STUCCO.darkened(0.2), true, -1.0, true)
		draw_arc(c, 7.0, 0.0, TAU, 20, UiKit.INK, 2.5, true)
		draw_circle(c, 2.8, UiKit.INK, true, -1.0, true)
		if not shown:
			draw_line(c + Vector2(-18, 16), c + Vector2(18, -16), UiKit.CINNABAR, 4.5, true)

## Once, on the title after the second run: may the game remind them at dusk?
## (Android then asks for the permission itself.)
func ask_for_push() -> void:
	_confirm(tr("A word at dusk?"),
		tr("When dusk falls and you haven't run yet, the Sunstone can remind you. Never at night, never more than once a day."),
		tr("Remind me"), func():
			_online.track("push_ask", {"answer": "yes"})
			push.turn_on(), tr("Not now"), func():
			_online.track("push_ask", {"answer": "no"})
			if push:
				push.turn_off())

## Asks before something that can't be taken back: [title], a line of [text],
## and [yes] (the cinnabar button) or Cancel. [then] runs on yes.
func _confirm(title: String, text: String, yes: String, then: Callable, no := "Cancel", otherwise := Callable()) -> void:
	if _confirm_page:
		_confirm_page.queue_free()
	var refuse := func():
		_confirm_page.visible = false
		if otherwise.is_valid():
			otherwise.call()
	var m := _modal(570, 0.6, refuse)
	_confirm_page = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 71
	_headline(page, title)
	page.add_child(UiKit.wrapped(text, UiKit.text_font(800), 27, UiKit.INK, Vector2(58, 150), 486, 190))
	var ok := UiKit.GlyphButton.new(yes, UiKit.GlyphButton.Kind.PRIMARY)
	ok.id = "confirm_yes"
	ok.position = Vector2(56, 362)
	ok.size = Vector2(488, 100)
	ok.pressed.connect(func():
		_confirm_page.visible = false
		then.call())
	page.add_child(ok)
	var cancel := UiKit.GlyphButton.new(tr(no), UiKit.GlyphButton.Kind.SECONDARY)
	cancel.id = "confirm_no"
	cancel.font_size = 28
	cancel.position = Vector2(56, 474)
	cancel.size = Vector2(488, 76)
	cancel.pressed.connect(refuse)
	page.add_child(cancel)
	page.open()

## Signed in, linked or switched: the Account page shows the new state and
## the title the account's name and progress.
func _after_account_change() -> void:
	_refresh_title()
	if _settings and is_instance_valid(_settings) and _settings.visible:
		_open_settings() # it shows the runner's name; built first so Account stays on top
	_open_account()

# ----------------------------------------------------------------- email ---

## Email and password: sign in to an account, create one (this guest's
## progress moves into it), or get a reset link.
func _open_email() -> void:
	if _email:
		_email.queue_free()
	var m := _modal(866)
	_email = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 131
	_headline(page, tr("Use email"))
	page.add_child(UiKit.wrapped(tr("Sign in to your account, or create one to keep this phone's progress."),
		UiKit.text_font(800), 24, UiKit.INK, Vector2(58, 140), 486, 64))
	var email_label := UiKit.label(tr("Email"), UiKit.text_font(900), 24, UiKit.CINNABAR)
	email_label.position = Vector2(58, 214)
	page.add_child(email_label)
	var email := UiKit.text_field("")
	email.max_length = 254
	email.placeholder_text = tr("you@example.com")
	email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	email.add_theme_font_size_override("font_size", 28)
	email.add_theme_color_override("font_placeholder_color", Color(UiKit.INK, 0.35))
	email.position = Vector2(56, 250)
	email.size = Vector2(488, 72)
	page.add_child(email)
	var password_label := UiKit.label(tr("Password"), UiKit.text_font(900), 24, UiKit.CINNABAR)
	password_label.position = Vector2(58, 336)
	page.add_child(password_label)
	var password := UiKit.text_field("")
	password.max_length = 128
	password.secret = true
	password.placeholder_text = tr("at least 6 characters")
	password.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	password.add_theme_font_size_override("font_size", 28)
	password.add_theme_color_override("font_placeholder_color", Color(UiKit.INK, 0.35))
	password.position = Vector2(56, 372)
	password.size = Vector2(412, 72)
	page.add_child(password)
	# Show or hide what's typed (hidden to begin with).
	var eye := EyeToggle.new()
	eye.position = Vector2(476, 372)
	eye.size = Vector2(68, 72)
	eye.toggled.connect(func(shown: bool):
		password.secret = not shown
		password.caret_column = password.text.length())
	page.add_child(eye)
	var note := UiKit.wrapped("", UiKit.text_font(800), 23, UiKit.CINNABAR, Vector2(58, 456), 486, 60)
	page.add_child(note)
	var sign_in := UiKit.GlyphButton.new(tr("Sign in"), UiKit.GlyphButton.Kind.PRIMARY)
	sign_in.id = "sign_in"
	sign_in.font_size = 28
	sign_in.position = Vector2(56, 540)
	sign_in.size = Vector2(488, 92)
	page.add_child(sign_in)
	var create := UiKit.GlyphButton.new(tr("Create account"), UiKit.GlyphButton.Kind.SECONDARY)
	create.id = "create_account"
	create.font_size = 26
	create.position = Vector2(56, 644)
	create.size = Vector2(488, 80)
	page.add_child(create)
	var forgot := UiKit.GlyphButton.new(tr("Forgot password?"), UiKit.GlyphButton.Kind.SECONDARY)
	forgot.id = "forgot_password"
	forgot.font_size = 21
	forgot.position = Vector2(56, 738)
	forgot.size = Vector2(300, 74)
	page.add_child(forgot)
	var back := UiKit.GlyphButton.new(tr("Back"), UiKit.GlyphButton.Kind.SECONDARY)
	back.id = "back"
	back.font_size = 24
	back.position = Vector2(370, 738)
	back.size = Vector2(174, 74)
	back.pressed.connect(func(): _email.visible = false)
	page.add_child(back)
	var busy := [false]
	# One request at a time; the keyboard goes away so the answer shows.
	var run := func(how: String, waiting: String, work: Callable) -> void:
		if busy[0]:
			return
		busy[0] = true
		email.release_focus()
		password.release_focus()
		DisplayServer.virtual_keyboard_hide()
		note.text = waiting
		var err: String = await work.call()
		busy[0] = false
		_online.track("sign_in", {"method": how, "result": "ok" if err == "" else "failed"})
		if err != "":
			note.text = err
			return
		_email.visible = false
		_after_account_change()
	sign_in.pressed.connect(func(): run.call("email", tr("Signing in…"),
		func() -> String: return await _online.email_sign_in(email.text, password.text)))
	create.pressed.connect(func(): run.call("new_email", tr("Creating your account…"),
		func() -> String: return await _online.email_create(email.text, password.text)))
	forgot.pressed.connect(func():
		if busy[0]:
			return
		busy[0] = true
		note.text = tr("Sending…")
		var err := await _online.email_reset(email.text)
		busy[0] = false
		note.text = err if err != "" else tr("If that email has an account, a reset link is on its way."))
	email.text_submitted.connect(func(_t: String): password.grab_focus())
	password.text_submitted.connect(func(_t: String): sign_in.pressed.emit())
	page.open()

# ----------------------------------------------------------------- legal ---

## The privacy policy, terms and refund policy, read from legal/*.md (shipped with the game).
func _open_legal() -> void:
	if _legal:
		_legal.queue_free()
	var m := _modal(1060)
	_legal = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 113
	var docs := [["privacy", "Privacy"], ["terms", "Terms"], ["refund", "Refunds"]]
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(48, 150)
	scroll.size = Vector2(504, 800)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.custom_minimum_size = Vector2(488, 0)
	text.mouse_filter = Control.MOUSE_FILTER_PASS
	text.add_theme_font_override("normal_font", UiKit.text_font(800))
	text.add_theme_font_override("bold_font", UiKit.text_font(900))
	text.add_theme_font_size_override("normal_font_size", 22)
	text.add_theme_font_size_override("bold_font_size", 22)
	text.add_theme_color_override("default_color", UiKit.INK)
	scroll.add_child(text)
	var show := func(doc: String) -> void:
		_legal_doc = doc
		text.text = _markdown_to_bbcode(FileAccess.get_file_as_string("res://legal/%s.md" % doc))
		scroll.scroll_vertical = 0
	for i in docs.size():
		var d: Array = docs[i]
		var tab := UiKit.GlyphButton.new(tr(d[1]), UiKit.GlyphButton.Kind.SECONDARY)
		tab.id = "legal_" + str(d[0])
		tab.font_size = 20
		tab.position = Vector2(56 + i * 136, 46)
		tab.size = Vector2(130, 70)
		tab.pressed.connect(func(): show.call(d[0]))
		page.add_child(tab)
	_rule(page, 136, 117)
	show.call(_legal_doc)
	page.open()

## Just enough Markdown for our legal pages: headings, bold, bullets, paragraphs.
static func _markdown_to_bbcode(md: String) -> String:
	var out := PackedStringArray()
	for line in md.split("\n"):
		var l := line.strip_edges()
		if l.begins_with("# "):
			out.append("[font_size=34][b]%s[/b][/font_size]" % l.substr(2))
		elif l.begins_with("## "):
			out.append("\n[font_size=26][b][color=#B8322A]%s[/color][/b][/font_size]" % l.substr(3))
		else:
			if l.begins_with("- "):
				l = "•  " + l.substr(2)
			var parts := l.split("**")
			var b := ""
			for i in parts.size():
				b += ("[b]%s[/b]" % parts[i]) if i % 2 == 1 else parts[i]
			out.append(b)
	return "\n".join(out)

# ------------------------------------------------------------------ shop ---

## A card on a shop shelf: the item's name, a few chips of its colours, and
## its price — sun-drops, a store price, or "Yours" / "Wearing".
class ItemCard:
	extends Control
	signal chosen
	var title := ""
	var chips: Array = [] ## colours to show
	var price := "" ## "" when owned
	var drops_price := false ## price is in sun-drops (draw the drop glyph)
	var state := "" ## "Wearing", "Yours", ""
	var selected := false:
		set(v):
			selected = v
			queue_redraw()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		custom_minimum_size = Vector2(152, 112)
	var _down := false

	func _gui_input(event: InputEvent) -> void:
		# A tap arrives as a touch and again as an emulated click: act once.
		if event is InputEventScreenTouch or event is InputEventMouseButton:
			if event.pressed:
				_down = true
			elif _down:
				_down = false
				chosen.emit()
			accept_event()
	func _draw() -> void:
		var r := Rect2(Vector2(3, 3), size - Vector2(6, 6))
		var face := UiKit.glyph_block(r, hash(title) % 97, 0.6)
		UiKit.draw_paper(self, face, Color(1, 1, 1) if state == "" else Color(1.0, 0.97, 0.88))
		UiKit.draw_ink(self, face, UiKit.CINNABAR if selected else UiKit.INK, 6.0 if selected else 3.0)
		var big := UiKit.display_font()
		var small := UiKit.text_font(900)
		draw_string(big, Vector2(12, 34), title, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24, 19 if title.length() < 11 else (16 if title.length() < 13 else 14), UiKit.INK)
		var n := chips.size()
		for i in n:
			var c := Vector2(size.x / 2.0 + (i - (n - 1) / 2.0) * 26.0, 58)
			draw_circle(c, 10.0, chips[i], true, -1.0, true)
			draw_arc(c, 10.0, 0.0, TAU, 20, UiKit.INK, 2.0, true)
		if state != "":
			draw_string(small, Vector2(10, size.y - 16), state, HORIZONTAL_ALIGNMENT_CENTER, size.x - 20, 20, UiKit.CINNABAR)
		else:
			var tw := small.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
			var x0 := (size.x - tw - (26.0 if drops_price else 0.0)) / 2.0
			if drops_price:
				UiKit.draw_kin(self, Vector2(x0 + 9, size.y - 23), 9.0, 1.0, 2.0)
				x0 += 24.0
			draw_string(small, Vector2(x0, size.y - 16), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, UiKit.INK)

## The Pass is a Play subscription: on iOS its shelf stays out of the shop
## rather than promising it "soon" (App Review rejects placeholders).
var market_tabs: Array = Shop.SHELVES.filter(func(s: String) -> bool: return s != "Pass" or OS.get_name() != "iOS")
var _shop_sel := {} ## shelf → selected item id
var _preview: SubViewport
var _preview_root: Node3D
var _preview_runner: RunnerModel
var _shop_action: UiKit.GlyphButton
var _shop_caption: Label
var _shop_tabs: Array[UiKit.GlyphButton] = []
var _preview_box: SubViewportContainer

## The shop: runners, outfits, hats and stone hues to try on and buy (for
## sun-drops or real money), charms, boosts, and the treasury. Tabs switch
## the shelf; the body rebuilds in place.
var _shop_free: UiKit.GlyphButton
var _shop_try: UiKit.GlyphButton
func _open_market() -> void:
	_online.track("shop_open", {"shelf": market_tabs[_market_tab], "drops": _save.bank})
	if _market:
		_market.queue_free()
	var shut := func():
		_market.visible = false
		_free_preview()
	var m := _modal(1100, 0.55, shut)
	_market = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 71
	_headline(page, tr("Shop"), 230.0)
	# Tabs and the 3D preview live as long as the page: switching shelves only
	# rebuilds the cards (rebuilding everything froze a phone for ~0.1 s).
	_shop_tabs.clear()
	for i in market_tabs.size():
		var row := 0 if i < 4 else 1
		var col := i if i < 4 else i - 4
		var tab := UiKit.GlyphButton.new(tr(market_tabs[i]),
			UiKit.GlyphButton.Kind.PRIMARY if i == _market_tab else UiKit.GlyphButton.Kind.SECONDARY)
		tab.id = "shelf_" + str(market_tabs[i]).to_lower()
		tab.font_size = 19
		tab.position = Vector2(56 + col * 124, 136 + row * 76)
		tab.size = Vector2(116, 68)
		tab.pressed.connect(func():
			if _market_tab != i:
				_market_tab = i
				_online.track("shop_shelf", {"shelf": market_tabs[i]})
				_fill_market())
		page.add_child(tab)
		_shop_tabs.append(tab)
	_make_preview(page)
	_market_body = Control.new()
	_market_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_market_body.size = Vector2(600, 1100)
	page.add_child(_market_body)
	var close := UiKit.GlyphButton.new(tr("Close"), UiKit.GlyphButton.Kind.SECONDARY)
	close.id = "close"
	close.font_size = 28
	close.position = Vector2(56, 996)
	close.size = Vector2(488, 80)
	close.pressed.connect(shut)
	page.add_child(close)
	if _free_drops_left():
		close.position.x = 370
		close.size.x = 174
		_shop_free = _free_drops_button(func():
			if _market and is_instance_valid(_market) and _market.visible:
				_fill_market()
				if not _free_drops_left() and is_instance_valid(_shop_free):
					_shop_free.visible = false
					close.position.x = 56
					close.size.x = 488)
		_shop_free.position = Vector2(56, 996)
		_shop_free.size = Vector2(304, 80)
		page.add_child(_shop_free)
	_fill_market()
	page.open()

func _free_preview() -> void:
	if _preview_box and is_instance_valid(_preview_box):
		_preview_box.queue_free()
	_preview_box = null
	_preview = null
	_preview_runner = null

## The preview: a little 3D world of its own inside the page, where the
## runner turns wearing whatever card is selected.
func _make_preview(page: Control) -> void:
	_free_preview()
	_preview_box = SubViewportContainer.new()
	_preview_box.stretch = true
	_preview_box.position = Vector2(56, 296)
	_preview_box.size = Vector2(488, 300)
	_preview_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(_preview_box)
	_preview = SubViewport.new()
	_preview.own_world_3d = true
	_preview.transparent_bg = true
	_preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_preview_box.add_child(_preview)
	_preview_root = Node3D.new()
	_preview.add_child(_preview_root)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = 26.0
	_preview.add_child(cam)
	cam.position = Vector3(0, 0.95, -3.9)
	cam.look_at(Vector3(0, 0.86, 0))

func _fill_market() -> void:
	for c in _market_body.get_children():
		c.queue_free()
	var body := _market_body
	for i in _shop_tabs.size():
		_shop_tabs[i].set_kind(UiKit.GlyphButton.Kind.PRIMARY if i == _market_tab else UiKit.GlyphButton.Kind.SECONDARY)
	var looks: bool = market_tabs[_market_tab] in ["Runners", "Outfits", "Hats", "Stones"]
	if _preview_box:
		_preview_box.visible = looks
		_preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS if looks else SubViewport.UPDATE_DISABLED
	var held := UiKit.label(UiKit.thousands(_save.bank), UiKit.display_font(), 30, UiKit.INK)
	held.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiKit.fit(held, 136.0)
	held.position = Vector2(292, 52)
	held.size = Vector2(136, 44)
	body.add_child(held)
	var drop := UiKit.DropGlyph.new(32)
	drop.position = Vector2(434, 58)
	body.add_child(drop)
	var shelf: String = market_tabs[_market_tab]
	match shelf:
		"Charms": _fill_charms(body)
		"Boosts": _fill_boosts(body)
		"Pass": _fill_pass(body)
		"Treasury": _fill_treasury(body)
		_: _fill_shelf(body, shelf)

## What the player has on, for a looks shelf.
func _worn(shelf: String) -> String:
	match shelf:
		"Runners": return _save.character
		"Outfits": return _save.garb
		"Hats": return _save.hat
		_: return _save.hue

func _owns_item(item: Dictionary) -> bool:
	return Shop.drops_price(item) == 0 or _save.owns(item.id)

func _chips(shelf: String, item: Dictionary) -> Array:
	match shelf:
		"Runners":
			var l: Dictionary = item.look
			var o: Dictionary = item.outfit
			return [l.get("skin", RunnerModel.DEFAULT_LOOK.skin), l.get("hair_col", RunnerModel.DEFAULT_LOOK.hair_col), o.get("shirt", RunnerModel.SHIRT)]
		"Outfits":
			var p: Dictionary = item.palette
			if p.is_empty():
				return []
			return [p.get("shirt", RunnerModel.SHIRT), p.get("scarf", RunnerModel.SCARF), p.get("trousers", RunnerModel.TROUSERS)]
		"Stones":
			return [item.gem, item.light]
		_:
			return []

## A looks shelf: a live 3D preview of the runner wearing what's selected,
## the cards, and one button that buys or puts it on.
func _fill_shelf(body: Control, shelf: String) -> void:
	var items := Shop.shelf(shelf, _save)
	if not _shop_sel.has(shelf):
		_shop_sel[shelf] = _worn(shelf)
	_shop_caption = UiKit.label("", UiKit.display_font(), 26, UiKit.INK)
	_shop_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shop_caption.position = Vector2(56, 598)
	_shop_caption.size = Vector2(488, 40)
	body.add_child(_shop_caption)
	# The cards, in a scrolling grid.
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(48, 642)
	scroll.size = Vector2(504, 236)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	var cards := {}
	for item in items:
		var card := ItemCard.new()
		card.title = str(item.title).split(" the ")[0] if shelf == "Runners" else tr(str(item.title)) # runners: the proper name, untranslated
		card.chips = _chips(shelf, item)
		var worn: bool = item.id == _worn(shelf)
		if worn:
			card.state = tr("Wearing") if shelf != "Runners" else tr("Running")
		elif _owns_item(item):
			card.state = tr("Yours")
		elif _save.trial_left(item.id) > 0:
			card.state = tr("On trial")
		else:
			var dp := Shop.drops_price(item)
			if dp > 0:
				card.price = UiKit.thousands(dp)
				card.drops_price = true
			else:
				card.price = str(_store.prices.get(Shop.product_of(item), tr("In store")))
		card.selected = item.id == _shop_sel[shelf]
		var id: String = item.id
		card.chosen.connect(func():
			_shop_sel[shelf] = id
			_online.track("item_view", {"id": id, "shelf": shelf, "owned": _owns_item(item)})
			for k in cards:
				cards[k].selected = k == id
			_shop_choose(shelf))
		grid.add_child(card)
		cards[id] = card
	_shop_action = UiKit.GlyphButton.new("", UiKit.GlyphButton.Kind.PRIMARY)
	_shop_action.id = "shop_action"
	_shop_action.font_size = 28
	_shop_action.position = Vector2(56, 892)
	_shop_action.size = Vector2(488, 92)
	body.add_child(_shop_action)
	_shop_action.pressed.connect(func(): _shop_act(shelf))
	_shop_try = _ad_button(tr("Watch ad: try it a day"), "trial", func():
		var id: String = _shop_sel[shelf]
		_save.start_trial(shelf, id)
		_save.save_to_disk()
		looks_changed.emit()
		if _market and is_instance_valid(_market) and _market.visible:
			_fill_market())
	_shop_try.font_size = 22
	_shop_try.position = Vector2(56, 892)
	_shop_try.size = Vector2(278, 92)
	body.add_child(_shop_try)
	_market_note = UiKit.label("", UiKit.text_font(900), 20, UiKit.CINNABAR)
	_market_note.position = Vector2(58, 296)
	body.add_child(_market_note)
	_shop_choose(shelf)

func _shop_item(shelf: String) -> Dictionary:
	for item in Shop.shelf(shelf, _save):
		if item.id == _shop_sel.get(shelf, ""):
			return item
	return {}

## Shows the selected item on the preview runner and sets the button.
func _shop_choose(shelf: String) -> void:
	var item := _shop_item(shelf)
	if item.is_empty():
		return
	var character := _save.character
	var outfit := _save.garb
	var hat := _save.hat
	var hue := _save.hue
	match shelf:
		"Runners": character = item.id
		"Outfits": outfit = item.id
		"Hats": hat = item.id
		"Stones": hue = item.id
	if _preview_runner:
		_preview_runner.queue_free()
	_preview_runner = Shop.dress(character, outfit, hat, hue)
	_preview_root.add_child(_preview_runner)
	_preview_runner.rotation.y = PI + 0.5
	_shop_caption.text = tr(item.title)
	var label: Label = _shop_action.get_child(0)
	var worn: bool = item.id == _worn(shelf)
	var dp := Shop.drops_price(item)
	if worn:
		label.text = tr("Running as %s") % item.title.split(" ")[0] if shelf == "Runners" else (tr("In the stone") if shelf == "Stones" else tr("Wearing"))
	elif _owns_item(item):
		label.text = (tr("Run as %s") % item.title.split(" ")[0]) if shelf == "Runners" else (tr("Use this hue") if shelf == "Stones" else tr("Wear"))
	elif dp > 0:
		label.text = (tr("Buy for %s") % UiKit.thousands(dp)) if _save.bank >= dp else (tr("%s sun-drops") % UiKit.thousands(dp))
	elif Shop.product_of(item) != "":
		label.text = tr("Buy for %s") % _store.prices.get(Shop.product_of(item), "…") if _store.ready_to_sell() else tr("Treasury closed")
	else:
		label.text = tr("Patrons only")
	# Not yours yet: wear it for a day for an ad, beside the price.
	var lent := _save.trial_left(item.id)
	_shop_try.visible = not _owns_item(item) and lent <= 0 and _ads.offers()
	if not _owns_item(item) and lent > 0:
		_shop_caption.text = tr("Yours for %d more hours") % ceili(lent / 3600.0)
		if worn:
			label.text = tr("Buy for %s") % (UiKit.thousands(dp) if dp > 0 else str(_store.prices.get(Shop.product_of(item), "…")))
		else:
			label.text = tr("Wear") if shelf != "Runners" else tr("Run as %s") % item.title.split(" ")[0]
	_shop_action.position.x = 344.0 if _shop_try.visible else 56.0
	_shop_action.size.x = 200.0 if _shop_try.visible else 488.0
	_shop_action._layout()

## The button: buy (sun-drops or the store), or put on what you own.
func _shop_act(shelf: String) -> void:
	var item := _shop_item(shelf)
	var lent := _save.trial_left(str(item.get("id", ""))) > 0
	if item.is_empty() or (item.id == _worn(shelf) and (_owns_item(item) or not lent)):
		return
	if not _owns_item(item) and not (lent and item.id != _worn(shelf)):
		var dp := Shop.drops_price(item)
		if dp > 0:
			if not _save.buy_item(item.id, dp):
				_online.track("too_few_drops", {"id": item.id, "drops": dp, "held": _save.bank})
				_market_note.text = tr("Not enough sun-drops yet.")
				return
			_online.track("market_buy", {"id": item.id, "shelf": shelf, "drops": dp})
		elif Shop.product_of(item) != "":
			_market_note.text = tr("Opening the store…")
			_store.buy(Shop.product_of(item))
			return
		else:
			return
	match shelf:
		"Runners": _save.character = item.id
		"Outfits": _save.garb = item.id
		"Hats": _save.hat = item.id
		"Stones": _save.hue = item.id
	_save.save_to_disk()
	_online.track("market_wear", {"id": item.id, "shelf": shelf})
	_online.queue_sync()
	looks_changed.emit()
	_fill_market()
	_refresh_title()

func _process(delta: float) -> void:
	_watch_screen(delta)
	if _preview_runner and is_instance_valid(_preview_runner):
		_preview_runner.rotation.y += delta * 0.6
		_preview_runner.animate(delta, 0.0)

## Boosts: used up when they're needed, bought one at a time.
func _fill_boosts(body: Control) -> void:
	_market_note = UiKit.label("", UiKit.text_font(900), 22, UiKit.CINNABAR)
	_market_note.position = Vector2(58, 300)
	body.add_child(_market_note)
	var y := 340.0
	for b in Shop.BOOSTS:
		var t := UiKit.label(tr(b.title), UiKit.display_font(), 28, UiKit.INK)
		t.position = Vector2(58, y)
		body.add_child(t)
		body.add_child(UiKit.wrapped(tr(b.text), UiKit.text_font(800), 23, UiKit.INK, Vector2(58, y + 42), 310, 90))
		var have := UiKit.label(tr("You hold %d") % _save.boosts(b.id), UiKit.text_font(900), 22, UiKit.CINNABAR)
		have.position = Vector2(58, y + 134)
		body.add_child(have)
		var cost: int = b.drops
		var btn := UiKit.GlyphButton.new(UiKit.thousands(cost),
			UiKit.GlyphButton.Kind.PRIMARY if _save.bank >= cost else UiKit.GlyphButton.Kind.SECONDARY)
		btn.font_size = 26
		btn.position = Vector2(384, y + 40)
		btn.size = Vector2(160, 76)
		var id: String = b.id
		btn.id = "buy_" + id
		btn.pressed.connect(func():
			if _save.buy_boost(id, cost):
				_save.save_to_disk()
				_online.track("boost_buy", {"id": id, "drops": cost})
				_online.queue_sync()
				_fill_market()
				_refresh_title()
			else:
				_online.track("too_few_drops", {"id": id, "drops": cost, "held": _save.bank})
				_market_note.text = tr("Not enough sun-drops yet."))
		body.add_child(btn)
		if _ads.offers() and _save.ads_left("free_boost", FREE_BOOSTS_A_DAY, MayaCalendar.today_local()) > 0:
			var free := _ad_button(tr("Watch ad: get one"), "free_boost", func():
				_save.count_ad("free_boost", MayaCalendar.today_local())
				_save.give_boost(id)
				_save.save_to_disk()
				_online.queue_sync()
				if _market and is_instance_valid(_market) and _market.visible:
					_fill_market())
			free.font_size = 22
			free.position = Vector2(264, y + 122)
			free.size = Vector2(280, 70)
			body.add_child(free)
		y += 210.0

## The Sunstone Pass: what it opens, and its two plans (each with the free
## trial Play offers this player), or how to manage it once it runs.
func _fill_pass(body: Control) -> void:
	_market_note = UiKit.label("", UiKit.text_font(900), 22, UiKit.CINNABAR)
	_market_note.position = Vector2(58, 300)
	body.add_child(_market_note)
	var y := 340.0
	for perk in Shop.PASS_PERKS:
		var mark := UiKit.label("•", UiKit.text_font(900), 24, UiKit.CINNABAR)
		mark.position = Vector2(58, y)
		body.add_child(mark)
		var l := UiKit.label(tr(perk), UiKit.text_font(800), 24, UiKit.INK)
		l.position = Vector2(92, y)
		body.add_child(l)
		y += 44.0
	y += 18.0
	if _save.has_pass():
		body.add_child(UiKit.wrapped(tr("The Pass is yours. Everything above is open on every phone you sign in on."),
			UiKit.text_font(800), 24, UiKit.INK, Vector2(58, y), 486, 90))
		var manage := UiKit.GlyphButton.new(tr("Manage in Google Play"), UiKit.GlyphButton.Kind.SECONDARY)
		manage.id = "manage_in_google_play"
		manage.font_size = 22
		manage.position = Vector2(56, y + 110)
		manage.size = Vector2(488, 70)
		manage.pressed.connect(func(): _store.manage_pass())
		body.add_child(manage)
		return
	if not _store.pass_ready():
		body.add_child(UiKit.wrapped(tr("The Pass opens here soon."),
			UiKit.text_font(800), 26, UiKit.INK, Vector2(58, y), 486, 80))
		return
	for plan in Shop.PASS_PLANS:
		var offer: Dictionary = _store.pass_plans.get(plan.id, {})
		if offer.is_empty():
			continue
		var t := UiKit.label(tr(plan.title), UiKit.display_font(), 26, UiKit.INK)
		t.position = Vector2(58, y)
		body.add_child(t)
		var trial: int = offer.get("trial_days", 0)
		var line := "%s %s" % [offer.price, tr(plan.per)]
		if trial > 0:
			line = tr("%d days free, then %s") % [trial, line]
		body.add_child(UiKit.wrapped(line, UiKit.text_font(800), 21, UiKit.INK, Vector2(58, y + 38), 300, 60))
		var btn := UiKit.GlyphButton.new(tr("Try free") if trial > 0 else tr("Join"),
			UiKit.GlyphButton.Kind.PRIMARY)
		btn.font_size = 24
		btn.position = Vector2(384, y + 6)
		btn.size = Vector2(160, 70)
		var id: String = plan.id
		btn.id = "pass_" + id
		btn.pressed.connect(func():
			_market_note.text = tr("Opening the store…")
			_store.buy_pass(id))
		body.add_child(btn)
		y += 112.0
	body.add_child(UiKit.wrapped(tr("Renews until you cancel in Google Play. Cancel during the free days and you pay nothing."),
		UiKit.text_font(800), 19, UiKit.INK, Vector2(58, y + 4), 486, 70))

## Real-money items through the store, priced by it in local currency.
func _fill_treasury(body: Control) -> void:
	_market_note = UiKit.label("", UiKit.text_font(900), 22, UiKit.CINNABAR)
	_market_note.position = Vector2(58, 300)
	body.add_child(_market_note)
	if not _store.ready_to_sell():
		body.add_child(UiKit.wrapped(tr("The treasury opens soon. Everything here will also be yours on any phone you sign in on."),
			UiKit.text_font(800), 26, UiKit.INK, Vector2(58, 340), 486, 120))
		return
	var y := 336.0
	for p in Shop.TREASURY:
		# Bought for good only: the pass's no-ads ends with it.
		var owned: bool = (p.id == "sunstone_remove_ads" and _save.entitlements.has("no_ads")) \
			or (p.id == "sunstone_patron" and _save.entitlements.has("patron"))
		var t := UiKit.label(tr(p.title), UiKit.display_font(), 24, UiKit.INK)
		t.position = Vector2(58, y)
		body.add_child(t)
		body.add_child(UiKit.wrapped(tr(p.text), UiKit.text_font(800), 21, UiKit.INK, Vector2(58, y + 34), 300, 56))
		var btn := UiKit.GlyphButton.new(tr("Yours") if owned else str(_store.prices.get(p.id, "…")),
			UiKit.GlyphButton.Kind.SECONDARY if owned else UiKit.GlyphButton.Kind.PRIMARY)
		btn.font_size = 22
		btn.position = Vector2(384, y + 6)
		btn.size = Vector2(160, 66)
		var id: String = p.id
		btn.id = "buy_" + id
		if not owned:
			btn.pressed.connect(func():
				_market_note.text = tr("Opening the store…")
				_store.buy(id))
		body.add_child(btn)
		y += 104.0
	var restore := UiKit.GlyphButton.new(tr("Restore purchases"), UiKit.GlyphButton.Kind.SECONDARY)
	restore.id = "restore_purchases"
	restore.font_size = 22
	restore.position = Vector2(56, 872)
	restore.size = Vector2(488, 62)
	restore.pressed.connect(func():
		_market_note.text = tr("Asking the store…")
		await _store.restore()
		_market_note.text = tr("Up to date."))
	body.add_child(restore)

func _fill_charms(body: Control) -> void:
	var y := 312.0
	for ch in Market.CHARMS:
		var tier := _save.charm_tier(ch.id)
		var t := UiKit.label(tr(ch.title), UiKit.display_font(), 28, UiKit.INK)
		t.position = Vector2(58, y)
		body.add_child(t)
		body.add_child(UiKit.wrapped(tr(ch.text), UiKit.text_font(800), 23, UiKit.INK, Vector2(58, y + 40), 486, 60))
		var marks := UiKit.TierMarks.new()
		marks.tier = tier
		marks.position = Vector2(58, y + 118)
		marks.size = Vector2(120, 32)
		body.add_child(marks)
		var now := UiKit.label(tr(ch.effects[tier - 1]) if tier > 0 else tr("Not yet"), UiKit.text_font(900), 22, UiKit.CINNABAR)
		now.position = Vector2(184, y + 120)
		body.add_child(now)
		var costs: Array = ch.costs
		var btn: UiKit.GlyphButton
		if tier >= costs.size():
			var by_pass := _save.has_pass() and _save.charm_bought(ch.id) < costs.size()
			btn = UiKit.GlyphButton.new(tr("By the Pass") if by_pass else tr("Complete"), UiKit.GlyphButton.Kind.SECONDARY)
			btn.id = "charm_complete"
		else:
			var cost: int = costs[tier]
			btn = UiKit.GlyphButton.new(UiKit.thousands(cost),
				UiKit.GlyphButton.Kind.PRIMARY if _save.bank >= cost else UiKit.GlyphButton.Kind.SECONDARY)
			var id: String = ch.id
			btn.id = "buy_" + id
			btn.pressed.connect(func():
				if _save.buy_charm(id):
					_save.save_to_disk()
					_online.track("market_buy", {"id": id, "shelf": "Charms", "tier": _save.charm_tier(id), "drops": cost})
					_online.queue_sync()
					_fill_market()
					_refresh_title()
				else:
					_online.track("too_few_drops", {"id": id, "drops": cost, "held": _save.bank}))
		btn.font_size = 26
		btn.position = Vector2(384, y + 104)
		btn.size = Vector2(160, 72)
		body.add_child(btn)
		y += 212.0

## Apple's own look for its button (App Review checks it): black, rounded,
## the Apple logo and "Sign in with Apple" in the system font. The logo is
## U+F8FF, which only Apple's system font draws — fine, this is iOS only.
func _apple_button() -> Button:
	var b := Button.new()
	b.text = "  " + tr("Sign in with Apple")
	var font := SystemFont.new()
	font.font_names = PackedStringArray([".AppleSystemUIFont", "SF Pro Text", "Helvetica Neue"])
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 30)
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color.BLACK if state != "pressed" else Color(0.18, 0.18, 0.18)
		box.set_corner_radius_all(14)
		b.add_theme_stylebox_override(state, box)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	return b

# ------------------------------------------------------------- gift offer ---

signal _offer_answer(watch: bool)

## The intro AdMob requires before a rewarded interstitial: what you'd get,
## a clear "No thanks", and time to choose. Returns true to watch (tapped, or
## the countdown ran out), false if declined.
func show_reward_offer(reward: int) -> bool:
	var answered := [false]
	var answer := func(yes: bool, how: String) -> void:
		if answered[0]:
			return
		answered[0] = true
		_online.track("gift_answer", {"answer": how})
		_gift.queue_free()
		_offer_answer.emit(yes)
	var m := _modal(560, 0.5, func(): answer.call(false, "close"))
	_gift = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 127
	_headline(page, tr("The temple's gift"))
	page.add_child(UiKit.wrapped(tr("Watch a short ad and the temple gives you %d sun-drops. Or carry on without it.") % reward,
		UiKit.text_font(800), 26, UiKit.INK, Vector2(58, 140), 330, 150))
	var ring := UiKit.Countdown.new()
	ring.seconds = 5.0
	ring.left = 5.0
	ring.position = Vector2(410, 140)
	ring.size = Vector2(130, 130)
	page.add_child(ring)
	var watch := UiKit.GlyphButton.new(tr("Watch ad: +%d") % reward, UiKit.GlyphButton.Kind.PRIMARY)
	watch.id = "ad_gift"
	_count_offer(watch, "gift")
	watch.plays_ad = true
	watch.font_size = 28
	watch.position = Vector2(56, 330)
	watch.size = Vector2(488, 100)
	page.add_child(watch)
	var no := UiKit.GlyphButton.new(tr("No thanks"), UiKit.GlyphButton.Kind.SECONDARY)
	no.id = "no_thanks"
	no.font_size = 30
	no.position = Vector2(56, 444)
	no.size = Vector2(488, 96)
	page.add_child(no)
	watch.pressed.connect(func(): answer.call(true, "watch"))
	no.pressed.connect(func(): answer.call(false, "no"))
	ring.expired.connect(func(): answer.call(true, "waited"))
	page.open()
	return await _offer_answer

# ----------------------------------------------------------- second wind ---

## After a fall or a crash: rise again for sun-drops, while the ring counts down.
## [cost] 0 = the Sunstone Pass pays (no ad offered then).
func show_second_wind(cost: int, held: int) -> void:
	_hide_all()
	if _offer:
		_offer.queue_free()
	var done := [false]
	var loading := [false]
	var finish := func(accepted: bool) -> void:
		if done[0]:
			return
		done[0] = true
		_offer.visible = false
		if accepted:
			second_wind_accepted.emit()
		else:
			second_wind_declined.emit()
	var m := _modal(560, 0.35, func(): finish.call(false))
	_offer = m[0]
	var page: UiKit.Page = m[1]
	_pin(page, BOTTOM_CENTER, Rect2(-300, -690, 600, 560)) # low, so he stays in view above it
	page.seed = 83
	_headline(page, tr("Second wind"))
	page.add_child(UiKit.wrapped(tr("Rise again where you fell, with the jaguars driven off and the stone relit."),
		UiKit.text_font(800), 26, UiKit.INK, Vector2(58, 140), 330, 126))
	var ring := UiKit.Countdown.new()
	ring.position = Vector2(410, 140)
	ring.size = Vector2(130, 130)
	page.add_child(ring)
	var held_l := UiKit.label(tr("The Pass carries you") if cost == 0 else tr("You hold %s") % UiKit.thousands(held),
		UiKit.text_font(900), 24, UiKit.CINNABAR)
	held_l.position = Vector2(58, 296)
	page.add_child(held_l)
	var can_pay := held >= cost
	var by_ad := _ads.offers() and cost > 0
	var rise := UiKit.GlyphButton.new(tr("Rise again") if cost == 0 else tr("Rise for %d") % cost, UiKit.GlyphButton.Kind.PRIMARY)
	rise.id = "rise"
	rise.font_size = 24 if by_ad else 30
	rise.position = Vector2(56, 446 if by_ad else 342)
	rise.size = Vector2(238 if by_ad else 488, 92 if by_ad else 108)
	rise.visible = can_pay
	page.add_child(rise)
	var watch := UiKit.GlyphButton.new(tr("Watch ad: rise again"), UiKit.GlyphButton.Kind.PRIMARY)
	watch.id = "watch_ad_rise_again"
	watch.id = "ad_second_wind"
	if by_ad:
		_count_offer(watch, "second_wind")
	watch.plays_ad = true
	watch.font_size = 30
	watch.position = Vector2(56, 336)
	watch.size = Vector2(488, 100)
	watch.visible = by_ad
	page.add_child(watch)
	var no := UiKit.GlyphButton.new(tr("Let it end"), UiKit.GlyphButton.Kind.SECONDARY)
	no.id = "let_it_end"
	no.font_size = 26
	no.position = Vector2(56, 460)
	no.size = Vector2(488, 80)
	if by_ad:
		no.position = Vector2(306 if can_pay else 56, 446)
		no.size = Vector2(238 if can_pay else 488, 92)
	page.add_child(no)
	rise.pressed.connect(func(): finish.call(true))
	watch.pressed.connect(func():
		if done[0]:
			return
		ring.set_process(false) # the ad is the player's choice; don't let the clock run out under it
		if loading[0]:
			return
		loading[0] = true
		watch.text = tr("Loading ad…")
		var result: Ads.Result = await _watch("second_wind")
		if done[0]:
			return
		if result == Ads.Result.UNAVAILABLE:
			watch.text = tr("No ad right now")
			if can_pay:
				ring.set_process(true) # sun-drops still will do
				return
			await get_tree().create_timer(1.4).timeout
			if done[0]:
				return
		done[0] = true
		_offer.visible = false
		if result == Ads.Result.EARNED:
			second_wind_by_ad.emit()
		else:
			second_wind_declined.emit())
	no.pressed.connect(func(): finish.call(false))
	ring.expired.connect(func(): finish.call(false))
	page.open()

# -------------------------------------------------------------- records ---

## How deep into the night a run reached, in words.
## How deep into the nights a distance reaches: "Night 2, 40% to dawn".
static func night_name(metres: float) -> String:
	var at := Nights.locate(maxf(metres, 0.0))
	if at.dawn:
		return TranslationServer.translate("Dawn of night %d") % at.n
	return TranslationServer.translate("Night %d, %d%% to dawn") % [at.n, int(at.t * 100.0)]

static func duration_text(seconds: float) -> String:
	var m := int(seconds / 60.0)
	if m < 60:
		return TranslationServer.translate("%d min") % m
	return TranslationServer.translate("%d h %d min") % [m / 60, m % 60]

## The record book: every count the codex keeps, one register per line.
## Shares the run: the results page over the painted world, the buttons
## hidden and the game's name along the foot, as a picture, with a line
## about the run and where to get the game.
func _share_run(metres: int, night_line: String, page: Control, buttons: Array) -> void:
	_online.track("share_run", {"distance": metres})
	for b in buttons:
		b.visible = false
	# The card: the page down to its rule, the name strip right under it.
	var card := page.get_global_rect()
	var cut := card.position.y + 470.0 * card.size.y / page.size.y
	var strip := ShareStrip.new()
	_results.add_child(strip)
	strip.position = Vector2(0, cut)
	strip.size = Vector2(get_viewport().get_visible_rect().size.x, 120)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	strip.queue_free()
	# Crop to the card with a band of the painted night above it.
	var k := shot.get_width() / get_viewport().get_visible_rect().size.x
	var top := int(maxf(card.position.y - 120.0, 0.0) * k)
	var bottom := int(minf(cut + 120.0, get_viewport().get_visible_rect().size.y) * k)
	var img := shot.get_region(Rect2i(0, top, shot.get_width(), bottom - top))
	for b in buttons:
		if is_instance_valid(b):
			b.visible = true
	DirAccess.make_dir_recursive_absolute("user://share")
	var path := "user://share/run.jpg"
	img.save_jpg(path, 0.9)
	var where := (" (%s)" % night_line) if night_line != "" else ""
	var text := tr("I carried the sun %s m through Xibalba%s in Sunstone: Maya Temple Runner. %s") % [
		UiKit.thousands(metres), where, PLAY_PAGE]
	Engine.get_singleton("SunstoneGoogleSignIn").call("shareImage", ProjectSettings.globalize_path(path), text)

## The foot of a shared run card: a paper strip with the game's name.
class ShareStrip:
	extends Control
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	func _draw() -> void:
		var r := Rect2(Vector2(0, 8), size - Vector2(0, 8))
		UiKit.draw_paper(self, UiKit.torn(r, 29, 2.0))
		UiKit.draw_rule(self, Vector2(18, 22), Vector2(size.x - 18, 22), UiKit.CINNABAR, 3.0, 31)
		var font: Font = UiKit.display_font()
		var title := tr("Sunstone: Maya Temple Runner")
		var tw := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		var c := Vector2(size.x / 2.0, size.y / 2.0 + 10)
		UiKit.draw_kin(self, c - Vector2(tw / 2.0 + 38, 4), 24.0, 1.0, 3.0)
		draw_string(font, Vector2(c.x - tw / 2.0 + 10, c.y + 8), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UiKit.INK)
		var sub := tr("On Google Play")
		var sf := UiKit.text_font(900)
		var sw := sf.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(sf, Vector2(c.x - sw / 2.0 + 10, c.y + 40), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UiKit.CINNABAR)

## Rate Sunstone: the store's own page for the game. (The in-app review
## sheet is rationed by the store and may not show when asked, so a button
## the player pressed goes straight to the listing.)
const PLAY_PAGE := "https://play.google.com/store/apps/details?id=com.pranta.sunstone"
const APP_STORE_REVIEW := "https://apps.apple.com/app/id6818707768?action=write-review"
func _rate() -> void:
	if OS.get_name() == "iOS":
		OS.shell_open(APP_STORE_REVIEW)
		return
	if Engine.has_singleton("SunstoneGoogleSignIn"):
		Engine.get_singleton("SunstoneGoogleSignIn").call("openStorePage")
	else:
		OS.shell_open(PLAY_PAGE)

# ---------------------------------------------------------- how to play ---

## Each rule of the game beside an inked sign: [sign, heading, text].
const HOWTO := [
	["lanes", "Swipe left or right", "Change lane. Go round fallen stelae, obsidian blades and stone jaguars."],
	["up", "Swipe up", "Jump over low walls and pits."],
	["down", "Swipe down", "Slide under stone lintels and diving bats. In the air, it drops you straight down."],
	["tap", "Tap to flare", "Your light reaches far down the road and jaguars freeze to stone. Each flare costs light: below the red mark on the sun it only fizzles."],
	["sun", "Your light", "It's how far you can see, and it fades as you run. Run through sun-drops to feed it. A whole line pays a bonus."],
	["pack", "The pack behind you", "Stone jaguars follow you. They close in when your light is low or you stumble. If your light goes out, they catch you."],
	["hit", "One wrong move", "Run into anything head-on and the night is over. Clip something while changing lanes and you stumble; stumble twice in a row and the pack has you."],
	["close", "Close calls", "Dodge at the very last moment for extra sun-drops. Several in a row pay more."],
	["dawn", "Make it to dawn", "Each night is three Houses of Xibalba, each with its own dangers. Survive them and the sun rises; then the next night begins, faster."],
]

## How to play: the swipes, the flare, the light and the pack, on one
## scrolling codex page.
func _open_howto() -> void:
	if _online:
		_online.track("howto_open", {"runs": _save.runs})
	if _howto:
		_howto.queue_free()
	var vp := get_viewport().get_visible_rect().size
	var height := minf(1180.0, vp.y - 120.0)
	var m := _modal(height, 0.7)
	_howto = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 53
	_headline(page, tr("How to play"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.position = Vector2(40, 136)
	scroll.size = Vector2(520, height - 136 - 150)
	page.add_child(scroll)
	var content := Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(content)
	var y := 8.0
	for i in HOWTO.size():
		var row: Array = HOWTO[i]
		var sign := HowSign.new()
		sign.kind = row[0]
		sign.position = Vector2(14, y + 4)
		sign.size = Vector2(104, 104)
		content.add_child(sign)
		var head := UiKit.label(tr(row[1]), UiKit.display_font(), 30, UiKit.CINNABAR if i == 3 else UiKit.INK)
		head.position = Vector2(136, y)
		content.add_child(head)
		var text: String = tr(row[2])
		UiKit.fit(head, 370.0)
		var body := UiKit.wrapped(text, UiKit.text_font(800), 24, UiKit.INK, Vector2(136, y + 44), 370)
		content.add_child(body)
		y += maxf(124.0, 52.0 + UiKit.text_height(body)) + 18.0
		if i < HOWTO.size() - 1:
			var r := Rule.new(60 + i)
			r.position = Vector2(14, y - 16)
			r.size = Vector2(490, 12)
			content.add_child(r)
	content.custom_minimum_size = Vector2(520, y)
	# A fade at the foot of the text: there's more below.
	var more := UiKit.label(tr("Scroll for more"), UiKit.text_font(900), 22, Color(UiKit.CINNABAR, 0.8))
	more.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	more.position = Vector2(56, height - 150)
	more.size = Vector2(488, 30)
	page.add_child(more)
	scroll.get_v_scroll_bar().value_changed.connect(func(v: float):
		more.visible = v < y - scroll.size.y - 40.0)
	var done := UiKit.GlyphButton.new(tr("Got it"), UiKit.GlyphButton.Kind.PRIMARY)
	done.id = "got_it"
	done.position = Vector2(56, height - 116)
	done.size = Vector2(488, 96)
	done.pressed.connect(func(): _howto.visible = false)
	page.add_child(done)
	page.open()

## The sign beside each rule: a glyph block with the move inked on it.
class HowSign:
	extends Control
	var kind := ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		var block := UiKit.glyph_block(rect, kind.length() * 7)
		UiKit.draw_paper(self, block, Color.WHITE)
		UiKit.draw_ink(self, block, UiKit.INK, 4.0)
		var c := size / 2.0
		var u := size.x / 100.0
		match kind:
			"lanes":
				_arrow(c + Vector2(-6, 0) * u, Vector2(-1, 0), 30 * u)
				_arrow(c + Vector2(6, 0) * u, Vector2(1, 0), 30 * u)
			"up":
				_arrow(c + Vector2(0, 16) * u, Vector2(0, -1), 40 * u)
				draw_line(c + Vector2(-26, 30) * u, c + Vector2(26, 30) * u, UiKit.INK, 5.0 * u, true)
			"down":
				_arrow(c + Vector2(0, -22) * u, Vector2(0, 1), 36 * u)
				draw_line(c + Vector2(-28, -28) * u, c + Vector2(28, -28) * u, UiKit.INK, 7.0 * u, true)
			"tap":
				for k in 3:
					draw_arc(c, (10 + k * 11) * u, 0.0, TAU, 32, Color(UiKit.CINNABAR if k > 0 else UiKit.INK, 1.0 - k * 0.25), 4.0 * u, true)
				draw_circle(c, 7 * u, UiKit.INK, true, -1.0, true)
			"sun":
				UiKit.draw_kin(self, c, 26 * u, 1.0, 3.0 * u)
			"pack", "hit", "close", "dawn":
				_special(c, u)

	func _special(c: Vector2, u: float) -> void:
		match kind:
			"pack":
				# Jaguar eyes in the dark.
				for side in [-1.0, 1.0]:
					var ec := c + Vector2(side * 18, 0) * u
					var eye := UiKit.ellipse(ec, 14 * u, 7 * u, side * 0.25, 18)
					draw_colored_polygon(eye, UiKit.OCHRE)
					draw_polyline(UiKit.closed(eye), UiKit.INK, 3.0 * u, true)
					draw_line(ec + Vector2(0, -6) * u, ec + Vector2(0, 6) * u, UiKit.INK, 3.5 * u, true)
			"hit":
				# A stela, struck.
				draw_rect(Rect2(c + Vector2(-14, -30) * u, Vector2(28, 60) * u), UiKit.STUCCO.darkened(0.15))
				draw_rect(Rect2(c + Vector2(-14, -30) * u, Vector2(28, 60) * u), UiKit.INK, false, 3.5 * u)
				for k in 4:
					var a := TAU * k / 4.0 + PI / 4.0
					var d := Vector2(cos(a), sin(a))
					draw_line(c + d * 24 * u, c + d * 40 * u, UiKit.CINNABAR, 4.5 * u, true)
			"close":
				# A runner's path just missing a block.
				draw_rect(Rect2(c + Vector2(6, -22) * u, Vector2(24, 44) * u), UiKit.STUCCO.darkened(0.15))
				draw_rect(Rect2(c + Vector2(6, -22) * u, Vector2(24, 44) * u), UiKit.INK, false, 3.5 * u)
				var pts := PackedVector2Array()
				for k in 13:
					var t := k / 12.0
					pts.append(c + Vector2(-30 + 6.0 * sin(t * PI) * 3.0, 34 - t * 68) * u + Vector2(-4, 0) * u)
				draw_polyline(pts, UiKit.CINNABAR, 4.5 * u, true)
			"dawn":
				# The sun rising over the line of the earth.
				draw_arc(c + Vector2(0, 14) * u, 22 * u, PI, TAU, 24, UiKit.OCHRE, 7.0 * u, true)
				for k in 5:
					var a := PI + PI * (k + 0.5) / 5.0
					var d := Vector2(cos(a), sin(a))
					draw_line(c + Vector2(0, 14) * u + d * 30 * u, c + Vector2(0, 14) * u + d * 40 * u, UiKit.INK, 4.0 * u, true)
				draw_line(c + Vector2(-38, 16) * u, c + Vector2(38, 16) * u, UiKit.INK, 5.0 * u, true)

	func _arrow(from: Vector2, dir: Vector2, length: float) -> void:
		var tip := from + dir * length
		draw_line(from, tip, UiKit.INK, length * 0.16, true)
		var side := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip + dir * length * 0.32, tip + side * length * 0.3, tip - side * length * 0.3]), UiKit.CINNABAR)
		draw_polyline(PackedVector2Array([tip + dir * length * 0.32, tip + side * length * 0.3, tip - side * length * 0.3, tip + dir * length * 0.32]), UiKit.INK, 3.0, true)

func _open_records() -> void:
	if _records:
		_records.queue_free()
	var rows := [
		["Best distance", tr("%s m") % UiKit.thousands(_save.best)],
		["Runs", UiKit.thousands(_save.runs)],
		["Distance run", tr("%.1f km") % (_save.total_distance / 1000.0)],
		["Sun-drops gathered", UiKit.thousands(_save.total_drops)],
		["Most in one run", UiKit.thousands(_save.best_drops)],
		["Flares", UiKit.thousands(_save.flares)],
		["Deepest night", night_name(_save.best) if _save.runs > 0 else "-"],
		["Time in Xibalba", duration_text(_save.play_seconds)],
	]
	var top := _save.most_common_death()
	var height := 210.0 + rows.size() * 64.0 + (96.0 if top != "" else 0.0) + 150.0
	var m := _modal(height)
	_records = m[0]
	var page: UiKit.Page = m[1]
	page.seed = 29
	_headline(page, tr("Records"))
	var y := 146.0
	for row in rows:
		var name_l := UiKit.label(tr(row[0]), UiKit.text_font(900), 28, UiKit.INK)
		UiKit.fit(name_l, 320.0)
		name_l.position = Vector2(58, y)
		page.add_child(name_l)
		var val := UiKit.label(row[1], UiKit.display_font(), 28, UiKit.CINNABAR if row[0] == "Best distance" else UiKit.INK)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		# From just past its name to the margin, shrunk to fit ("Night 12, 45% to dawn").
		var vx := 58.0 + name_l.get_minimum_size().x + 18.0
		UiKit.fit(val, 544.0 - vx) # before sizing: a Label never sizes below its text
		val.position = Vector2(vx, y - 2)
		val.size = Vector2(544.0 - vx, 40)
		page.add_child(val)
		y += 64.0
	if top != "":
		_rule(page, y + 4, 31)
		var t := UiKit.wrapped(tr("Most runs end: %s") % tr(top).to_lower(), UiKit.text_font(900), 26, UiKit.INK, Vector2(58, y + 24), 486, 60)
		page.add_child(t)
		y += 96.0
	var done := UiKit.GlyphButton.new(tr("Done"), UiKit.GlyphButton.Kind.PRIMARY)
	done.id = "done"
	done.position = Vector2(56, y + 24)
	done.size = Vector2(488, 104)
	done.pressed.connect(func(): _records.visible = false)
	page.add_child(done)
	page.open()

# -------------------------------------------------------------- results ---

## The run, recorded as a codex entry: what ended it, the distance in our
## numerals and in Maya ones, the sun-drops gathered, and the way back in.
## [daily] is {name, best, is_best} after a daily dusk, empty otherwise.
func show_results(cause: String, metres: int, drop_count: int, best: int, is_best: bool, daily := {}, new_glyphs: Array[String] = [], night_line := "") -> void:
	_hide_all()
	if _results:
		_results.queue_free()
	_results = _layer()
	var shade := ColorRect.new()
	shade.color = Color(UiKit.NIGHT, 0.4)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_results.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var page := UiKit.Page.new()
	page.seed = 19
	_results.add_child(page)
	_pin(page, BOTTOM_CENTER, Rect2(-310, -800, 620, 744))

	var night_l := UiKit.label(night_line, UiKit.text_font(900), 24, UiKit.CINNABAR)
	night_l.position = Vector2(58, 40)
	page.add_child(night_l)
	var head := UiKit.wrapped(tr(cause), UiKit.display_font(), 30, UiKit.INK, Vector2(56, 74), 430, 96)
	UiKit.fit_wrapped(head, 96.0, 20)
	page.add_child(head)
	var shut := _close_button(page, 494, func(): home_pressed.emit())
	_rule(page, 172, 21)

	var dist := UiKit.label(tr("%s m") % "0", UiKit.display_font(), 88, UiKit.INK)
	dist.position = Vector2(52, 180)
	# Sized for the final count, so a 10 km run stays clear of the Maya numeral.
	dist.text = tr("%s m") % UiKit.thousands(metres)
	UiKit.fit(dist, 446.0)
	dist.text = tr("%s m") % "0"
	page.add_child(dist)
	var maya := MayaNumber.new()
	maya.position = Vector2(510, 196)
	maya.size = Vector2(40, 120)
	page.add_child(maya)

	var glyph := UiKit.DropGlyph.new(36)
	glyph.position = Vector2(58, 326)
	page.add_child(glyph)
	var watch_ref: Array = [null]
	var drops := UiKit.label(tr("+%d sun-drops") % drop_count, UiKit.text_font(900), 32, UiKit.INK)
	drops.position = Vector2(106, 318)
	page.add_child(drops)
	# An ad for sun-drops, in a register of its own: the run's again, or the
	# free ones when the run gathered fewer than those.
	var watch: UiKit.GlyphButton
	if drop_count >= Ads.FREE_DROPS and _ads.offers() or drop_count > 0 and _ads.offers() and not _free_drops_left():
		watch = _ad_button(tr("Watch ad: double sun-drops"), "double_drops", func():
			_pay(drop_count)
			if is_instance_valid(drops):
				drops.text = tr("+%d sun-drops") % (drop_count * 2), UiKit.GlyphButton.Kind.PRIMARY)
	elif _free_drops_left():
		watch = _free_drops_button(func():
			if is_instance_valid(drops):
				drops.text = tr("+%d sun-drops") % (drop_count + Ads.FREE_DROPS)
			if is_instance_valid(watch_ref[0]):
				watch_ref[0].visible = false)
		watch_ref[0] = watch
	var below := 0.0
	if watch:
		below = 92.0
		page.offset_top -= below
		watch.font_size = 26
		watch.position = Vector2(56, 476)
		watch.size = Vector2(508, 84)
		page.add_child(watch)

	var best_text := tr("New best") if is_best else tr("Best %s m") % UiKit.thousands(best)
	var highlight := is_best
	if not daily.is_empty():
		highlight = daily.is_best
		best_text = (tr("New best for %s") % daily.name) if daily.is_best else (tr("Best for %s: %s m") % [daily.name, UiKit.thousands(daily.best)])
	var best_l := UiKit.label(best_text,
		UiKit.display_font() if highlight else UiKit.text_font(900), 30, UiKit.CINNABAR if highlight else UiKit.INK)
	best_l.position = Vector2(58, 372)
	page.add_child(best_l)
	if not new_glyphs.is_empty():
		var g_text := tr("New glyph: %s") % tr(Glyphs.def(new_glyphs[0]).title) if new_glyphs.size() == 1 else tr("%d new glyphs") % new_glyphs.size()
		var g := UiKit.label(g_text, UiKit.display_font(), 24, UiKit.CINNABAR)
		g.position = Vector2(58, 414)
		page.add_child(g)
	_rule(page, 460, 23)

	var hidden: Array = [] # left out of a shared picture, besides the buttons
	var again := UiKit.GlyphButton.new(tr("Run again"), UiKit.GlyphButton.Kind.PRIMARY)
	again.id = "run_again"
	again.position = Vector2(56, 484 + below)
	again.size = Vector2(508, 116)
	again.pressed.connect(func(): again_pressed.emit())
	page.add_child(again)
	var home := UiKit.GlyphButton.new(tr("Home"), UiKit.GlyphButton.Kind.SECONDARY)
	home.id = "home"
	home.font_size = 30
	home.position = Vector2(56, 614 + below)
	home.size = Vector2(508, 96)
	home.pressed.connect(func(): home_pressed.emit())
	page.add_child(home)
	if Engine.has_singleton("SunstoneGoogleSignIn"):
		# Share the run: Home steps aside for it.
		home.size = Vector2(316, 96)
		var share := UiKit.GlyphButton.new(tr("Share"), UiKit.GlyphButton.Kind.SECONDARY)
		share.id = "share"
		share.font_size = 30
		share.position = Vector2(384, 614 + below)
		share.size = Vector2(180, 96)
		share.pressed.connect(func():
			var on := hidden.filter(func(c): return is_instance_valid(c) and c.visible)
			_share_run(metres, night_line, page, [again, home, share, shut] + ([watch] if watch and watch.visible else []) + on))
		page.add_child(share)

	if feel_every > 0 and _save.runs >= FEEL_FROM and (_save.runs - FEEL_FROM) % feel_every == 0:
		hidden.append(_ask_feel(below))

	# The one orchestrated moment: the page unfolds, then the distance is
	# counted out — in both kinds of numerals.
	page.open()
	var tw := page.create_tween()
	tw.tween_interval(0.5)
	tw.tween_method(func(v: float):
		dist.text = tr("%s m") % UiKit.thousands(int(v))
		maya.set_value(int(v)), 0.0, float(metres), 0.8).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

const FEEL_FROM := 3 ## the run it's first asked after

## "How was that run?" on a strip above the results: one tap, or ignore it. The
## dashboard's Levels page reads the answers (run_feel).
func _ask_feel(below: float) -> Control:
	var strip := UiKit.Page.new()
	strip.seed = 43
	_results.add_child(strip)
	_pin(strip, BOTTOM_CENTER, Rect2(-310, -974 - below, 620, 164))
	var ask := UiKit.label(tr("How was that run?"), UiKit.text_font(900), 26, UiKit.INK)
	UiKit.fit(ask, 508.0)
	ask.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ask.position = Vector2(56, 28)
	ask.size = Vector2(508, 34)
	strip.add_child(ask)
	var answers: Array[UiKit.GlyphButton] = []
	for a: Array in [["easy", tr("Too easy")], ["right", tr("Just right")], ["hard", tr("Too hard")]]:
		var b := UiKit.GlyphButton.new(a[1], UiKit.GlyphButton.Kind.SECONDARY)
		b.id = "feel_" + a[0]
		b.font_size = 22
		b.position = Vector2(44 + answers.size() * 180, 68)
		b.size = Vector2(172, 70)
		strip.add_child(b)
		answers.append(b)
		b.pressed.connect(func():
			var facts := run_facts.duplicate()
			facts["answer"] = a[0]
			_online.track("run_feel", facts)
			for other in answers:
				other.visible = false
			ask.text = tr("Thanks! That shapes the next nights.")
			ask.label_settings.font_size = 26
			UiKit.fit(ask, 508.0)
			ask.position.y = 62
			get_tree().create_timer(1.6).timeout.connect(func():
				if is_instance_valid(strip):
					strip.visible = false))
	strip.open()
	return strip
