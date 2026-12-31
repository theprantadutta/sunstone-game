class_name UiKit
## The Sunstone design system in code: the Codex. Every screen is a page from a
## Maya codex — lime-stucco bark paper, black ink linework, cinnabar-red rules
## between registers, glyph-block cartouches for buttons. See DESIGN.md.
##
## Lines waver like a scribe's hand, but steadily (seeded), never boiling.

const INK := Color("#1B1410")
const STUCCO := Color("#E3D5BA")
const STUCCO_SHADE := Color("#C9B48A")
const CINNABAR := Color("#B8322A")
const CINNABAR_DEEP := Color("#7A1D17")
const MAYA_BLUE := Color("#3FA7B5")
const OCHRE := Color("#E3A82F") ## the sun, sun-drops
const OCHRE_LIGHT := Color("#EBCB93")
const PLUM := Color("#201637")
const GOLD := Color("#E8B65B")
const IVORY := Color("#F2E6D0")
const JADE := Color("#6DC9BC")
const NIGHT := Color("#0B0E24") ## the dim behind an open page

static var _display: FontFile
static var _text := {}
static var _paper: Texture2D
static var _script := "" ## the Noto face the current language needs: "", or a file name
static var _noto_at := {} ## weight -> that Noto face as a FontVariation at that weight

## Scripts Nunito and Dela Gothic don't cover. Only the current language's face is
## a fallback: any fallback makes Godot lay out every line taller (their metrics
## count), which spread the English and Latin pages apart.
const SCRIPT_FONTS := {"hi": "NotoSansDevanagari", "bn": "NotoSansBengali", "ar": "NotoSansArabic"}

## Points the fonts' fallback at [locale]'s script (call after changing language).
static func use_script_fonts(locale: String) -> void:
	_script = SCRIPT_FONTS.get(locale.split("_")[0], "")
	_noto_at.clear()
	if _display:
		_display.fallbacks = _fallbacks(900)
	for w in _text:
		var fv: FontVariation = _text[w]
		fv.fallbacks = _fallbacks(w)
		(fv.base_font as FontFile).fallbacks = _fallbacks(w)

## The Noto fallback at a weight, so a heavy label stays heavy in any script.
static func _fallbacks(weight: int) -> Array[Font]:
	var out: Array[Font] = []
	if _script == "":
		return out
	if not _noto_at.has(weight):
		_noto_at[weight] = _weighted(load("res://assets/fonts/%s.ttf" % _script), weight)
	out.append(_noto_at[weight])
	return out

static func _weighted(base: Font, weight: int) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return fv

static func display_font() -> FontFile:
	if _display == null:
		_display = load("res://assets/fonts/DelaGothicOne-Regular.ttf")
		_display.fallbacks = _fallbacks(900) # Dela Gothic is a heavy face
	return _display

## Nunito at a given weight (700, 800, 900) from the variable font.
static func text_font(weight := 800) -> Font:
	if not _text.has(weight):
		var base: FontFile = load("res://assets/fonts/Nunito-Variable.ttf")
		var fv := _weighted(base, weight)
		fv.fallbacks = _fallbacks(weight) # the weight reaches the fallback too
		_text[weight] = fv
	return _text[weight]

static func paper() -> Texture2D:
	if _paper == null:
		_paper = load("res://assets/ui/paper.png")
	return _paper

## Shrinks [l]'s font until its text fits in [width] (a one-line label whose
## text can outgrow its box: a long day name, a deep night, a big number).
static func fit(l: Label, width: float, min_size := 16) -> Label:
	var ls := l.label_settings
	# The label's own measure (text plus whatever the theme adds), not the font's.
	while ls.font_size > min_size and l.get_minimum_size().x > width:
		ls.font_size -= 1
	return l

## Shrinks a wrapping label's font until all its lines fit in [height].
static func fit_wrapped(l: Label, height: float, min_size := 16) -> Label:
	var ls := l.label_settings
	while ls.font_size > min_size and l.get_line_count() * l.get_line_height() > height:
		ls.font_size -= 1
	return l

static func label(text: String, font: Font, size: int, color: Color, outline := 0, outline_color := INK) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = outline_color
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## A label that wraps within [width] at [pos]. Order matters: wrapping must be
## on before the label is sized or placed, or it locks to the unwrapped width.
static func wrapped(text: String, font: Font, size: int, color: Color, pos: Vector2, width: float, height := 0.0) -> Label:
	var l := label(text, font, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(width, 0)
	l.size = Vector2(width, height)
	l.position = pos
	_snug(l)
	# Some languages need more room than the page was drawn for.
	while height > 0.0 and l.label_settings.font_size > 17 and text_height(l) > height * 1.08:
		l.label_settings.font_size -= 1
		_snug(l)
	return l

## Arabic, Hindi and Bengali come from fonts with much taller lines: draws them
## as far apart as Nunito's, so text takes the room it was given.
static func _snug(l: Label) -> void:
	var ls := l.label_settings
	ls.line_spacing = minf(3.0, ls.font_size * 1.42 + 3.0 - _lines(l).y)

## How tall a wrapping label's lines are together.
static func text_height(l: Label) -> float:
	var m := _lines(l)
	return m.x * (m.y + l.label_settings.line_spacing)

## How many lines a wrapping label breaks into, and how tall the tallest is. (A
## label itself only knows once it's in the scene.)
static func _lines(l: Label) -> Vector2:
	var p := TextParagraph.new()
	p.width = l.size.x
	p.add_string(l.text, l.label_settings.font, l.label_settings.font_size)
	var tallest := 0.0
	for i in p.get_line_count():
		tallest = maxf(tallest, p.get_line_ascent(i) + p.get_line_descent(i))
	return Vector2(p.get_line_count(), tallest)

## "1240" → "1,240".
static func thousands(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if n < 0 else "") + digits + out

## Told of every tap on a button, before the button acts: (control, id).
## GameUI turns it into the "tap" event.
static var on_tap := Callable()

static func tapped(button: Control, id: String) -> void:
	if on_tap.is_valid():
		on_tap.call(button, id)

# ============================================================ geometry ===

## A steady hand-drawn waver along a perimeter: two slow sines, seeded.
static func _waver(t: float, seed: int, amount: float) -> float:
	return amount * (sin(t * 7.0 + seed * 1.7) * 0.6 + sin(t * 17.0 + seed * 0.9) * 0.4)

## The glyph block: the squared, puffy cartouche Maya scribes wrote each glyph
## into — rounded corners and gently bulging sides.
static func glyph_block(rect: Rect2, seed := 0, wobble := 1.0) -> PackedVector2Array:
	var m := minf(rect.size.x, rect.size.y)
	var r := m * 0.3
	var bulge := m * 0.05
	var corners := [
		Vector2(rect.end.x - r, rect.position.y + r), Vector2(rect.end.x - r, rect.end.y - r),
		Vector2(rect.position.x + r, rect.end.y - r), Vector2(rect.position.x + r, rect.position.y + r),
	]
	var pts := PackedVector2Array()
	for k in 4:
		var a0 := -PI / 2.0 + k * PI / 2.0
		var c: Vector2 = corners[k]
		for i in 7:
			var a := a0 + PI / 2.0 * i / 6.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		var a1 := a0 + PI / 2.0
		var from := c + Vector2(cos(a1), sin(a1)) * r
		var nxt: Vector2 = corners[(k + 1) % 4]
		var to := nxt + Vector2(cos(a1), sin(a1)) * r
		var normal := Vector2(cos(a1), sin(a1))
		var steps := maxi(int(from.distance_to(to) / 14.0), 2)
		for i in range(1, steps):
			var t := float(i) / steps
			pts.append(from.lerp(to, t) + normal * bulge * sin(PI * t))
	if wobble > 0.0:
		var c0 := rect.get_center()
		for i in pts.size():
			var d := (pts[i] - c0).normalized()
			pts[i] += d * _waver(float(i) / pts.size() * TAU, seed, wobble)
	return pts

## A paper rectangle with a slightly torn, hand-cut edge.
static func torn(rect: Rect2, seed := 0, rough := 1.8) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts := PackedVector2Array()
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for k in 4:
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[(k + 1) % 4]
		var n := (b - a).normalized().orthogonal()
		var steps := maxi(int(a.distance_to(b) / 16.0), 2)
		for i in steps:
			var t := float(i) / steps
			pts.append(a.lerp(b, t) + n * rng.randf_range(-rough, rough))
	return pts

static func ellipse(c: Vector2, rx: float, ry: float, angle := 0.0, seg := 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var rot := Vector2(cos(angle), sin(angle))
	for i in seg:
		var t := TAU * i / seg
		var p := Vector2(cos(t) * rx, sin(t) * ry)
		pts.append(c + Vector2(p.x * rot.x - p.y * rot.y, p.x * rot.y + p.y * rot.x))
	return pts

static func closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out

# ============================================================== drawing ===

## Fills [pts] with codex paper, tinted by [tint] (white = plain stucco).
static func draw_paper(ci: CanvasItem, pts: PackedVector2Array, tint := Color.WHITE) -> void:
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append(p / 512.0)
	ci.draw_colored_polygon(pts, tint, uvs, paper())

## An ink outline along a closed shape.
static func draw_ink(ci: CanvasItem, pts: PackedVector2Array, color := INK, width := 4.0) -> void:
	ci.draw_polyline(closed(pts), color, width, true)

## A red rule dividing two registers, drawn freehand.
static func draw_rule(ci: CanvasItem, a: Vector2, b: Vector2, color := CINNABAR, width := 3.0, seed := 0) -> void:
	var pts := PackedVector2Array()
	var steps := maxi(int(a.distance_to(b) / 20.0), 2)
	var n := (b - a).normalized().orthogonal()
	for i in steps + 1:
		var t := float(i) / steps
		pts.append(a.lerp(b, t) + n * _waver(t * 3.0, seed, 0.8))
	ci.draw_polyline(pts, color, width, true)

## The k'in glyph — the Maya sign for sun and day: a four-petalled flower in a
## round cartouche. [lit] 0..1 dims the petals.
static func draw_kin(ci: CanvasItem, c: Vector2, r: float, lit := 1.0, ink_w := 3.0, paper_fill := true) -> void:
	if r < 2.0: # opening from nothing: too small for a polygon, an engine error
		return
	var disc := ellipse(c, r, r, 0.0, 40)
	if paper_fill:
		draw_paper(ci, disc)
	else:
		ci.draw_colored_polygon(disc, STUCCO)
	var petal := OCHRE.lerp(Color("#5A4632"), 1.0 - lit)
	for k in 4:
		var a := PI / 4.0 + k * PI / 2.0
		var pc := c + Vector2(cos(a), sin(a)) * r * 0.38
		var e := ellipse(pc, r * 0.36, r * 0.22, a, 18)
		ci.draw_colored_polygon(e, petal)
		ci.draw_polyline(closed(e), INK, maxf(ink_w - 1.0, 1.5), true)
	var hub := ellipse(c, r * 0.17, r * 0.17, 0.0, 16)
	ci.draw_colored_polygon(hub, OCHRE_LIGHT.lerp(petal, 0.4))
	ci.draw_polyline(closed(hub), INK, maxf(ink_w - 1.0, 1.5), true)
	ci.draw_polyline(closed(disc), INK, ink_w, true)

## A Maya bar-and-dot numeral (base 20, highest place on top), its top-left at
## [origin], each place [u]*4 wide. Returns the drawn height.
static func draw_maya_number(ci: CanvasItem, origin: Vector2, n: int, u := 8.0, color := INK) -> float:
	var places: Array[int] = []
	var v := absi(n)
	if v == 0:
		places.append(0)
	while v > 0:
		places.push_front(v % 20)
		v /= 20
	var y := origin.y
	for i in places.size():
		y += _maya_digit(ci, Vector2(origin.x, y), places[i], u, color)
		if i < places.size() - 1:
			y += u * 1.1 # gap between places
	return y - origin.y

## Height of [n] written as a Maya numeral at unit [u].
static func maya_height(n: int, u := 8.0) -> float:
	var h := 0.0
	var v := absi(n)
	var first := true
	if v == 0:
		return u * 2.0
	while v > 0:
		var d := v % 20
		var dh := u * 2.0 if d == 0 else (u * 1.1 if d % 5 > 0 else 0.0) + (d / 5) * u * 1.05
		h += dh + (0.0 if first else u * 1.1)
		first = false
		v /= 20
	return h

static func _maya_digit(ci: CanvasItem, at: Vector2, d: int, u: float, color: Color) -> float:
	var w := u * 4.0
	if d == 0:
		# The shell, the Maya zero.
		var sh := ellipse(at + Vector2(w / 2.0, u), w / 2.0, u * 0.9, 0.0, 22)
		ci.draw_polyline(closed(sh), color, maxf(u * 0.28, 1.5), true)
		ci.draw_line(at + Vector2(w * 0.25, u * 0.7), at + Vector2(w * 0.75, u * 0.7), color, maxf(u * 0.22, 1.2), true)
		ci.draw_line(at + Vector2(w * 0.3, u * 1.3), at + Vector2(w * 0.7, u * 1.3), color, maxf(u * 0.22, 1.2), true)
		return u * 2.0
	var y := 0.0
	var dots := d % 5
	if dots > 0:
		var gap := w / 4.0
		var x0 := at.x + w / 2.0 - gap * (dots - 1) / 2.0
		for i in dots:
			ci.draw_circle(Vector2(x0 + gap * i, at.y + y + u * 0.45), u * 0.42, color, true, -1.0, true)
		y += u * 1.1
	for b in d / 5:
		var top := at.y + y + u * 0.1
		var h := u * 0.7
		ci.draw_rect(Rect2(at.x + h / 2.0, top, w - h, h), color)
		ci.draw_circle(Vector2(at.x + h / 2.0, top + h / 2.0), h / 2.0, color, true, -1.0, true)
		ci.draw_circle(Vector2(at.x + w - h / 2.0, top + h / 2.0), h / 2.0, color, true, -1.0, true)
		y += u * 1.05
	return y

# ================================================================ page ===

## A codex page: stucco paper with a hand-cut edge and a double cinnabar frame.
## It opens like the codex's screenfold — three leaves unfolding from the middle.
class Page:
	extends Control
	var seed := 7
	var unfold := 1.0

	func _init() -> void:
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP # pages swallow taps

	## Unfolds the page, then lets its contents ink in.
	func open() -> void:
		unfold = 0.0
		queue_redraw()
		for c in get_children():
			if c is CanvasItem:
				c.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_method(_set_unfold, 0.0, 1.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var fade := tw.chain().set_parallel()
		for c in get_children():
			if c is CanvasItem:
				fade.tween_property(c, "modulate:a", 1.0, 0.18)

	func _set_unfold(v: float) -> void:
		unfold = v
		queue_redraw()

	func _draw() -> void:
		var e := maxf(unfold, 0.001)
		draw_set_transform(Vector2(size.x * (1.0 - e) / 2.0, 0.0), 0.0, Vector2(e, 1.0))
		var r := Rect2(Vector2.ZERO, size)
		var edge := UiKit.torn(r, seed)
		var shadow := PackedVector2Array()
		for p in edge:
			shadow.append(p + Vector2(0, 10))
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
		UiKit.draw_paper(self, edge)
		# Screenfold leaves: the creases show, and fade as the page lies flat.
		var crease := 1.0 - e
		for k in [1, 2]:
			var x: float = size.x * k / 3.0
			draw_line(Vector2(x, 4), Vector2(x, size.y - 4), Color(UiKit.STUCCO_SHADE, 0.35 + 0.5 * crease), 2.0)
		draw_rect(Rect2(size.x / 3.0, 0, size.x / 3.0, size.y), Color(0, 0, 0, 0.22 * crease))
		UiKit.draw_ink(self, UiKit.torn(r.grow(-16), seed + 1, 0.8), UiKit.CINNABAR, 4.0)
		UiKit.draw_ink(self, UiKit.torn(r.grow(-25), seed + 2, 0.6), UiKit.CINNABAR, 1.6)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ============================================================== button ===

## A glyph-block button. It stands on its own ink edge and stamps down into it
## when pressed. PRIMARY is cinnabar with stucco lettering; SECONDARY is paper.
class GlyphButton:
	extends Control
	signal pressed

	enum Kind { PRIMARY, SECONDARY }

	## What this button is called in our analytics (never translated).
	var id := ""

	## English or already translated: shown through tr() either way.
	var text := "":
		set(v):
			text = v
			if _label:
				_label.text = tr(v)
				_layout()
	var kind := Kind.PRIMARY
	var font_size := 34
	## This button plays an ad: a little screen with a play mark says so, beside
	## words that say so too.
	var plays_ad := false
	const AD_MARK := 58.0 ## the room the screen takes at the left
	var _down := false
	var _label: Label
	const DEPTH := 8.0

	func _init(t := "", k := Kind.PRIMARY) -> void:
		text = t
		kind = k
		custom_minimum_size = Vector2(72, 56)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _ready() -> void:
		var color := UiKit.IVORY if kind == Kind.PRIMARY else UiKit.INK
		_label = UiKit.label(tr(text), UiKit.display_font(), font_size, color)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_label)
		resized.connect(_layout)
		_set_shadow()
		_layout()

	func _set_shadow() -> void:
		_label.label_settings.shadow_color = Color("#A62A28") if kind == Kind.PRIMARY else Color.TRANSPARENT
		_label.label_settings.shadow_offset = Vector2(0, 3)

	## Switches primary/secondary in place (tabs), without rebuilding.
	func set_kind(k: Kind) -> void:
		if k == kind:
			return
		kind = k
		if _label:
			# The colour lives in the label's settings (which beat theme colours).
			_label.label_settings.font_color = UiKit.IVORY if kind == Kind.PRIMARY else UiKit.INK
			_set_shadow()
		queue_redraw()

	func _layout() -> void:
		var left := AD_MARK if plays_ad else 0.0
		_label.position = Vector2(left, (DEPTH - 2.0 if _down else 0.0) - 2.0)
		# Translations run longer than the English the button was sized for:
		# shrink the text (not the button) until it fits inside the cartouche.
		_label.label_settings.font_size = font_size
		_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		UiKit.fit(_label, size.x - left - (34.0 if plays_ad else 26.0), 14)
		if plays_ad and _label.label_settings.font_size < 19 and size.y >= 66.0:
			# "Watch ad:" on one line and what it's for on the next, at a size you can read.
			_label.label_settings.font_size = 19
			_label.label_settings.line_spacing = -5.0
			_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_label.size = Vector2(size.x - left - (12.0 if plays_ad else 0.0), size.y - DEPTH)

	func _draw() -> void:
		_draw_face()
		if plays_ad:
			_draw_screen()

	func _draw_screen() -> void:
		var color := UiKit.IVORY if kind == Kind.PRIMARY else UiKit.INK
		var c := Vector2(42, (size.y - DEPTH) / 2.0 + (DEPTH - 2.0 if _down else 0.0))
		var frame := StyleBoxFlat.new()
		frame.bg_color = Color.TRANSPARENT
		frame.border_color = color
		frame.set_border_width_all(3)
		frame.set_corner_radius_all(6)
		draw_style_box(frame, Rect2(c - Vector2(20, 15), Vector2(40, 30)))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -7), c + Vector2(8, 0), c + Vector2(-5, 7)]), color)

	func _draw_face() -> void:
		var h := size.y - DEPTH
		if kind == Kind.PRIMARY:
			var r := Rect2(0, DEPTH - 2.0 if _down else 0.0, size.x, h)
			UiKit.enamel(self, r, Color("#EA8656"), Color("#BF4440"), 2.0 if _down else DEPTH)
			if size.x >= 300 and not plays_ad and _label.get_minimum_size().x < size.x - 146:
				for side in [-1.0, 1.0]:
					var c := r.get_center() + Vector2(side * (size.x / 2.0 - 42.0), 0)
					for k in 2:
						var tip := c + Vector2(side * (8.0 - k * 13.0), 0)
						var points := PackedVector2Array([tip + Vector2(-side * 9, -12), tip, tip + Vector2(-side * 9, 12)])
						draw_polyline(points, Color(UiKit.IVORY, 0.95 - 0.45 * k), 5.0, true)
			return
		var seed := int(size.x) + kind * 13
		var base := UiKit.glyph_block(Rect2(Vector2(0, DEPTH), Vector2(size.x, h)), seed)
		draw_colored_polygon(base, UiKit.INK)
		var face_rect := Rect2(Vector2(0, DEPTH - 2.0 if _down else 0.0), Vector2(size.x, h))
		var face := UiKit.glyph_block(face_rect, seed)
		UiKit.draw_paper(self, face)
		UiKit.draw_ink(self, face, UiKit.INK, 5.0)
		var inner := UiKit.glyph_block(face_rect.grow(-10), seed + 5, 0.6)
		UiKit.draw_ink(self, inner, UiKit.CINNABAR, 2.0)
		# Affixes: the small dotted marks scribes set beside a main sign.
		var dot := UiKit.CINNABAR
		if face_rect.size.x < 260.0 or plays_ad: # no room beside the label on narrow buttons
			return
		for side in [-1.0, 1.0]:
			var x: float = face_rect.get_center().x + side * (face_rect.size.x / 2.0 - 26.0)
			for dy in [-9.0, 0.0, 9.0]:
				draw_circle(Vector2(x, face_rect.get_center().y + dy), 3.2, dot, true, -1.0, true)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch or event is InputEventMouseButton:
			if event.pressed:
				_set_down(true)
			else:
				var was := _down
				_set_down(false)
				if was and Rect2(Vector2.ZERO, size).has_point(event.position):
					UiKit.tapped(self, id)
					pressed.emit()
			accept_event()

	func _set_down(v: bool) -> void:
		if _down == v:
			return
		_down = v
		_layout()
		queue_redraw()

## Smooth vertical colour across a glyph silhouette. Shared by the controls
## on the live world, leaving the paper and ink inside pages intact.
static func enamel(ci: CanvasItem, r: Rect2, top: Color, bottom: Color, depth: float) -> void:
	var edge := glyph_block(r, 0, 0.0)
	var colors := PackedColorArray()
	for p in edge:
		colors.append(top.lerp(bottom, clampf((p.y - r.position.y) / r.size.y, 0.0, 1.0)))
	var base := glyph_block(Rect2(r.position + Vector2(0, depth), r.size), 0, 0.0)
	ci.draw_colored_polygon(base, bottom.darkened(0.42))
	draw_ink(ci, base, PLUM, 6.0)
	ci.draw_polygon(edge, colors)
	draw_ink(ci, edge, PLUM, 4.0)
	draw_ink(ci, glyph_block(r.grow(-5), 0, 0.0), Color(IVORY, 0.65), 2.5)

# ========================================================= icon button ===

## A small square glyph block with an inked sign: pause, settings, close, and
## the title menu's pages.
class GlyphIcon:
	extends Control
	signal pressed

	enum Icon { PAUSE, SETTINGS, CLOSE, RECORDS, DAILY, MARKET, GLYPHS, OFFERINGS, RANKS }

	var icon := Icon.PAUSE
	var badge := false: ## a cinnabar dot: something waits on that page
		set(v):
			badge = v
			queue_redraw()
	var _down := false
	const DEPTH := 6.0

	var pause_sheet: Texture2D

	func _init(i := Icon.PAUSE) -> void:
		icon = i
		custom_minimum_size = Vector2(84, 84)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _draw() -> void:
		var h := size.y - DEPTH
		var r := Rect2(Vector2(0, DEPTH - 1.0 if _down else 0.0), Vector2(size.x, h))
		if pause_sheet and not _down:
			HudArt.stamp(self, pause_sheet, HudArt.PAUSE, size * 0.5)
			return
		var tint := UiKit.IVORY
		match icon:
			Icon.DAILY, Icon.RANKS: tint = Color("#E1BB76")
			Icon.MARKET, Icon.GLYPHS: tint = Color("#72E4D8")
			Icon.OFFERINGS, Icon.RECORDS: tint = Color("#E5A47F")
		UiKit.enamel(self, r, UiKit.IVORY, tint, 1.0 if _down else DEPTH)
		var c := r.get_center()
		match icon:
			Icon.PAUSE:
				for dx in [-9.0, 9.0]:
					draw_rect(Rect2(c + Vector2(dx - 5, -13), Vector2(10, 26)), UiKit.INK)
			Icon.SETTINGS:
				# Three sliders, drawn as bars and dots — like Maya numerals.
				var knobs := [-8.0, 9.0, -2.0]
				for i in 3:
					var y := c.y - 12.0 + i * 12.0
					var kx: float = c.x + knobs[i]
					draw_line(Vector2(c.x - 18, y), Vector2(c.x + 18, y), UiKit.INK, 4.0, true)
					draw_circle(Vector2(kx, y), 5.5, UiKit.CINNABAR, true, -1.0, true)
					draw_arc(Vector2(kx, y), 5.5, 0.0, TAU, 16, UiKit.INK, 2.0, true)
			Icon.CLOSE:
				draw_line(c + Vector2(-12, -12), c + Vector2(12, 12), UiKit.INK, 6.0, true)
				draw_line(c + Vector2(12, -12), c + Vector2(-12, 12), UiKit.INK, 6.0, true)
			Icon.RECORDS:
				# A record of counts: a Maya numeral, dots over bars.
				UiKit.draw_maya_number(self, c + Vector2(-16, -14), 12, 8.0, UiKit.INK)
			Icon.DAILY:
				# Today's sun, half sunk below the horizon.
				var sc := c + Vector2(0, 6)
				var half := PackedVector2Array()
				for i in 11:
					var a := PI + PI * i / 10.0
					half.append(sc + Vector2(cos(a), sin(a)) * 11.0)
				draw_colored_polygon(half, UiKit.OCHRE)
				draw_arc(sc, 12.0, PI, TAU, 20, UiKit.INK, 3.5, true)
				for k in 5:
					var a := PI + PI * (k + 0.5) / 5.0
					var d := Vector2(cos(a), sin(a))
					draw_line(sc + d * 17.0, sc + d * 23.0, UiKit.INK, 3.0, true)
				draw_line(c + Vector2(-22, 7), c + Vector2(22, 7), UiKit.CINNABAR, 4.0, true)
			Icon.MARKET:
				# A cacao jar: the Maya market's currency, in a painted pot.
				var jar := PackedVector2Array([c + Vector2(-8, -16), c + Vector2(8, -16), c + Vector2(6, -11),
					c + Vector2(15, -2), c + Vector2(12, 12), c + Vector2(7, 16), c + Vector2(-7, 16),
					c + Vector2(-12, 12), c + Vector2(-15, -2), c + Vector2(-6, -11)])
				draw_colored_polygon(jar, UiKit.CINNABAR)
				draw_polyline(UiKit.closed(jar), UiKit.INK, 3.0, true)
				draw_line(c + Vector2(-14, 2), c + Vector2(14, 2), UiKit.STUCCO, 3.0, true)
			Icon.RANKS:
				# Three stepped bars, the tallest crowned with a sun.
				for k in 3:
					var hgt: float = [16.0, 26.0, 11.0][k]
					var bx := c.x - 18.0 + k * 13.0
					draw_rect(Rect2(bx, c.y + 14.0 - hgt, 10.0, hgt), UiKit.INK if k != 1 else UiKit.CINNABAR)
				draw_circle(Vector2(c.x - 0.0, c.y - 18.0), 5.0, UiKit.OCHRE, true, -1.0, true)
				draw_arc(Vector2(c.x - 0.0, c.y - 18.0), 5.0, 0.0, TAU, 14, UiKit.INK, 2.0, true)
			Icon.OFFERINGS:
				# An offering bowl with three curls of copal smoke rising.
				var bowl := PackedVector2Array()
				for i in 13:
					var a := PI * i / 12.0
					bowl.append(c + Vector2(cos(a) * 18.0, 4.0 + sin(a) * 12.0))
				draw_colored_polygon(bowl, UiKit.CINNABAR)
				draw_polyline(UiKit.closed(bowl), UiKit.INK, 3.0, true)
				for k in 3:
					var x := (k - 1) * 9.0
					var smoke := PackedVector2Array()
					for j in 7:
						var t := j / 6.0
						smoke.append(c + Vector2(x + sin(t * TAU + k) * 3.0, 0.0 - t * 18.0))
					draw_polyline(smoke, UiKit.INK, 2.5, true)
			Icon.GLYPHS:
				# Four small glyph blocks: the collection.
				for gx in [-1.0, 1.0]:
					for gy in [-1.0, 1.0]:
						var b := UiKit.glyph_block(Rect2(c + Vector2(gx * 10.0 - 8.0, gy * 10.0 - 8.0), Vector2(16, 16)), 3, 0.0)
						draw_colored_polygon(b, UiKit.OCHRE if gx * gy > 0.0 else UiKit.STUCCO)
						draw_polyline(UiKit.closed(b), UiKit.INK, 2.5, true)

		if badge:
			var bc := Vector2(r.end.x - 10, r.position.y + 10)
			draw_circle(bc, 11.0, UiKit.INK, true, -1.0, true)
			draw_circle(bc, 8.5, Color("#CD4353"), true, -1.0, true)
			draw_circle(bc + Vector2(-2, -3), 2.5, UiKit.IVORY, true, -1.0, true)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch or event is InputEventMouseButton:
			# A tap arrives as a touch and again as an emulated click: act once, or
			# closing one page would also close the page under it.
			var was := _down
			_down = event.pressed
			queue_redraw()
			if was and not event.pressed and Rect2(Vector2.ZERO, size).has_point(event.position):
				UiKit.tapped(self, str(Icon.keys()[icon]).to_lower())
				pressed.emit()
			accept_event()

# =============================================================== signs ===

## A glyph's sign, composed from its seed the way scribes built glyphs: one
## main sign, with dot-and-bar affixes and a crest. Every glyph gets its own.
static func draw_sign(ci: CanvasItem, rect: Rect2, seed: int, ink: Color, fill: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 13
	var c := rect.get_center() + Vector2(4, 4)
	var r := minf(rect.size.x, rect.size.y) * 0.3
	var w := maxf(r * 0.12, 2.0)
	match seed % 7:
		0: # k'in flower
			for k in 4:
				var a := PI / 4.0 + k * PI / 2.0
				var e := ellipse(c + Vector2(cos(a), sin(a)) * r * 0.42, r * 0.38, r * 0.22, a, 14)
				ci.draw_colored_polygon(e, fill)
				ci.draw_polyline(closed(e), ink, w, true)
			ci.draw_circle(c, r * 0.18, ink, true, -1.0, true)
		1: # an eye
			var eye := ellipse(c, r, r * 0.5, 0.0, 22)
			ci.draw_colored_polygon(eye, fill)
			ci.draw_polyline(closed(eye), ink, w, true)
			ci.draw_circle(c, r * 0.28, ink, true, -1.0, true)
		2: # a spiral
			var sp := PackedVector2Array()
			for i in 40:
				var t := i / 39.0
				var a := t * TAU * 2.2
				sp.append(c + Vector2(cos(a), sin(a)) * r * (0.12 + 0.88 * t))
			ci.draw_polyline(sp, ink, w * 1.3, true)
			ci.draw_circle(c, r * 0.16, fill, true, -1.0, true)
		3: # a step-fret
			var steps := PackedVector2Array([
				c + Vector2(-r, r * 0.6), c + Vector2(-r * 0.4, r * 0.6), c + Vector2(-r * 0.4, 0), c + Vector2(r * 0.2, 0),
				c + Vector2(r * 0.2, -r * 0.6), c + Vector2(r, -r * 0.6), c + Vector2(r, r * 0.6), c + Vector2(r * 0.55, r * 0.6),
				c + Vector2(r * 0.55, r * 0.15)])
			ci.draw_polyline(steps, ink, w * 1.3, true)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.3, r * 0.15), Vector2(r * 0.4, r * 0.4)), fill)
		4: # jaguar rosettes
			for k in rng.randi_range(3, 5):
				var p := c + Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.7)) * r
				ci.draw_circle(p, r * 0.3, fill, true, -1.0, true)
				ci.draw_arc(p, r * 0.3, 0.0, TAU, 16, ink, w, true)
				ci.draw_circle(p, r * 0.09, ink, true, -1.0, true)
		5: # water
			for k in 3:
				var wave := PackedVector2Array()
				for i in 13:
					var t := i / 12.0
					wave.append(c + Vector2((t - 0.5) * 2.0 * r, (k - 1) * r * 0.55 + sin(t * TAU * 1.5 + k) * r * 0.18))
				ci.draw_polyline(wave, ink if k != 1 else fill.darkened(0.2), w * 1.2, true)
		_: # maize
			for k in 3:
				var a := -PI / 2.0 + (k - 1) * 0.55
				var leaf := ellipse(c + Vector2(cos(a), sin(a)) * r * 0.5, r * 0.55, r * 0.2, a, 14)
				ci.draw_colored_polygon(leaf, fill)
				ci.draw_polyline(closed(leaf), ink, w, true)
			ci.draw_circle(c + Vector2(0, r * 0.45), r * 0.22, ink, true, -1.0, true)
	# Affixes: a column of dots or a bar to the left, a crest on top.
	var left := rect.position + Vector2(rect.size.x * 0.17, rect.size.y * 0.3)
	if rng.randf() < 0.5:
		for i in rng.randi_range(1, 3):
			ci.draw_circle(left + Vector2(0, i * r * 0.42), r * 0.1, ink, true, -1.0, true)
	else:
		ci.draw_rect(Rect2(left + Vector2(-r * 0.08, 0), Vector2(r * 0.16, r * 0.9)), ink)
	for i in rng.randi_range(2, 4):
		var x := c.x - r * 0.45 + i * r * 0.3
		ci.draw_line(Vector2(x, rect.position.y + rect.size.y * 0.16), Vector2(x, rect.position.y + rect.size.y * 0.24), ink, w, true)

## A glyph in the collection: a paper glyph block with its sign — inked in
## gold once earned, faint until then, with a cinnabar dot while it waits to
## be claimed.
class GlyphTile:
	extends Control
	signal chosen
	var index := 0
	var state := "" ## "", "earned", "claimed"
	var selected := false:
		set(v):
			selected = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(100, 100)
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var b := UiKit.glyph_block(r.grow(-4), index + 101)
		var known := state != ""
		UiKit.draw_paper(self, b, Color(1.0, 0.94, 0.8) if known else Color(0.86, 0.82, 0.76))
		UiKit.draw_ink(self, b, UiKit.CINNABAR if selected else (UiKit.INK if known else Color(UiKit.INK, 0.45)), 5.0 if selected else 3.5)
		var ink := UiKit.INK if known else Color(UiKit.INK, 0.28)
		var fill := UiKit.OCHRE if known else Color(UiKit.STUCCO_SHADE, 0.6)
		UiKit.draw_sign(self, r.grow(-10), index, ink, fill)
		if state == "earned":
			var bc := Vector2(size.x - 12, 12)
			draw_circle(bc, 11.0, UiKit.INK, true, -1.0, true)
			draw_circle(bc, 8.5, Color("#CD4353"), true, -1.0, true)
			draw_circle(bc + Vector2(-2, -3), 2.5, UiKit.IVORY, true, -1.0, true)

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

## One day of the offering cycle: the day in Maya numerals and its gift.
class OfferingDay:
	extends Control
	var day := 1
	var reward := 25
	var state := "later" ## "taken", "today", "later"
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(110, 150)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _process(delta: float) -> void:
		if state == "today":
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2(0, 0), Vector2(size.x, size.x))
		var b := UiKit.glyph_block(r.grow(-4), day * 17)
		var tint := Color(1.0, 0.92, 0.72) if state == "taken" else (Color.WHITE if state == "today" else Color(0.88, 0.84, 0.78))
		UiKit.draw_paper(self, b, tint)
		var edge := UiKit.INK
		if state == "today":
			edge = UiKit.CINNABAR.lerp(UiKit.INK, 0.5 + 0.5 * sin(_t * 4.0))
		UiKit.draw_ink(self, b, edge, 5.0 if state == "today" else 3.5)
		if state == "taken":
			UiKit.draw_kin(self, r.get_center(), r.size.x * 0.28, 1.0, 2.5, false)
		else:
			var u := 7.0
			var h := UiKit.maya_height(day, u)
			UiKit.draw_maya_number(self, Vector2(r.get_center().x - u * 2.0, r.get_center().y - h / 2.0), day, u,
				UiKit.INK if state == "today" else Color(UiKit.INK, 0.5))
		var font := UiKit.text_font(900)
		var txt := "+%d" % reward
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_string(font, Vector2((size.x - tw) / 2.0, size.y - 8), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24,
			UiKit.CINNABAR if state == "today" else UiKit.INK)

# ============================================================ text field ===

## A line of text on paper: a LineEdit dressed as an inked cartouche.
static func text_field(text: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.max_length = 28
	e.add_theme_font_override("font", text_font(900))
	e.add_theme_font_size_override("font_size", 32)
	e.add_theme_color_override("font_color", INK)
	e.add_theme_color_override("caret_color", CINNABAR)
	e.add_theme_color_override("selection_color", Color(OCHRE, 0.5))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.55)
	sb.border_color = INK
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	e.add_theme_stylebox_override("normal", sb)
	var focus := sb.duplicate() as StyleBoxFlat
	focus.border_color = CINNABAR
	e.add_theme_stylebox_override("focus", focus)
	return e

# ============================================================== swatch ===

## A Market item on paper: a garb shown as a tiny explorer in its colours, or
## a hue as the glowing stone. Marked when it's the one you wear.
class Swatch:
	extends Control
	signal chosen
	var kind := "garb" ## "garb" | "hue"
	var item := {}
	var owned := false
	var worn := false
	var selected := false:
		set(v):
			selected = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, Vector2(size.x, size.x))
		var b := UiKit.glyph_block(r.grow(-4), int(size.x) + item.get("cost", 0))
		UiKit.draw_paper(self, b, Color.WHITE if owned else Color(0.9, 0.86, 0.8))
		UiKit.draw_ink(self, b, UiKit.CINNABAR if selected else UiKit.INK, 5.0 if selected else 3.5)
		var c := r.get_center()
		var u := r.size.x / 10.0
		if kind == "garb":
			var p: Dictionary = item.palette
			var shirt: Color = p.get("shirt", Color("#2F6B5A"))
			var scarf: Color = p.get("scarf", Color("#B8322A"))
			var trousers: Color = p.get("trousers", Color("#C9B68E"))
			var hat: Color = p.get("hat", Color("#8A5A34"))
			var band: Color = p.get("band", Color("#3FA7B5"))
			# legs, body, scarf, head, hat — a little standing figure
			for lx in [-0.7, 0.3]:
				draw_rect(Rect2(c + Vector2(lx * u, 0.9 * u), Vector2(0.8 * u, 2.3 * u)), trousers)
			draw_rect(Rect2(c + Vector2(-1.5 * u, -1.6 * u), Vector2(3.0 * u, 2.7 * u)), shirt)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-1.2 * u, -1.6 * u), c + Vector2(1.2 * u, -1.6 * u), c + Vector2(0.2 * u, -0.2 * u)]), scarf)
			draw_circle(c + Vector2(0, -2.3 * u), 0.75 * u, Color("#C98B62"), true, -1.0, true)
			draw_rect(Rect2(c + Vector2(-1.6 * u, -3.0 * u), Vector2(3.2 * u, 0.35 * u)), hat)
			draw_rect(Rect2(c + Vector2(-0.8 * u, -3.7 * u), Vector2(1.6 * u, 0.75 * u)), hat)
			draw_rect(Rect2(c + Vector2(-0.8 * u, -3.15 * u), Vector2(1.6 * u, 0.2 * u)), band)
		else:
			var light: Color = item.light
			for k in 4:
				draw_circle(c, (3.6 - k * 0.6) * u, Color(light, 0.12 + k * 0.08), true, -1.0, true)
			var gem := UiKit.ellipse(c, 1.5 * u, 1.9 * u, 0.0, 6)
			draw_colored_polygon(gem, item.gem)
			draw_polyline(UiKit.closed(gem), UiKit.INK, 3.0, true)
			draw_line(c + Vector2(-0.6 * u, -0.9 * u), c + Vector2(0.2 * u, -1.4 * u), Color(1, 1, 1, 0.8), 2.5, true)
		if worn:
			UiKit.draw_kin(self, Vector2(r.end.x - 20, 20), 14.0, 1.0, 2.0, false)
		var font := UiKit.text_font(900)
		var t := tr(str(item.title))
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_string(font, Vector2((size.x - tw) / 2.0, r.end.y + 26), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiKit.INK)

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

## A charm's tier marks: three small glyph blocks, gold when bought.
class TierMarks:
	extends Control
	var tier := 0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	func _draw() -> void:
		for i in 3:
			var r := Rect2(Vector2(i * 40.0, 0), Vector2(32, 32))
			var b := UiKit.glyph_block(r, 90 + i, 0.4)
			if i < tier:
				draw_colored_polygon(b, UiKit.OCHRE)
				UiKit.draw_kin(self, r.get_center(), 9.0, 1.0, 1.5, false)
			else:
				UiKit.draw_paper(self, b, Color(0.88, 0.84, 0.78))
			UiKit.draw_ink(self, b, UiKit.INK, 2.5)

## The ring that counts down an offer: a cinnabar arc that empties.
class Countdown:
	extends Control
	var seconds := 5.0
	var left := 5.0
	signal expired
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		if left <= 0.0:
			return
		left = maxf(left - delta, 0.0)
		queue_redraw()
		if left <= 0.0:
			expired.emit()
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 6.0
		draw_arc(c, r, 0.0, TAU, 48, Color(UiKit.INK, 0.2), 8.0, true)
		draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * left / seconds, 48, UiKit.CINNABAR, 8.0, true)
		var font := UiKit.display_font()
		var t := str(ceili(left))
		var ts := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40)
		draw_string(font, c + Vector2(-ts.x / 2.0, 14), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, UiKit.INK)

# ============================================================ wordmark ===

## The title opens from the k'in glyph carried over from the splash.
class Wordmark:
	extends Control
	## How the sun glyph appears: grown in with the wings, held back (the
	## launch splash is carrying it here), or already in place.
	enum Sun { GROW, HIDDEN, PLACED }
	var sun := Sun.GROW
	var _subtitle: Label
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(640, 300)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _ready() -> void:
		_subtitle = UiKit.label(tr("MAYA TEMPLE RUNNER"), UiKit.display_font(), 28, UiKit.GOLD, 10, UiKit.PLUM)
		_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_subtitle)
		UiKit.fit(_subtitle, 566.0, 16)
		_subtitle.size = Vector2(600, 60)
		_subtitle.position = Vector2(20, 220)
		_subtitle.modulate.a = 0.0

	func replay() -> void:
		_t = 0.0
		_subtitle.modulate.a = 0.0

	func _process(delta: float) -> void:
		if sun == Sun.HIDDEN:
			_subtitle.modulate.a = 0.0
			# Held rolled up until the launch splash lands.
			_t = 0.0
			queue_redraw()
			return
		if _t < 1.0:
			_t = minf(_t + delta / 0.9, 1.0)
			queue_redraw()

	func _draw() -> void:
		if sun == Sun.HIDDEN:
			return
		var font := UiKit.display_font()
		var c := Vector2(320, 96)
		var s := 1.0 if sun == Sun.PLACED else smoothstep(0.0, 0.48, _t)
		# Stepped jade wings unfold behind the sun.
		var spread := smoothstep(0.05, 0.55, _t)
		if spread > 0.01:
			for side in [-1.0, 1.0]:
				for j in 3:
					var y := 74.0 + j * 18.0
					var end := (153.0 - j * 27.0) * spread
					var a := Vector2(320 + side * 38, y)
					var b := a + Vector2(side * end, 0)
					draw_line(a, b, UiKit.PLUM, 20, true)
					draw_line(a, b - Vector2(side * 4, 0), UiKit.JADE if j != 1 else UiKit.GOLD, 11, true)
		if s > 0.0:
			var r := 58.0 * s
			draw_circle(c, r + 6, UiKit.PLUM, true, -1.0, true)
			for k in 20:
				var d := Vector2.from_angle(TAU * k / 20.0)
				draw_line(c + d * (r + 4), c + d * (r + 22), UiKit.PLUM, 10.0, true)
				draw_line(c + d * (r + 7), c + d * (r + 19), UiKit.GOLD, 5.0, true)
			UiKit.draw_kin(self, c, r, 1.0, 4.0, false)
		var reveal := smoothstep(0.12, 0.55, _t)
		if reveal <= 0.0:
			return
		var text := "SUNSTONE"
		var fs := 88
		while font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 604:
			fs -= 1
		var pos := Vector2(0, 209 + 24 * (1.0 - reveal))
		draw_string_outline(font, pos + Vector2(0, 8), text, HORIZONTAL_ALIGNMENT_CENTER, 640, fs, 22, Color(UiKit.PLUM, reveal))
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 640, fs, 18, Color(UiKit.PLUM, reveal))
		draw_string(font, pos + Vector2(0, 6), text, HORIZONTAL_ALIGNMENT_CENTER, 640, fs, Color("#EE6928", reveal))
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, 640, fs, Color("#FFDA55", reveal))
		draw_string(font, pos - Vector2(0, 3), text, HORIZONTAL_ALIGNMENT_CENTER, 640, fs, Color(UiKit.IVORY, reveal))
		_subtitle.position.y = pos.y + 11.0
		_subtitle.modulate.a = reveal

# ============================================================ sun meter ===

## Reuse the same vector artwork at twice its logical size. Render it once
## during launch so score flights and the HUD do not tessellate the glyphs
## and submit dozens of circles, strokes and polygons every frame.
class HudArt extends Node2D:
	const DAWN := Rect2(0, 0, 40, 40)
	const DOT := Rect2(40, 0, 20, 20)
	const SPARK := Rect2(60, 0, 40, 40)
	const METER := Rect2(0, 40, 80, 80)
	const DIM := Rect2(80, 40, 80, 80)
	const DROP := Rect2(100, 0, 38, 38)
	const PAUSE := Rect2(160, 0, 96, 96)

	static func build(parent: Node) -> Texture2D:
		var sheet := SubViewport.new()
		sheet.disable_3d = true
		sheet.transparent_bg = true
		sheet.size = Vector2i(512, 240)
		sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
		sheet.gui_disable_input = true
		parent.add_child(sheet)
		var art := HudArt.new()
		art.scale = Vector2.ONE * 2.0
		art.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		sheet.add_child(art)
		var pause := GlyphIcon.new(GlyphIcon.Icon.PAUSE)
		pause.position = PAUSE.position + Vector2(6, 6)
		art.add_child(pause)
		var drop := DropGlyph.new(34)
		drop.position = DROP.position + Vector2(2, 2)
		art.add_child(drop)
		return sheet.get_texture()

	static func stamp(ci: CanvasItem, sheet: Texture2D, region: Rect2, center: Vector2, factor := 1.0, tint := Color.WHITE) -> void:
		var extent := region.size * factor
		ci.draw_texture_rect_region(sheet, Rect2(center - extent * 0.5, extent),
				Rect2(region.position * 2.0, region.size * 2.0), tint)

	func _draw() -> void:
		UiKit.draw_kin(self, DAWN.get_center(), 16.0, 1.0, 3.0, false)
		UiKit.draw_kin(self, METER.get_center(), 36.0, 1.0, 3.5)
		UiKit.draw_kin(self, DIM.get_center(), 36.0, 0.15, 3.5)
		draw_circle(DOT.get_center(), 9, Color.WHITE, true, -1, true)
		var c := SPARK.get_center()
		draw_circle(c, 16, Color(Color.ORANGE, 0.22))
		draw_circle(c, 10, UiKit.GOLD)
		draw_line(c - Vector2.UP * 10, c + Vector2.UP * 10, UiKit.IVORY, 3.0, true)
		draw_line(c - Vector2.RIGHT * 10, c + Vector2.RIGHT * 10, UiKit.IVORY, 3.0, true)
		draw_circle(c, 5, UiKit.IVORY)

## The HUD's centrepiece: the k'in sun glyph is the Sunstone's charge. Twenty
## count marks ring it and go dark as the light drains; at night, with the
## light failing, a jaguar's eyes open beneath it as the pack closes in.
class SunMeter:
	extends Control
	var sheet: Texture2D
	var light := 1.0
	var night := 0.0
	var gap := 24.0
	var cooldown := 0.0
	var cost := 0.0 ## light a flare needs: a cinnabar dot marks it on the ring
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(150, 190)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		var count := ceili(light * 20.0 - 0.001)
		var animated := light < 0.72 or gap < 14.0 or cooldown > 0.0
		if animated or _was_animated or count != _last_count:
			_last_count = count
			_was_animated = animated
			queue_redraw()

	var _last_count := -1
	var _was_animated := false

	func _draw() -> void:
		var c := Vector2(size.x / 2.0, 66)
		var r := 36.0
		draw_circle(c, 62, Color(UiKit.PLUM, 0.92), true, -1, true)
		draw_arc(c, 62, 0, TAU, 64, Color(UiKit.IVORY, 0.55), 2, true)
		if cooldown > 0.0:
			draw_arc(c, 62, -PI / 2, TAU * cooldown - PI / 2, 48, UiKit.JADE, 5, true)
		var lit := ceili(light * 20.0 - 0.001)
		var on := PackedVector2Array()
		var off := PackedVector2Array()
		for k in 20:
			var ang := TAU * k / 20.0 - PI / 2.0
			var d := Vector2(cos(ang), sin(ang))
			if k < lit:
				on.append(c + d * (r + 6))
				on.append(c + d * (r + 20))
			else:
				off.append(c + d * (r + 9))
				off.append(c + d * (r + 18))
		if not on.is_empty():
			draw_multiline(on, UiKit.GOLD if light >= cost else Color("#FF664A"), 7.0, true)
		if not off.is_empty():
			draw_multiline(off, Color("#615879"), 5.0, true)
		if cost > 0.0:
			# Below this mark a tap only fizzles.
			var ka := TAU * ceilf(cost * 20.0) / 20.0 - PI / 2.0
			var kd := Vector2(cos(ka), sin(ka))
			draw_circle(c + kd * (r + 28), 5.5, UiKit.INK, true, -1.0, true)
			draw_circle(c + kd * (r + 28), 3.5, UiKit.CINNABAR, true, -1.0, true)
		HudArt.stamp(self, sheet, HudArt.METER, c)
		var dim := clampf((1.0 - light * 1.4) / 0.85, 0.0, 1.0)
		if dim > 0.0:
			HudArt.stamp(self, sheet, HudArt.DIM, c, 1.0, Color(Color.WHITE, dim))
		if light < 0.35:
			# Failing: a cinnabar ring beats around the glyph.
			var beat := 0.5 + 0.5 * sin(_t * 9.0)
			draw_arc(c, r + 28, 0.0, TAU, 48, Color(UiKit.CINNABAR, 0.45 + 0.4 * beat), 4.0, true)
		var near := clampf((14.0 - gap) / 10.0, 0.0, 1.0)
		if near > 0.0:
			# Jaguar eyes: almond shapes, gold, with slit pupils.
			var ey := c.y + r + 54
			var open := near * (0.75 + 0.25 * sin(_t * 3.0))
			for side in [-1.0, 1.0]:
				var ec := Vector2(c.x + side * 22.0, ey)
				var eye := UiKit.ellipse(ec, 15.0, maxf(7.5 * open, 0.5), side * 0.25, 18)
				draw_colored_polygon(eye, Color(UiKit.OCHRE_LIGHT, near))
				draw_polyline(UiKit.closed(eye), Color(UiKit.INK, near), 3.0, true)
				draw_line(ec + Vector2(0, -6 * open), ec + Vector2(0, 6 * open), Color(UiKit.INK, near), 3.5, true)

# ============================================================== glyphs ===

## A sun-drop as a small glyph: a gold k'in sun with no paper behind it.
class DropGlyph:
	extends Control
	func _init(px := 36.0) -> void:
		custom_minimum_size = Vector2(px, px)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		var r := size.x / 2.0 - 1.5
		draw_circle(c, r, UiKit.OCHRE, true, -1.0, true)
		for k in 4:
			var a := PI / 4.0 + k * PI / 2.0
			draw_colored_polygon(UiKit.ellipse(c + Vector2(cos(a), sin(a)) * r * 0.4, r * 0.33, r * 0.2, a, 12), UiKit.OCHRE_LIGHT)
		draw_arc(c, r, 0.0, TAU, 28, UiKit.INK, 3.0, true)

## The balance and best score over the live title scene.
class ScoreChip:
	extends Control
	var text := ""
	var maya := -1
	var balance := false
	var _label: Label

	func _init(is_balance := false) -> void:
		balance = is_balance
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		_label = UiKit.label("", UiKit.text_font(900), 28, UiKit.IVORY)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_label)
		resized.connect(func(): set_text(text, maya))
		set_text(text, maya)

	func set_text(t: String, m := -1) -> void:
		text = t
		maya = m
		if _label:
			var left := 52.0 if balance else 14.0
			var width := size.x - left - (54.0 if m >= 0 else 14.0)
			_label.text = t
			_label.label_settings.font_size = 28
			UiKit.fit(_label, width, 14)
			_label.position = Vector2(left, 0)
			_label.size = Vector2(width, size.y)
		queue_redraw()

	func _draw() -> void:
		var face := UiKit.glyph_block(Rect2(Vector2.ZERO, size), 0, 0.0)
		draw_colored_polygon(face, Color(UiKit.PLUM, 0.87))
		UiKit.draw_ink(self, face, Color(UiKit.GOLD, 0.7), 2.0)
		if maya >= 0:
			var unit := 4.0
			var h := UiKit.maya_height(maya, unit)
			UiKit.draw_maya_number(self, Vector2(size.x - 44, (size.y - h) / 2.0), maya, unit, UiKit.GOLD)

# =============================================================== toggle ===

## A labelled setting: a small glyph block that shows the sun when it's on and
## a red stroke through it when it's off. Tap anywhere on the row.
class Toggle:
	extends Control
	signal toggled(on: bool)
	var on := true
	var _text := ""

	func _init(t: String, value: bool) -> void:
		_text = t
		on = value
		custom_minimum_size = Vector2(440, 76)
		mouse_filter = Control.MOUSE_FILTER_STOP
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _ready() -> void:
		var l := UiKit.label(tr(_text), UiKit.text_font(900), 32, UiKit.INK)
		l.position = Vector2(4, 16)
		add_child(l)

	func _draw() -> void:
		var box := Rect2(Vector2(size.x - 66, 8), Vector2(60, 60))
		var face := UiKit.glyph_block(box, 77)
		UiKit.draw_paper(self, face, Color(1, 1, 1) if on else Color(0.88, 0.84, 0.78))
		UiKit.draw_ink(self, face, UiKit.INK, 3.5)
		if on:
			UiKit.draw_kin(self, box.get_center(), 19.0, 1.0, 2.5, false)
		else:
			draw_line(box.position + Vector2(14, box.size.y - 14), box.position + Vector2(box.size.x - 14, 14), UiKit.CINNABAR, 6.0, true)

	var _down := false

	func _gui_input(event: InputEvent) -> void:
		# A tap arrives as a touch and again as an emulated click: act once,
		# or every tap would flip the toggle and straight back.
		if event is InputEventScreenTouch or event is InputEventMouseButton:
			if event.pressed:
				_down = true
			elif _down:
				_down = false
				on = not on
				queue_redraw()
				toggled.emit(on)
			accept_event()

# ========================================================= danger flash ===

## A cinnabar wash from the screen edges — a stumble or a crash.
class DangerFlash:
	extends Control
	var strength := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func flash() -> void:
		strength = 1.0
		queue_redraw()

	func _process(delta: float) -> void:
		if strength > 0.0:
			strength = maxf(strength - delta * 1.8, 0.0)
			queue_redraw()

	func _draw() -> void:
		if strength <= 0.0:
			return
		var c := Color(UiKit.CINNABAR, 0.6 * strength)
		var clear := Color(UiKit.CINNABAR, 0.0)
		var w := size.x
		var h := size.y
		var e := 150.0
		for quad in [
			[Vector2(0, 0), Vector2(w, 0), Vector2(w - e, e), Vector2(e, e)],
			[Vector2(0, h), Vector2(e, h - e), Vector2(w - e, h - e), Vector2(w, h)],
			[Vector2(0, 0), Vector2(e, e), Vector2(e, h - e), Vector2(0, h)],
			[Vector2(w, 0), Vector2(w - e, e), Vector2(w - e, h - e), Vector2(w, h)],
		]:
			draw_polygon(PackedVector2Array(quad), PackedColorArray([c, c, clear, clear]) if quad[0].y == 0 and quad[1].y == 0 else PackedColorArray([c, clear, clear, c]))

# ========================================================== hint strip ===

## A codex strip naming the move: "Swipe up to jump", with an inked gesture —
## a brush chevron for swipes, ripples for a tap.
class HintStrip:
	extends Control
	## The gesture drawn beside the text: a direction (chevrons sweeping that
	## way), TAP (ink ripples), BOTH_WAYS (left and right), or NONE (the sun).
	const TAP := Vector2.ZERO
	const BOTH_WAYS := Vector2(2, 0)
	const NONE := Vector2(9, 9)
	var _dir := Vector2.UP
	var _t := 0.0
	var _life := 0.0
	var _label: Label

	func _init() -> void:
		custom_minimum_size = Vector2(540, 112)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		modulate.a = 0.0
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED

	func _ready() -> void:
		_label = UiKit.wrapped("", UiKit.text_font(900), 30, UiKit.INK, Vector2(116, 0), size.x - 134, size.y)
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_label)

	## [held]: stays until dismissed (a move being taught), not 2.4 s.
	func show_hint(text: String, dir: Vector2, held := false) -> void:
		_label.text = tr(text)
		_dir = dir
		_life = 1.0e9 if held else 2.4
		_t = 0.0

	## Fades out now — the player already did what it asked.
	func dismiss() -> void:
		_life = minf(_life, 0.3)

	func _process(delta: float) -> void:
		if _life > 0.0:
			_life -= delta
			_t += delta
			modulate.a = clampf(minf(_t / 0.15, _life / 0.3), 0.0, 1.0)
			queue_redraw()
		elif modulate.a > 0.0:
			modulate.a = 0.0

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var edge := UiKit.torn(r, 63, 1.6)
		var shadow := PackedVector2Array()
		for p in edge:
			shadow.append(p + Vector2(0, 7))
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.32))
		UiKit.draw_paper(self, edge)
		UiKit.draw_rule(self, Vector2(12, 9), Vector2(size.x - 12, 9), UiKit.CINNABAR, 3.0, 13)
		UiKit.draw_rule(self, Vector2(12, size.y - 9), Vector2(size.x - 12, size.y - 9), UiKit.CINNABAR, 3.0, 17)
		UiKit.draw_rule(self, Vector2(102, 18), Vector2(102, size.y - 18), UiKit.CINNABAR, 2.0, 19)
		var c := Vector2(54, size.y / 2.0)
		var travel := fmod(_t * 1.5, 1.0)
		if _dir == NONE:
			UiKit.draw_kin(self, c, 24.0, 1.0, 3.0)
			return
		if _dir == BOTH_WAYS:
			for side in [-1.0, 1.0]:
				var d := Vector2(side, 0.0)
				for k in 2:
					var p := fmod(travel + k * 0.5, 1.0)
					var tip := c + d * (6.0 + 22.0 * p)
					var col := Color(UiKit.INK if k == 0 else UiKit.CINNABAR, 1.0 - p * 0.7)
					draw_polyline(PackedVector2Array([tip - d * 9 + Vector2(0, 13), tip + d * 5, tip - d * 9 - Vector2(0, 13)]), col, 7.0, true)
			draw_circle(c, 6.0, UiKit.INK, true, -1.0, true)
			return
		if _dir == TAP:
			# A tap: ink ripples spreading from a fingertip dot.
			draw_circle(c, 9.0, UiKit.INK, true, -1.0, true)
			for k in 2:
				var p := fmod(travel + k * 0.5, 1.0)
				draw_arc(c, 12.0 + p * 26.0, 0.0, TAU, 32, Color(UiKit.INK, 1.0 - p), 4.0, true)
			return
		var d := _dir.normalized()
		var n := d.orthogonal()
		for k in 2:
			var p := fmod(travel + k * 0.5, 1.0)
			var tip := c + d * (-16.0 + 32.0 * p)
			var col := Color(UiKit.INK if k == 0 else UiKit.CINNABAR, 1.0 - p * 0.7)
			draw_polyline(PackedVector2Array([tip - d * 11 + n * 16, tip + d * 6, tip - d * 11 - n * 16]), col, 8.0, true)
