class_name Models
## Every 3D asset in the underworld, written into a [Mesher] at a transform.
## No imported models: shapes and pigments are tuned here. The colours are
## codex pigments (stucco, cinnabar, ochre, Maya blue) plus the stuff of each
## House of Xibalba. The shared shader gives them cool shadows and warm
## highlights, with ink outlines for shapes that need them.
##
## Convention: a transform's origin sits on the ground the thing stands on,
## +Y up, and the side that matters faces -Z (down the road, toward the
## runner's heading) unless a note says otherwise.

const STUCCO := Color("#EFE3C8")
const STUCCO_SHADE := Color("#DCCBA6")
const STONE := Color("#B9AC94")
const STONE_DARK := Color("#8C7F6C")
const STONE_LIGHT := Color("#D2C5A8")
const CINNABAR := Color("#B8322A")
const OCHRE := Color("#E3A82F")
const MAYA_BLUE := Color("#3FA7B5")
const JADE := Color("#3E8A6A")
const INKY := Color("#2A201A")
const LEAF := Color("#4C7A4F")
const LEAF_DARK := Color("#2E5236")
const LEAF_LIGHT := Color("#78A35A")
const BARK := Color("#6B4A33")
const MOSS := Color("#6F8A3E")
const BONE := Color("#E8DCC0")
const OBSIDIAN := Color("#221B2E")
const OBSIDIAN_SHINE := Color("#8FA7D8")
const ICE := Color("#C4E8EF")
const ICE_DEEP := Color("#78BBCB")
const SNOW := Color("#F2F4F0")
const AMETHYST := Color("#9A66B0")
const CAVE := Color("#5A4A63")
const CAVE_DARK := Color("#3E3346")
const DEAD_WOOD := Color("#857868")
const CHAR := Color("#3A2E2A")
const BASALT := Color("#45403F")
const LAVA := Color("#FF7A2A")
const EMBER := Color("#FFC45A")
const FLAME := Color("#FF9A3A")
const FLAME_CORE := Color("#FFE7A0")
const PIT := Color("#140C0A")
const GOLD := Color("#F4B732")

static func at(origin: Vector3, basis := Basis()) -> Transform3D:
	return Transform3D(basis, origin)

## A transform at local position [p] inside the frame [xf].
static func sub(xf: Transform3D, p: Vector3, basis := Basis()) -> Transform3D:
	return xf * Transform3D(basis, p)

static func _rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r

# ============================================================ the road ===

## A flat glyph painted on a road stone: the k'in sun as four petals round a
## dot. [c] is the centre on the surface, [r] the radius, [right]/[fwd] the
## stone's axes.
static func kin_decal(m: Mesher, c: Vector3, r: float, right: Vector3, fwd: Vector3, col: Color) -> void:
	var normal := right.cross(fwd).normalized()
	var up := normal * 0.012
	for k in 4:
		var a := PI / 4.0 + k * PI / 2.0
		var d := (right * cos(a) + fwd * sin(a))
		var n := (right * -sin(a) + fwd * cos(a))
		var p := c + d * r * 0.55 + up
		m.decal(p - d * r * 0.42, p + n * r * 0.25, p + d * r * 0.42, p - n * r * 0.25, col, false, normal)
	var q := r * 0.18
	m.decal(c + up - right * q, c + up + fwd * q, c + up + right * q, c + up - fwd * q, col, false, normal)
	# The cartouche ring round it.
	for k in 12:
		var a0 := TAU * k / 12.0
		var a1 := TAU * (k + 1) / 12.0
		var d0 := right * cos(a0) + fwd * sin(a0)
		var d1 := right * cos(a1) + fwd * sin(a1)
		m.decal(c + up + d0 * r * 1.05, c + up + d1 * r * 1.05, c + up + d1 * r * 1.22, c + up + d0 * r * 1.22, col, false, normal)

## A mark on a road stone, by House: [kind] is the House's "mark". [c] is the
## stone's centre on its top face, [right]/[fwd] its axes, [r] about half its
## size, [rng] for variety.
static func road_mark(m: Mesher, kind: String, c: Vector3, r: float, right: Vector3, fwd: Vector3, rng: RandomNumberGenerator) -> void:
	var up := Vector3(0, 0.012, 0)
	c += up
	match kind:
		"rosette":
			# A single woven rosette. Large facets keep their outline at speed.
			var tint := Color("#976249")
			for k in 6:
				var a := TAU * k / 6.0
				var d := (right * cos(a) + fwd * sin(a)) * r
				var n := (fwd * cos(a) - right * sin(a)) * r * 0.18
				var p := c + d * 0.41
				m.decal(p + d * 0.19, p + n, p - d * 0.19, p - n, tint)
			var x := right * r * 0.17
			var z := fwd * r * 0.17
			m.decal(c + x, c + z, c - x, c - z, tint)
		"crack", "lava":
			# A zig-zag crack across the stone; in the House of Fire it glows.
			var col := LAVA if kind == "lava" else INKY
			var p := c - right * r * 0.8 + fwd * rng.randf_range(-0.5, 0.5) * r
			var w := 0.035 if kind == "crack" else 0.06
			for k in 4:
				var q := p + right * r * 0.4 + fwd * rng.randf_range(-0.35, 0.35) * r
				var n := (q - p).cross(Vector3.UP).normalized() * w
				m.decal(p - n, q - n, q + n, p + n, col, kind == "lava")
				p = q
		"frost":
			# Frost: pale feathered patches.
			for i in rng.randi_range(2, 4):
				var o := right * rng.randf_range(-0.5, 0.5) * r + fwd * rng.randf_range(-0.5, 0.5) * r
				var rr := rng.randf_range(0.2, 0.45) * r
				var a := rng.randf() * TAU
				var d := right * cos(a) + fwd * sin(a)
				var n := right * -sin(a) + fwd * cos(a)
				m.decal(c + o - d * rr, c + o + n * rr * 0.5, c + o + d * rr, c + o - n * rr * 0.5, SNOW)
		"shard", "obsidian":
			# Three broad facets in the paving, away from the lane dividers.
			var col := Color("#976989") if kind == "shard" else CAVE
			for i in range(-1, 2):
				var p := c + right * r * 0.34 * i
				var d := (fwd + right * i * 0.22) * r * (0.54 if i == 0 else 0.32)
				var n := right * r * 0.13
				m.decal(p + d, p + n, p - d, p - n, col)
		_:
			kin_decal(m, c - up, r * 0.55, right, fwd, Color("#A65542"))

## A glyph block carved into a stone face: a square cartouche with a few dots
## and a bar, as raised thin slabs (no ink line — the carving IS ink).
static func carve(m: Mesher, xf: Transform3D, w: float, h: float, seed: int, col := INKY) -> void:
	# Local frame: the face is the XY plane at z = 0, outward is -Z, and the
	# cartouche hangs from y = 0 down to y = -h.
	var r := _rng(seed)
	m.box(sub(xf, Vector3(0, -h * 0.04, -0.01)), Vector3(w, h * 0.08, 0.02), col, false, false)
	m.box(sub(xf, Vector3(0, -h * 0.96, -0.01)), Vector3(w, h * 0.08, 0.02), col, false, false)
	m.box(sub(xf, Vector3(-w * 0.46, -h * 0.5, -0.01)), Vector3(w * 0.08, h, 0.02), col, false, false)
	m.box(sub(xf, Vector3(w * 0.46, -h * 0.5, -0.01)), Vector3(w * 0.08, h, 0.02), col, false, false)
	for i in r.randi_range(2, 4):
		m.box(sub(xf, Vector3(r.randf_range(-0.25, 0.25) * w, -r.randf_range(0.25, 0.65) * h, -0.012)), Vector3(w * 0.16, w * 0.16, 0.02), col, false, false)
	if r.randf() < 0.6:
		m.box(sub(xf, Vector3(0, -h * 0.8, -0.012)), Vector3(w * 0.6, h * 0.09, 0.02), CINNABAR, false, false)

# ============================================================== jungle ===

## A ceiba, the Maya world tree: a straight trunk, flared roots and canopy in
## flat layered tiers, like the trees painted in the codices.
static func ceiba(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var r := _rng(seed)
	var h := 4.2 * s
	m.prism(xf, 0.36 * s, 0.22 * s, h, 6, BARK)
	for i in 3:
		var a := TAU * i / 3.0 + r.randf()
		m.box(sub(xf, Vector3(sin(a) * 0.38 * s, 0.32 * s, cos(a) * 0.38 * s), Basis(Vector3.UP, a)), Vector3(0.16 * s, 0.64 * s, 0.7 * s), BARK.darkened(0.15))
	# The broad crown catches light at its upper edges. Side clusters break
	# up the silhouette without adding an outline pass to every leaf.
	var cols := [Color("#166858"), Color("#29976B"), Color("#8ABD51")]
	var tiers := [[0.0, 2.3], [0.7, 1.75], [1.3, 1.15]]
	for i in 3:
		var t: Array = tiers[i]
		var o := Vector3(r.randf_range(-0.3, 0.3), h + t[0] * s, r.randf_range(-0.3, 0.3))
		m.blob(sub(xf, o, Basis().scaled(Vector3(1.0, 0.42, 1.0))), t[1] * s, cols[i], 0.18, seed + i)
	for side in [-1.0, 1.0]:
		var branch := Vector3(side * 1.62 * s, h - r.randf_range(0.05, 0.58) * s, 0)
		m.blob(sub(xf, branch, Basis().scaled(Vector3(1.1, 0.65, 0.95))), 1.15 * s, cols[1], 0.19, seed + int(side), false, false)

## Curved trunks and folded fronds give the canopy a distinct silhouette.
## Build them into the existing scenery batches, with no per-leaf nodes.
static func palm(m: Mesher, xf: Transform3D, size: float, seed: int) -> void:
	var r := _rng(seed)
	var lean := Vector3(r.randf_range(-1.65, 1.65), 0, r.randf_range(-0.65, 0.65))
	var prev := xf.origin
	for k in range(1, 6):
		var u := k * 0.2
		var p := xf * ((lean * (u * (2.0 - u)) + Vector3.UP * u * 6.4) * size)
		var axis := p - prev
		var b := Basis(Quaternion(Vector3.UP, axis.normalized()))
		m.prism(at(prev, b), (0.34 - u * 0.14) * size, (0.29 - u * 0.14) * size,
				axis.length() + 0.06, 7, Color("#834433") if k % 2 else Color("#995433"), false, Color.TRANSPARENT, false)
		prev = p
	for i in 8:
		var a := TAU * i / 8.0 + seed % 7
		var reach := 3.2 if i % 2 else 2.6
		var lift := 0.6 if i % 2 else 1.55
		var dir := xf.basis * Vector3(sin(a), 0, cos(a))
		var across := dir.cross(Vector3.UP)
		var green := Color("#0A8C70") if i % 2 else Color("#66BD43")
		var last := prev
		var edge := Vector3.ZERO
		for j in range(1, 4):
			var u := j / 3.0
			var tip := prev + (dir * (u * reach) + Vector3.UP * (u * lift + 0.8 * sin(u * PI) - u * u * 1.6)) * size
			var rim := across * (sin(PI * u) * 0.54 * size)
			for side in [-1, 1]:
				var col := green if side < 0 else green.darkened(0.26)
				var p: Vector3 = last + edge * side - Vector3.UP * edge.length() * 0.51
				var q: Vector3 = tip + rim * side - Vector3.UP * rim.length() * 0.51
				var n := (tip - last).cross(across).normalized()
				if n.y < 0.0:
					n = -n
				# Show the golden tops from above and cooler undersides on the plaza.
				m.decal(last, tip, q, p, col, false, n)
				m.decal(last, tip, q, p, col.darkened(0.2), false, -n)
			last = tip
			edge = rim

## Scarlet heliconias growing out of the ferns. All petals are cut from a
## pair of folded faces. The stems and leaves stay outside the playable road.
static func heliconia(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	fern(m, xf, s, seed)
	for i in 3:
		var stem := sub(xf, Vector3((i - 1) * 0.32, 0, 0.16 * (i % 2)) * s, Basis(Vector3.BACK, (1 - i) * 0.28))
		var height := s * (1.25 if i == 1 else 0.93)
		m.prism(stem, 0.033 * s, 0.022 * s, height, 4, JADE, false, Color.TRANSPARENT, false)
		for j in 4:
			var side := -1.0 if j % 2 else 1.0
			var bud := sub(stem, Vector3.UP * (height - (3 - j) * s * 0.093), Basis(Vector3.BACK, side * (0.97 - j * 0.16)))
			m.prism(bud, 0.058 * s, 0.089 * s, 0.17 * s, 4, Color("#EF334B"), false, Color.TRANSPARENT, false)
			m.prism(sub(bud, Vector3.UP * 0.17 * s), 0.09 * s, 0.006 * s, 0.14 * s, 4, Color("#FF9735"), false, Color.TRANSPARENT, false)

static func bush(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var col: Color = [LEAF, LEAF_DARK, LEAF_LIGHT][seed % 3]
	m.blob(sub(xf, Vector3(0, 0.35 * s, 0), Basis().scaled(Vector3(1.3, 0.75, 1.1))), 0.7 * s, col, 0.3, seed)
	m.blob(sub(xf, Vector3(0.5 * s, 0.3 * s, 0.3 * s)), 0.45 * s, LEAF_DARK, 0.3, seed + 3)

static func fern(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	# A folded blade has a dark flank, a bright ridge and a tapered tip.
	for i in 8:
		var a := TAU * i / 8.0 + float(seed % 31)
		var dir := Vector3(sin(a), 0, cos(a))
		var across := Vector3(cos(a), 0, -sin(a)) * (0.16 * s)
		var height := (1.08 if i % 2 == 0 else 0.62) * s
		var mid := dir * 0.46 * s + Vector3.UP * height * 0.76
		var ridge := xf * (mid + Vector3.UP * 0.13 * s)
		var tip := xf * (dir * s + Vector3.UP * height)
		var left := xf * (mid - across)
		var right := xf * (mid + across)
		m.decal(xf.origin, left, tip, ridge, Color("#168567"))
		m.decal(xf.origin, ridge, tip, right, Color("#8CCB54") if i % 2 else Color("#45B880"))

## Maize, the plant the first people were made from: stalks with long leaves
## and a gold ear.
static func maize(m: Mesher, xf: Transform3D, seed: int) -> void:
	var r := _rng(seed)
	for i in r.randi_range(3, 5):
		var p := Vector3(r.randf_range(-0.6, 0.6), 0, r.randf_range(-0.6, 0.6))
		var h := r.randf_range(1.3, 1.9)
		m.prism(sub(xf, p), 0.05, 0.03, h, 4, LEAF)
		for k in 3:
			var a := r.randf() * TAU
			m.box(sub(xf, p + Vector3(sin(a) * 0.25, h * (0.35 + k * 0.2), cos(a) * 0.25), Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.9)), Vector3(0.1, 0.03, 0.6), LEAF_LIGHT)
		m.prism(sub(xf, p + Vector3(0.06, h * 0.6, 0)), 0.07, 0.04, 0.3, 5, GOLD)

## A tuft of grass: a few narrow blades leaning out.
static func grass(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var r := _rng(seed)
	for i in r.randi_range(4, 7):
		var a := r.randf() * TAU
		var lean := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, r.randf_range(0.2, 0.6))
		m.prism(sub(xf, Vector3(cos(a) * 0.15 * s, 0, sin(a) * 0.15 * s), lean), 0.06 * s, 0.0, r.randf_range(0.4, 0.8) * s, 3, LEAF_LIGHT if i % 2 == 0 else MOSS)

## Vines spilling down the outer face of the causeway wall. [xf] sits at the
## top of the wall, -Z pointing out from it.
static func vines(m: Mesher, xf: Transform3D, seed: int, col := LEAF) -> void:
	var r := _rng(seed)
	for i in r.randi_range(3, 6):
		var x := r.randf_range(-0.8, 0.8)
		var drop := r.randf_range(0.6, 2.0)
		var c: Color = [col, LEAF_LIGHT, LEAF_DARK][i % 3]
		m.box(sub(xf, Vector3(x, -drop / 2.0, -0.05)), Vector3(0.06, drop, 0.06), c)
		m.blob(sub(xf, Vector3(x, -drop, -0.08), Basis().scaled(Vector3(1.0, 0.8, 0.6))), 0.14, c, 0.3, seed + i)
	m.blob(sub(xf, Vector3(0, 0.05, 0.0), Basis().scaled(Vector3(1.8, 0.5, 0.8))), 0.45, col, 0.3, seed)

static func rock(m: Mesher, xf: Transform3D, s: float, seed: int, col := STONE_DARK) -> void:
	m.blob(sub(xf, Vector3(0, 0.25 * s, 0), Basis().scaled(Vector3(1.3, 0.7, 1.0))), 0.5 * s, col, 0.3, seed)

## A carved standing stela with glyph blocks on the face toward the road.
static func stela(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	m.box(sub(xf, Vector3(0, 0.15, 0)), Vector3(1.2 * s, 0.3, 0.7 * s), STONE_DARK)
	m.box(sub(xf, Vector3(0, 0.3 + 1.2 * s, 0)), Vector3(0.9 * s, 2.4 * s, 0.35 * s), STONE)
	m.prism(sub(xf, Vector3(0, 0.3 + 2.4 * s, 0)), 0.45 * s, 0.3 * s, 0.25 * s, 6, STONE_LIGHT)
	for row in 3:
		for col in 2:
			carve(m, sub(xf, Vector3((col - 0.5) * 0.4 * s, 0.3 + (2.2 - row * 0.65) * s, -0.18 * s)), 0.32 * s, 0.5 * s, seed + row * 2 + col)

## A round altar drum with a carved band and a glowing offering bowl.
static func altar(m: Mesher, xf: Transform3D, seed: int) -> void:
	m.prism(xf, 0.75, 0.72, 0.55, 10, STONE)
	m.prism(sub(xf, Vector3(0, 0.22, 0)), 0.77, 0.77, 0.12, 10, CINNABAR, false, Color(0, 0, 0, 0), false)
	m.prism(sub(xf, Vector3(0, 0.55, 0)), 0.3, 0.38, 0.14, 8, STONE_DARK)
	m.blob(sub(xf, Vector3(0, 0.68, 0), Basis().scaled(Vector3(1.0, 0.5, 1.0))), 0.2, EMBER, 0.2, seed, true)

## A skull rack (tzompantli): two posts, two poles, a row of skulls on each.
static func skull_rack(m: Mesher, xf: Transform3D, seed: int) -> void:
	var r := _rng(seed)
	for x in [-1.0, 1.0]:
		m.box(sub(xf, Vector3(x, 0.8, 0)), Vector3(0.14, 1.6, 0.14), BARK)
	for y in [0.7, 1.3]:
		m.box(sub(xf, Vector3(0, y, 0)), Vector3(2.2, 0.08, 0.08), CINNABAR)
		for k in 5:
			var p := Vector3(-0.8 + k * 0.4, y + 0.02, 0)
			skull(m, sub(xf, p, Basis(Vector3.UP, r.randf_range(-0.3, 0.3))), 0.15)

static func skull(m: Mesher, xf: Transform3D, s: float) -> void:
	m.blob(sub(xf, Vector3(0, 0.0, 0)), s, BONE, 0.08, 3)
	m.box(sub(xf, Vector3(0, -s * 0.75, -s * 0.15)), Vector3(s * 1.1, s * 0.5, s * 1.0), BONE)
	for x in [-0.4, 0.4]:
		m.box(sub(xf, Vector3(x * s, 0.0, -s * 0.95)), Vector3(s * 0.4, s * 0.38, 0.02), INKY, false, false)

## A small temple: a stepped platform, a stair facing the road, a shrine on
## top with a roof comb, all painted.
static func temple(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var r := _rng(seed)
	var tiers := r.randi_range(3, 4)
	var w := 5.5 * s
	for i in tiers:
		var tw := w - i * 1.2 * s
		var y := i * 0.9 * s
		m.box(sub(xf, Vector3(0, y + 0.45 * s, 0)), Vector3(tw, 0.9 * s, tw), STONE if i % 2 == 0 else STONE_LIGHT)
		m.box(sub(xf, Vector3(0, y + 0.72 * s, -tw / 2.0 - 0.01)), Vector3(tw - 0.2, 0.14 * s, 0.03), CINNABAR if i % 2 == 0 else MAYA_BLUE, false, false)
	var top := tiers * 0.9 * s
	# The stair down the road-facing side.
	for k in tiers * 3:
		var y := k * 0.3 * s
		m.box(sub(xf, Vector3(0, y + 0.15 * s, -w / 2.0 - 0.15 * s + y * 0.66)), Vector3(1.4 * s, 0.3 * s, 0.4 * s), STONE_LIGHT)
	var sw := w - tiers * 1.2 * s
	m.box(sub(xf, Vector3(0, top + 0.8 * s, 0)), Vector3(sw * 0.9, 1.6 * s, sw * 0.8), STUCCO)
	m.box(sub(xf, Vector3(0, top + 0.6 * s, -sw * 0.4 - 0.02)), Vector3(0.7 * s, 1.1 * s, 0.04), PIT, false, false)
	m.box(sub(xf, Vector3(0, top + 1.75 * s, 0)), Vector3(sw, 0.3 * s, sw * 0.9), CINNABAR)
	m.box(sub(xf, Vector3(0, top + 2.4 * s, 0.1 * s)), Vector3(sw * 0.6, 1.0 * s, 0.3 * s), STONE_LIGHT) # roof comb
	m.box(sub(xf, Vector3(0, top + 2.4 * s, -0.06 * s)), Vector3(sw * 0.5, 0.2 * s, 0.03), MAYA_BLUE, false, false)

## A big distant stepped pyramid — a silhouette at the edge of sight.
static func pyramid(m: Mesher, xf: Transform3D, s: float) -> void:
	for i in 6:
		var w := (16.0 - i * 2.4) * s
		m.box(sub(xf, Vector3(0, (i * 2.0 + 1.0) * s, 0)), Vector3(w, 2.0 * s, w), STONE_DARK if i % 2 == 0 else STONE)
	m.box(sub(xf, Vector3(0, 13.2 * s, 0)), Vector3(3.0 * s, 2.4 * s, 3.0 * s), CINNABAR)
	for k in 12:
		m.box(sub(xf, Vector3(0, k * 1.0 * s + 0.5 * s, -8.0 * s + k * 0.55 * s)), Vector3(2.4 * s, 1.0 * s, 0.6 * s), STONE_LIGHT)

## A banner on a pole: painted cloth with a glyph.
static func banner(m: Mesher, xf: Transform3D, col: Color, seed: int) -> void:
	m.prism(xf, 0.06, 0.05, 3.0, 5, BARK)
	m.box(sub(xf, Vector3(0.0, 2.35, 0)), Vector3(0.9, 0.06, 0.06), BARK)
	m.box(sub(xf, Vector3(0.0, 1.85, 0)), Vector3(0.8, 1.0, 0.04), col)
	m.box(sub(xf, Vector3(0.0, 1.27, 0)), Vector3(0.8, 0.16, 0.04), STUCCO)
	carve(m, sub(xf, Vector3(0, 2.15, -0.03)), 0.42, 0.55, seed, STUCCO if col.get_luminance() < 0.5 else INKY)

## The feathered serpent's head, jaws open, at the foot of a wall or stair.
static func serpent_head(m: Mesher, xf: Transform3D) -> void:
	m.box(sub(xf, Vector3(0, 0.45, 0)), Vector3(0.8, 0.6, 1.0), STONE)
	m.box(sub(xf, Vector3(0, 0.15, -0.15)), Vector3(0.75, 0.25, 0.9), STONE_DARK) # jaw
	m.box(sub(xf, Vector3(0, 0.78, 0.15)), Vector3(0.9, 0.14, 0.7), JADE) # brow plumes
	for x in [-0.28, 0.28]:
		m.box(sub(xf, Vector3(x, 0.55, -0.51)), Vector3(0.16, 0.12, 0.02), OCHRE, false, false)
		m.prism(sub(xf, Vector3(x * 0.8, 0.28, -0.42), Basis(Vector3.RIGHT, PI)), 0.05, 0.0, 0.14, 4, BONE)
	for k in 4:
		m.box(sub(xf, Vector3(-0.45 + k * 0.3, 0.95, 0.35), Basis(Vector3.RIGHT, -0.5)), Vector3(0.14, 0.04, 0.6), [JADE, MAYA_BLUE, CINNABAR, JADE][k])

## A clay incense burner with a face, a coal glowing in its mouth.
static func urn(m: Mesher, xf: Transform3D, seed: int) -> void:
	m.prism(xf, 0.28, 0.36, 0.5, 8, Color("#B06A3F"))
	m.prism(sub(xf, Vector3(0, 0.5, 0)), 0.36, 0.3, 0.2, 8, Color("#8E5232"))
	m.box(sub(xf, Vector3(0, 0.3, -0.33)), Vector3(0.3, 0.2, 0.03), INKY, false, false)
	m.blob(sub(xf, Vector3(0, 0.72, 0), Basis().scaled(Vector3(1.0, 0.6, 1.0))), 0.16, EMBER, 0.2, seed, true)

## A brazier stand: a stone bowl on a short pillar with a live flame.
static func brazier(m: Mesher, xf: Transform3D, seed: int) -> void:
	m.prism(xf, 0.22, 0.18, 0.55, 6, STONE_DARK)
	m.prism(sub(xf, Vector3(0, 0.55, 0)), 0.2, 0.42, 0.22, 8, STONE)
	m.prism(sub(xf, Vector3(0, 0.77, 0)), 0.42, 0.42, 0.06, 8, CINNABAR, false, Color(0, 0, 0, 0), false)
	flame(m, sub(xf, Vector3(0, 0.78, 0)), 1.0, seed)

static func flame(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var r := _rng(seed)
	var fire := Themes.flame()
	m.prism(xf, 0.26 * s, 0.0, 0.85 * s, 5, fire[0], true)
	m.prism(sub(xf, Vector3(0.08 * s, 0, 0.04 * s), Basis(Vector3.UP, r.randf())), 0.15 * s, 0.0, 0.6 * s, 5, fire[1], true)
	m.prism(sub(xf, Vector3(-0.1 * s, 0, -0.05 * s)), 0.12 * s, 0.0, 0.5 * s, 4, LAVA, true)

## A seated stone jaguar on its plinth, jade eyes, painted rosettes.
static func jaguar_statue(m: Mesher, xf: Transform3D, s: float) -> void:
	m.box(sub(xf, Vector3(0, 0.3 * s, 0)), Vector3(1.0 * s, 0.6 * s, 1.4 * s), STONE_DARK)
	m.box(sub(xf, Vector3(0, 0.62 * s, -0.71 * s)), Vector3(0.9 * s, 0.1 * s, 0.03), CINNABAR, false, false)
	var body := Color("#C9A25A")
	m.box(sub(xf, Vector3(0, 1.0 * s, 0.2 * s)), Vector3(0.6 * s, 0.7 * s, 0.9 * s), body) # haunches
	m.box(sub(xf, Vector3(0, 1.35 * s, -0.2 * s), Basis(Vector3.RIGHT, -0.3)), Vector3(0.55 * s, 0.9 * s, 0.5 * s), body) # chest
	for x in [-0.18, 0.18]:
		m.box(sub(xf, Vector3(x * s, 0.95 * s, -0.42 * s)), Vector3(0.14 * s, 0.7 * s, 0.16 * s), body) # forelegs
	m.box(sub(xf, Vector3(0, 1.95 * s, -0.38 * s)), Vector3(0.55 * s, 0.45 * s, 0.5 * s), body) # head
	m.box(sub(xf, Vector3(0, 1.85 * s, -0.68 * s)), Vector3(0.32 * s, 0.22 * s, 0.2 * s), body.darkened(0.15)) # muzzle
	for x in [-0.17, 0.17]:
		m.prism(sub(xf, Vector3(x * s, 2.15 * s, -0.3 * s)), 0.08 * s, 0.0, 0.18 * s, 4, body.darkened(0.2)) # ears
		m.box(sub(xf, Vector3(x * s, 2.0 * s, -0.64 * s)), Vector3(0.12 * s, 0.07 * s, 0.02), JADE, false, false)
	var spots := [Vector3(0.31, 1.1, 0.1), Vector3(0.31, 0.9, 0.4), Vector3(-0.31, 1.05, 0.25), Vector3(-0.31, 0.85, -0.05), Vector3(0.28, 1.45, -0.2), Vector3(-0.28, 1.4, -0.25)]
	for p in spots:
		m.box(sub(xf, p * s), Vector3(0.02, 0.12 * s, 0.12 * s), INKY, false, false)
	m.box(sub(xf, Vector3(0.25 * s, 0.75 * s, 0.7 * s), Basis(Vector3.UP, 0.6)), Vector3(0.1 * s, 0.1 * s, 0.6 * s), body) # tail

# ================================================================= bats ===

static func stalagmite(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var r := _rng(seed)
	for i in r.randi_range(2, 4):
		var p := Vector3(r.randf_range(-0.6, 0.6) * s, 0, r.randf_range(-0.6, 0.6) * s)
		var h := r.randf_range(1.2, 3.2) * s * (1.0 if i == 0 else 0.6)
		m.prism(sub(xf, p), r.randf_range(0.3, 0.5) * s, 0.0, h, 6, CAVE if i % 2 == 0 else CAVE_DARK)
		m.prism(sub(xf, p + Vector3(0, h * 0.35, 0)), 0.24 * s, 0.24 * s, 0.08, 6, CAVE.lightened(0.15), false, Color(0, 0, 0, 0), false)

static func crystals(m: Mesher, xf: Transform3D, s: float, seed: int, col := AMETHYST) -> void:
	var r := _rng(seed)
	for i in r.randi_range(3, 6):
		var lean := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(0.0, 0.55))
		var h := r.randf_range(0.5, 1.5) * s
		var rad := r.randf_range(0.1, 0.2) * s
		var base := sub(xf, Vector3(r.randf_range(-0.3, 0.3) * s, 0, r.randf_range(-0.3, 0.3) * s), lean)
		m.prism(base, rad, rad, h, 5, col)
		m.prism(sub(base, Vector3(0, h, 0)), rad, 0.0, rad * 2.0, 5, col.lightened(0.3))

static func cave_rock(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	m.blob(sub(xf, Vector3(0, 0.9 * s, 0), Basis().scaled(Vector3(1.4, 1.0, 1.1))), 1.4 * s, CAVE_DARK, 0.3, seed)
	m.blob(sub(xf, Vector3(0.9 * s, 0.5 * s, 0.4 * s)), 0.9 * s, CAVE, 0.3, seed + 1)

## A dead tree; with [roost], bats hang from the branches.
static func dead_tree(m: Mesher, xf: Transform3D, s: float, seed: int, wood := DEAD_WOOD, roost := false) -> void:
	var r := _rng(seed)
	var h := r.randf_range(2.6, 3.6) * s
	m.prism(xf, 0.22 * s, 0.12 * s, h, 5, wood)
	for i in r.randi_range(3, 5):
		var y := h * r.randf_range(0.45, 0.95)
		var a := r.randf() * TAU
		var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, r.randf_range(0.7, 1.2))
		var len := r.randf_range(0.8, 1.6) * s
		var bx := sub(xf, Vector3(0, y, 0), b)
		m.prism(bx, 0.08 * s, 0.03 * s, len, 4, wood)
		if roost and r.randf() < 0.7:
			var tip := bx * Vector3(0, len * 0.8, 0)
			bat_hanging(m, at(tip + Vector3(0, -0.22, 0), Basis(Vector3.UP, a)))

static func bat_hanging(m: Mesher, xf: Transform3D) -> void:
	m.box(sub(xf, Vector3(0, 0, 0)), Vector3(0.14, 0.3, 0.12), Color("#2A1E33"))
	m.box(sub(xf, Vector3(0, -0.02, 0)), Vector3(0.32, 0.22, 0.04), Color("#3A2847"))

static func bones(m: Mesher, xf: Transform3D, seed: int) -> void:
	var r := _rng(seed)
	for i in r.randi_range(3, 6):
		m.box(sub(xf, Vector3(r.randf_range(-0.5, 0.5), 0.05, r.randf_range(-0.5, 0.5)), Basis(Vector3.UP, r.randf() * TAU)), Vector3(0.08, 0.08, r.randf_range(0.4, 0.7)), BONE)
	skull(m, sub(xf, Vector3(0.1, 0.16, 0), Basis(Vector3.UP, r.randf_range(-1.0, 1.0))), 0.17)

# ================================================================ gloom ===

static func standing_stone(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var r := _rng(seed)
	var lean := Basis(Vector3.FORWARD, r.randf_range(-0.12, 0.12))
	m.box(sub(xf, Vector3(0, 1.1 * s, 0), lean), Vector3(0.7 * s, 2.2 * s, 0.5 * s), Color("#8C8A92"))
	m.box(sub(xf, Vector3(0, 2.25 * s, 0), lean), Vector3(0.55 * s, 0.15 * s, 0.4 * s), Color("#A4A2AA"))

static func broken_pillar(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var r := _rng(seed)
	var h := r.randf_range(0.8, 2.2) * s
	m.box(sub(xf, Vector3(0, 0.15, 0)), Vector3(1.0 * s, 0.3, 1.0 * s), STONE_DARK)
	m.prism(sub(xf, Vector3(0, 0.3, 0)), 0.38 * s, 0.34 * s, h, 6, STONE)
	m.prism(sub(xf, Vector3(0, 0.55, 0)), 0.4 * s, 0.4 * s, 0.18, 6, CINNABAR.darkened(0.25), false, Color(0, 0, 0, 0), false)
	m.blob(sub(xf, Vector3(0.9 * s, 0.25 * s, 0.3 * s), Basis().scaled(Vector3(1.0, 0.6, 1.0))), 0.35 * s, STONE, 0.3, seed)

static func mist_shrub(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	m.blob(sub(xf, Vector3(0, 0.4 * s, 0), Basis().scaled(Vector3(1.4, 0.6, 1.2))), 0.7 * s, Color("#7E8A84"), 0.35, seed)
	m.blob(sub(xf, Vector3(0.5 * s, 0.3 * s, -0.3 * s)), 0.4 * s, Color("#646E6A"), 0.3, seed + 1)

# =============================================================== knives ===

## A cluster of obsidian blades bursting from the ground.
static func obsidian(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var r := _rng(seed)
	for i in r.randi_range(4, 6):
		var lean := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(0.1, 0.6))
		var h := r.randf_range(0.7, 1.6) * s
		var base := sub(xf, Vector3(r.randf_range(-0.35, 0.35) * s, 0, r.randf_range(-0.35, 0.35) * s), lean)
		m.prism(base, r.randf_range(0.12, 0.2) * s, 0.0, h, 3, OBSIDIAN if i % 2 == 0 else OBSIDIAN.lightened(0.12))
		m.box(sub(base, Vector3(0.05 * s, h * 0.35, 0)), Vector3(0.02, h * 0.5, 0.02), OBSIDIAN_SHINE, false, false)

static func red_spire(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var r := _rng(seed)
	var col := Color("#8E4434")
	m.prism(xf, 0.6 * s, 0.25 * s, r.randf_range(1.8, 3.2) * s, 5, col)
	m.prism(sub(xf, Vector3(0.6 * s, 0, 0.2 * s)), 0.35 * s, 0.1 * s, r.randf_range(0.9, 1.6) * s, 5, col.darkened(0.2))

# ================================================================= cold ===

static func ice_spikes(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	crystals(m, xf, s * 1.4, seed, ICE)
	m.blob(sub(xf, Vector3(0, 0.05, 0), Basis().scaled(Vector3(1.6, 0.35, 1.4))), 0.6 * s, SNOW, 0.25, seed + 9)

static func snow_mound(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	m.blob(sub(xf, Vector3(0, 0.1, 0), Basis().scaled(Vector3(1.6, 0.45, 1.3))), 0.8 * s, SNOW, 0.25, seed)
	m.blob(sub(xf, Vector3(0.6 * s, 0.1, 0.3 * s), Basis().scaled(Vector3(1.2, 0.5, 1.0))), 0.45 * s, ICE, 0.25, seed + 1)

static func frozen_stela(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	stela(m, xf, s, seed)
	m.box(sub(xf, Vector3(0, 0.3 + 2.45 * s, 0)), Vector3(1.0 * s, 0.18, 0.5 * s), SNOW)
	m.blob(sub(xf, Vector3(0.5 * s, 0.2, 0)), 0.4 * s, SNOW, 0.2, seed)

# ================================================================= fire ===

## A pool of lava on the ground: glowing, with a dark crust around it.
static func lava_pool(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var r := _rng(seed)
	var n := 9
	var pts: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		var rad := r.randf_range(0.8, 1.3) * s
		pts.append(xf * Vector3(cos(a) * rad, 0.04, sin(a) * rad * 0.8))
	var c := xf * Vector3(0, 0.04, 0)
	for i in n:
		var j := (i + 1) % n
		m.decal(c, pts[i], pts[j], c, LAVA, true)
	for i in n:
		var p := pts[i]
		m.blob(at(p, Basis().scaled(Vector3(1.0, 0.45, 1.0))), r.randf_range(0.2, 0.32) * s, CHAR, 0.3, seed + i)

static func basalt(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var r := _rng(seed)
	for i in r.randi_range(3, 6):
		var p := Vector3(r.randf_range(-0.6, 0.6) * s, 0, r.randf_range(-0.6, 0.6) * s)
		var h := r.randf_range(0.6, 2.4) * s
		m.prism(sub(xf, p), 0.3 * s, 0.3 * s, h, 6, BASALT, false, Color("#6A6060"))

static func fire_pit(m: Mesher, xf: Transform3D, seed: int) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		m.blob(sub(xf, Vector3(cos(a) * 0.6, 0.1, sin(a) * 0.6)), 0.2, STONE_DARK, 0.3, seed + i)
	m.blob(sub(xf, Vector3(0, 0.05, 0), Basis().scaled(Vector3(1.0, 0.4, 1.0))), 0.45, EMBER, 0.3, seed, true)
	flame(m, sub(xf, Vector3(0, 0.1, 0)), 1.2, seed)

# ============================================================ road dangers ===

## A carved stela fallen across the road — run round it. Lies along local X.
static func fallen_stela(m: Mesher, xf: Transform3D, seed: int) -> void:
	m.box(sub(xf, Vector3(0, 0.3, 0)), Vector3(2.0, 0.6, 0.85), STONE)
	m.box(sub(xf, Vector3(0.94, 0.3, 0)), Vector3(0.14, 0.62, 0.87), CINNABAR)
	for i in 3:
		var x := -0.65 + i * 0.55
		carve(m, sub(xf, Vector3(x, 0.61, 0.28), Basis(Vector3.RIGHT, PI / 2.0)), 0.42, 0.6, seed + i)
	m.blob(sub(xf, Vector3(-1.05, 0.15, 0.3)), 0.25, STONE_DARK, 0.3, seed)

## Obsidian blades standing in the road.
static func blades(m: Mesher, xf: Transform3D, seed: int) -> void:
	obsidian(m, xf, 0.9, seed)

# The lane dangers. Each fills one lane (local X across it) except the lintel,
# which spans the road. Heights matter: a low wall is jumped, a lintel slid
# under, a stela or blades gone round.

## A jade road marker with folded copper wings. The amber is painted,
## so the player can tell these apart from active braziers.
static func waypost(m: Mesher, xf: Transform3D, accent: Color, tall: bool) -> void:
	var height := 1.35 if tall else 0.84
	var jade := Color("#246161").lerp(accent, 0.12)
	m.box(sub(xf, Vector3(0, -0.94, 0)), Vector3(0.53, 2.55, 0.52), STONE_DARK)
	m.box(sub(xf, Vector3(0, height * 0.5 + 0.12, 0)), Vector3(0.38, height, 0.36), jade)
	m.box(sub(xf, Vector3(0, height - 0.08, 0)), Vector3(0.55, 0.14, 0.52), accent)
	m.prism(sub(xf, Vector3(0, height, 0)), 0.19, 0.27, 0.31, 6, Color("#EDA95F"))
	m.prism(sub(xf, Vector3(0, height + 0.31, 0)), 0.39, 0.12, 0.22, 6, jade)
	for side in [-1.0, 1.0]:
		m.box(sub(xf, Vector3(side * 0.31, height + 0.04, 0), Basis(Vector3.BACK, side * 0.73)), Vector3(0.3, 0.11, 0.29), CINNABAR, false, false)
	var center := xf * Vector3(0, height * 0.5 + 0.07, 0.195)
	var x := xf.basis.x * 0.107
	var y := xf.basis.y * 0.21
	m.decal(center + y, center + x, center - y, center - x, STUCCO_SHADE, false, xf.basis.z)

## Inlaid chevrons face the approaching runner (+Z in a road frame).
## The direction is readable by shape even at night or without colour.
static func _chevron(m: Mesher, xf: Transform3D, span: float, rise: float) -> void:
	var tip := xf * Vector3(0, rise * 0.5, 0)
	var heel := xf * Vector3(0, -rise * 0.5, 0)
	var stroke := xf.basis.y * 0.145
	for sign_x in [-1.0, 1.0]:
		var end: Vector3 = heel + xf.basis.x * span * sign_x
		m.decal(tip, end, end - stroke, tip - stroke, Color("#FFDA85"), true, xf.basis.z)

## A stepped guardian mask fills the lane. Solid faces have no swipe arrow.
static func lane_stela(m: Mesher, xf: Transform3D, seed: int) -> void:
	var jade := Color("#32736B").lerp(Color("#426575"), (seed % 4) * 0.2)
	m.box(sub(xf, Vector3(0, 0.13, 0)), Vector3(2.02, 0.26, 0.92), BASALT)
	m.box(sub(xf, Vector3(0, 1.18, 0)), Vector3(1.77, 1.94, 0.59), jade)
	m.box(sub(xf, Vector3(0, 2.21, 0)), Vector3(1.96, 0.22, 0.76), CINNABAR)
	m.box(sub(xf, Vector3(0, 2.35, 0)), Vector3(1.57, 0.09, 0.69), OCHRE, false, false)
	m.prism(sub(xf, Vector3(0, 2.39, 0)), 0.57, 0.34, 0.24, 6, jade)
	m.box(sub(xf, Vector3(0, 1.33, 0.31)), Vector3(1.36, 0.57, 0.08), OBSIDIAN, false, false)
	for side in [-1.0, 1.0]:
		var sign_x: float = side
		m.box(sub(xf, Vector3(sign_x * 0.777, 1.15, 0.32)), Vector3(0.16, 1.79, 0.12), CINNABAR)
		m.box(sub(xf, Vector3(sign_x * 0.41, 1.66, 0.39), Basis(Vector3.BACK, sign_x * 0.32)), Vector3(0.79, 0.19, 0.18), OCHRE)
		m.prism(sub(xf, Vector3(sign_x * 0.38, 1.32, 0.36), Basis(Vector3.RIGHT, PI * 0.5)), 0.17, 0.13, 0.07, 8, EMBER, true)
		m.box(sub(xf, Vector3(sign_x * 0.45, 0.65, 0.37)), Vector3(0.17, 0.45, 0.13), BONE)
	m.box(sub(xf, Vector3(0, 1.22, 0.4)), Vector3(0.28, 0.56, 0.26), jade)
	m.box(sub(xf, Vector3(0, 0.85, 0.36)), Vector3(1.24, 0.17, 0.19), OCHRE)

## Obsidian blades across a lane: too sharp and tall to jump.
static func lane_blades(m: Mesher, xf: Transform3D, seed: int) -> void:
	var r := _rng(seed)
	m.box(sub(xf, Vector3(0, 0.08, 0)), Vector3(2.0, 0.16, 0.8), BASALT)
	m.box(sub(xf, Vector3(0, 0.17, 0.36)), Vector3(2.0, 0.12, 0.13), CINNABAR)
	for i in 6:
		var x := -0.85 + i * 0.34 + r.randf_range(-0.06, 0.06)
		var lean := Basis(Vector3.FORWARD, r.randf_range(-0.25, 0.25)) * Basis(Vector3.RIGHT, r.randf_range(-0.2, 0.2))
		var h := r.randf_range(1.5, 2.2)
		var base := sub(xf, Vector3(x, 0.1, r.randf_range(-0.15, 0.15)), lean)
		m.prism(base, 0.17, 0.0, h, 3, OBSIDIAN if i % 2 == 0 else OBSIDIAN.lightened(0.12))
		var face := base * Vector3(0, 0, 0.16)
		var tip := base * Vector3(0, h, 0.01)
		m.decal(face, face + base.basis.x * 0.075, tip + base.basis.x * 0.012, tip, OBSIDIAN_SHINE, false, base.basis.z)

## Knee-high masonry with a copper frame and a raised jump motif.
static func low_wall(m: Mesher, xf: Transform3D, w: float, accent: Color, seed: int) -> void:
	var stone := CINNABAR.lerp(BARK, (seed % 4) * 0.1)
	m.box(sub(xf, Vector3(0, 0.29, 0)), Vector3(w, 0.56, 0.5), stone)
	m.box(sub(xf, Vector3(0, 0.31, 0.253)), Vector3(w - 0.24, 0.45, 0.04), Color("#532D32"), false, false)
	m.box(sub(xf, Vector3(0, 0.59, 0)), Vector3(w + 0.06, 0.12, 0.6), OCHRE.lerp(accent, 0.25))
	for side in [-1.0, 1.0]:
		m.box(sub(xf, Vector3(side * (w * 0.5 - 0.14), 0.31, 0.27)), Vector3(0.15, 0.54, 0.1), STUCCO_SHADE, false, false)
	_chevron(m, sub(xf, Vector3(0, 0.38, 0.295)), 0.63, 0.25)

## Three downward glyphs, one per lane. Keep the 1.05 m slide clearance.
static func lintel(m: Mesher, xf: Transform3D, w: float, accent: Color, seed: int) -> void:
	var blue := Color("#244552").lerp(CAVE_DARK, (seed % 3) * 0.12)
	for side in [-1.0, 1.0]:
		var px: float = side * (w / 2.0 + 0.35)
		m.box(sub(xf, Vector3(px, -0.3, 0)), Vector3(0.7, 5.0, 0.8), STONE_DARK)
		m.box(sub(xf, Vector3(px, 0.45, 0)), Vector3(0.76, 0.41, 0.89), blue)
		m.box(sub(xf, Vector3(px, 1.92, 0)), Vector3(0.82, 0.2, 0.91), CINNABAR)
		m.prism(sub(xf, Vector3(px, 2.2, 0)), 0.5, 0.26, 0.23, 4, accent)
	m.box(sub(xf, Vector3(0, 1.45, 0)), Vector3(w + 1.6, 0.8, 0.7), blue)
	m.box(sub(xf, Vector3(0, 1.11, 0)), Vector3(w + 1.6, 0.12, 0.77), OCHRE)
	m.box(sub(xf, Vector3(0, 1.82, 0)), Vector3(w + 1.7, 0.12, 0.78), accent)
	for lane in [-1, 0, 1]:
		var x: float = lane * Nights.LANE_W
		_chevron(m, sub(xf, Vector3(x, 1.55, 0.372)), 0.67, -0.32)
		for side in [-1.0, 1.0]:
			m.box(sub(xf, Vector3(x + side * 1.07, 1.47, 0.36)), Vector3(0.11, 0.59, 0.09), MAYA_BLUE, false, false)

## A pylon that marks the way into a House: a tall painted pier with the
## House's glyph toward the road and a fire on top. [face] points at the road.
static func gate_pylon(m: Mesher, xf: Transform3D, accent: Color, seed: int) -> void:
	m.box(sub(xf, Vector3(0, 0.5, 0)), Vector3(1.5, 1.0, 1.5), STONE_DARK)
	m.box(sub(xf, Vector3(0, 2.6, 0)), Vector3(1.15, 3.2, 1.15), STONE)
	m.box(sub(xf, Vector3(0, 2.2, -0.59)), Vector3(1.0, 0.14, 0.02), accent, false, false)
	m.box(sub(xf, Vector3(0, 3.95, -0.59)), Vector3(1.0, 0.14, 0.02), accent, false, false)
	carve(m, sub(xf, Vector3(0, 3.75, -0.6)), 0.8, 1.3, seed)
	m.box(sub(xf, Vector3(0, 4.3, 0)), Vector3(1.45, 0.25, 1.45), accent)
	m.prism(sub(xf, Vector3(0, 4.42, 0)), 0.5, 0.6, 0.2, 8, STONE_DARK)
	flame(m, sub(xf, Vector3(0, 4.6, 0)), 1.5, seed)

## Flush mosaic around the starting mark. One surface, below the shadow.
static func plaza_sun(m: Mesher, center: Vector3) -> void:
	for i in 32:
		var a := TAU * i / 32.0
		var b := TAU * (i + 1) / 32.0
		var d := Vector3(cos(a), 0, sin(a))
		var e := Vector3(cos(b), 0, sin(b))
		var trim := Color("#0B6669") if i % 2 else Color("#128B83")
		m.decal(center, center + d * 0.96, center + e * 0.96, center, Color("#FFD793"))
		m.decal(center + d * 0.96, center + d * 1.23, center + e * 1.23, center + e * 0.96, trim)
		m.decal(center + d * 1.23, center + d * 1.28, center + e * 1.28, center + e * 1.23, Color("#A24434"))
		var sunray := (d + e).normalized()
		var tip := center + sunray * (1.52 if i % 2 else 1.4)
		m.decal(center + d * 1.28, tip, center + e * 1.28, center + e * 1.28, OCHRE)
		var mid := center + sunray * 1.09 + Vector3.UP * 0.002
		var across := sunray.cross(Vector3.UP)
		m.decal(mid + sunray * 0.09, mid + across * 0.072, mid - sunray * 0.09, mid - across * 0.072, FLAME_CORE if i % 2 else GOLD)
	kin_decal(m, center, 0.75, Vector3.RIGHT, Vector3.FORWARD, Color("#D25738"))

## The temple the run leaves from: a painted pyramid behind the plaza, its dark
## doorway where the Sunstone was taken. Faces -Z.
static func start_temple(m: Mesher, xf: Transform3D) -> void:
	for i in 6:
		var w := 20.0 - i * 3.0
		var y := i * 1.5
		m.box(sub(xf, Vector3(0, y + 0.75, 7.0 + i * 0.5)), Vector3(w, 1.5, 12.0 - i * 1.6), STONE if i % 2 == 0 else STONE_LIGHT)
		m.box(sub(xf, Vector3(0, y + 1.2, 7.0 + i * 0.5 - (6.0 - i * 0.8) - 0.02)), Vector3(w - 0.4, 0.22, 0.03), MAYA_BLUE if i % 2 == 0 else CINNABAR, false, false)
	for k in 14:
		var y := k * 0.6
		m.box(sub(xf, Vector3(0, y + 0.3, 0.6 + k * 0.42)), Vector3(4.0, 0.6, 0.6), STUCCO_SHADE)
	m.box(sub(xf, Vector3(0, 10.4, 10.0)), Vector3(4.0, 3.2, 3.0), STUCCO)
	m.box(sub(xf, Vector3(0, 10.0, 8.48)), Vector3(1.4, 2.2, 0.04), PIT, false, false)
	m.box(sub(xf, Vector3(0, 12.2, 10.0)), Vector3(4.6, 0.4, 3.4), CINNABAR)
	for side in [-1.0, 1.0]:
		# A pair of bright borders frames the stairs and the explorer.
		for k in 4:
			var planter := Vector3(side * (2.65 + k * 0.84), 0, -5.35 + k * 0.22)
			var frame := sub(xf, planter)
			m.box(sub(frame, Vector3.UP * 0.24), Vector3(0.85, 0.48, 1.05), Color("#225555"))
			m.box(sub(frame, Vector3.UP * 0.46), Vector3(0.86, 0.09, 1.08), GOLD, false, false)
			if Themes.event_id() == "winter":
				m.box(sub(frame, Vector3.UP * 0.55), Vector3(0.86, 0.12, 1.08), SNOW, false, false)
				gift(m, sub(frame, Vector3.UP * 0.61), 16 + k + int(side))
			else:
				heliconia(m, sub(frame, Vector3.UP * 0.49), 0.78 + k * 0.12, 33 + k)
		var tree := sub(xf, Vector3(side * 6.48, 0, -3.5))
		if Themes.event_id() == "winter":
			pine(m, tree, 1.93, 14 + int(side))
		else:
			palm(m, tree, 1.14, 14 + int(side))
		# Cloth standards hang from the stair posts, well clear of the road.
		var pole := sub(xf, Vector3(side * 2.66, 0, -1.65))
		m.prism(pole, 0.09, 0.072, 4.65, 8, BARK)
		m.box(sub(pole, Vector3(0, 4.43, 0)), Vector3(1.38, 0.09, 0.12), GOLD)
		m.box(sub(pole, Vector3(0, 3.32, -0.1)), Vector3(1.09, 2.19, 0.05), Color("#BA1943"))
		for y in [2.4, 2.58, 4.21]:
			m.box(sub(pole, Vector3(0, y, -0.133)), Vector3(1.09, 0.071, 0.02), GOLD, false, false)
		kin_decal(m, pole * Vector3(0, 3.43, -0.14), 0.36, Vector3.LEFT, Vector3.UP, FLAME_CORE)
		# Inlaid stair rails and gold relief on the plaza facade.
		for tier in 5:
			var z := 0.96 + tier * 1.3
			var y := 0.65 + 1.5 * tier
			var width := (20.0 - tier * 3.0) * 0.5
			for j in int((width - 2.1) / 1.35):
				var x: float = side * (2.95 + j * 1.35)
				var plaque := sub(xf, Vector3(x, y, z))
				m.box(plaque, Vector3(1.08, 0.87, 0.12), Color("#186662"), false, false)
				carve(m, sub(plaque, Vector3(0, 0.34, -0.07)), 0.86, 0.68, j + 7 * tier, GOLD)
		m.box(sub(xf, Vector3(2.1 * side, 4.4, 3.1), Basis(Vector3.RIGHT, 0.61)), Vector3(0.33, 10.2, 0.35), MAYA_BLUE)
		for i in 3:
			var p := Vector3(side * (5.6 + i * 0.66), 0, -5.5 - i * 1.9)
			fern(m, sub(xf, p), 1.5 + i * 0.35, i + 9)
		if Themes.event_id() != "winter":
			ceiba(m, sub(xf, Vector3(side * 7.8, 0, -4.95)), 1.6, 12 + int(side))
		serpent_head(m, sub(xf, Vector3(side * 2.4, 0, -0.2)))
		brazier(m, sub(xf, Vector3(side * 5.5, 0, -1.0)), int(side * 7))

static func _sky_tint(base: Color, bands: Array, index: int) -> Color:
	return base if bands.is_empty() else base.lerp(bands[index], 0.75)

## The k'in sun and cloud scrolls over the temple, facing -Z.
static func sky(m: Mesher, xf: Transform3D, season: Array) -> void:
	var rim := _sky_tint(Color("#ECC18A"), season, 0)
	var disc := _sky_tint(Color("#D9A755"), season, 1)
	var petal := _sky_tint(Color("#BE7335"), season, 2)
	var hub := _sky_tint(Color("#B8322A"), season, 4)
	var low_cloud := _sky_tint(Color("#DFB195"), season, 0)
	var high_cloud := _sky_tint(Color("#B17E8E"), season, 2)
	# The sun, half sunk behind the horizon of the world.
	var sx := -38.0 # beside the temple, as the title camera sees it
	var sun := sub(xf, Vector3(sx, 12.0, -1.0), Basis(Vector3.RIGHT, PI / 2.0))
	m.prism(sun, 15.0, 15.0, 0.3, 32, rim, false, Color(0, 0, 0, 0), false)
	m.prism(sub(sun, Vector3(0, 0.31, 0)), 12.5, 12.5, 0.3, 32, disc, false, Color(0, 0, 0, 0), false)
	for k in 4:
		var a := PI / 4.0 + k * PI / 2.0
		m.blob(sub(xf, Vector3(sx + cos(a) * 6.0, 12.0 + sin(a) * 6.0, -1.8), Basis(Vector3.FORWARD, a).scaled(Vector3(1.0, 0.6, 0.15))), 5.0, petal, 0.0, k, false, false)
	m.blob(sub(xf, Vector3(sx, 12.0, -2.2), Basis().scaled(Vector3(1.0, 1.0, 0.15))), 2.4, hub, 0.0, 9, false, false)
	for k in 16:
		var a := TAU * k / 16.0
		var p := Vector3(sx + cos(a) * 19.0, 12.0 + sin(a) * 19.0, -0.8)
		m.box(sub(xf, p, Basis(Vector3.FORWARD, a)), Vector3(5.5, 1.2, 0.3), disc, false, false)
	# Cloud scrolls drifting across.
	var r := _rng(5)
	for i in 9:
		var cx := r.randf_range(-110.0, 110.0)
		var cy := r.randf_range(26.0, 62.0)
		var col := low_cloud if cy < 40.0 else high_cloud
		for k in 3:
			m.blob(sub(xf, Vector3(cx + k * 6.0 - 6.0, cy + (2.0 if k == 1 else 0.0), -3.0), Basis().scaled(Vector3(1.6, 0.7, 0.2))), r.randf_range(4.0, 6.0), col, 0.1, i * 3 + k, false, false)

# ============================================================== seasons ===

## A pine dusted with snow, strung with little glowing lights.
static func pine(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	var r := _rng(seed)
	m.prism(xf, 0.16 * s, 0.12 * s, 0.7 * s, 6, BARK)
	var lights := [Color("#FF5A4A"), Color("#FFD35A"), Color("#5AD2FF"), Color("#8AFF7A")]
	for i in 4:
		var y := (0.55 + i * 0.62) * s
		var rad := (1.25 - i * 0.26) * s
		m.prism(sub(xf, Vector3(0, y, 0)), rad, 0.0, 1.0 * s, 8, Color("#2E6A46") if i % 2 == 0 else Color("#3A7A52"))
		m.prism(sub(xf, Vector3(0, y + 0.55 * s, 0)), rad * 0.5, 0.0, 0.42 * s, 8, SNOW, false, Color(0, 0, 0, 0), false)
		for k in 5:
			var a := r.randf() * TAU
			var p := Vector3(cos(a) * rad * 0.7, y + 0.3 * s, sin(a) * rad * 0.7)
			m.box(sub(xf, p), Vector3(0.09, 0.09, 0.09) * s, lights[(i + k) % 4], true, false)
	m.prism(sub(xf, Vector3(0, 3.0 * s, 0)), 0.14 * s, 0.0, 0.3 * s, 5, Color("#FFD35A"), true)

## A snowman with a scarf, coal eyes and a carrot nose, facing the road.
static func snowman(m: Mesher, xf: Transform3D, s: float, seed: int) -> void:
	m.blob(sub(xf, Vector3(0, 0.45 * s, 0)), 0.5 * s, SNOW, 0.05, seed)
	m.blob(sub(xf, Vector3(0, 1.1 * s, 0)), 0.36 * s, SNOW, 0.05, seed + 1)
	m.blob(sub(xf, Vector3(0, 1.6 * s, 0)), 0.26 * s, SNOW, 0.05, seed + 2)
	m.prism(sub(xf, Vector3(0, 1.36 * s, 0)), 0.3 * s, 0.28 * s, 0.1 * s, 10, CINNABAR)
	m.box(sub(xf, Vector3(0.18 * s, 1.2 * s, -0.12 * s), Basis(Vector3.RIGHT, -0.3)), Vector3(0.1, 0.35, 0.03) * s, CINNABAR)
	for x in [-0.09, 0.09]:
		m.box(sub(xf, Vector3(x * s, 1.68 * s, -0.24 * s)), Vector3(0.05, 0.05, 0.03) * s, INKY, false, false)
	m.prism(sub(xf, Vector3(0, 1.6 * s, -0.24 * s), Basis(Vector3.RIGHT, -PI / 2.0)), 0.045 * s, 0.0, 0.2 * s, 5, Color("#F07A2A"))
	for k in 3:
		m.box(sub(xf, Vector3(0, (1.0 + k * 0.13) * s, -0.35 * s)), Vector3(0.05, 0.05, 0.03) * s, INKY, false, false)
	m.prism(sub(xf, Vector3(0, 1.82 * s, 0)), 0.2 * s, 0.2 * s, 0.03 * s, 10, INKY)
	m.prism(sub(xf, Vector3(0, 1.84 * s, 0)), 0.13 * s, 0.13 * s, 0.25 * s, 10, INKY)

## A wrapped gift with a ribbon and a bow.
static func gift(m: Mesher, xf: Transform3D, seed: int) -> void:
	var r := _rng(seed)
	var wraps := [Color("#C8202A"), Color("#2E7A4A"), Color("#3A6AC8"), Color("#E3A82F")]
	var ribbon := [Color("#FFD35A"), Color("#FFFFFF"), Color("#C8202A")]
	var size := Vector3(r.randf_range(0.4, 0.7), r.randf_range(0.3, 0.6), r.randf_range(0.4, 0.7))
	var w: Color = wraps[r.randi() % wraps.size()]
	var rb: Color = ribbon[r.randi() % ribbon.size()]
	var at := sub(xf, Vector3(0, size.y / 2.0, 0))
	m.box(at, size, w)
	m.box(at, Vector3(size.x + 0.02, size.y + 0.02, 0.08), rb, false, false)
	m.box(at, Vector3(0.08, size.y + 0.02, size.z + 0.02), rb, false, false)
	for a in [-0.6, 0.6]:
		m.blob(sub(xf, Vector3(sin(a) * 0.08, size.y + 0.06, 0), Basis().scaled(Vector3(1.0, 0.6, 0.5))), 0.08, rb, 0.1, seed)

## The shared sun-drop mesh: a small gold sun disc with the four glowing
## petals of the k'in glyph on both faces.
static func coin_mesh() -> ArrayMesh:
	var m := Mesher.new()
	var upright := Basis(Vector3.RIGHT, PI / 2.0)
	m.prism(Transform3D(upright, Vector3(0, 0, -0.06)), 0.32, 0.32, 0.12, 16, Color("#FF9A12"), true)
	# Both faces are visible as a drop spins. The inset and petals only
	# need their front surfaces, with no concealed sides or extra backs.
	for face in [-1.0, 1.0]:
		var n: Vector3 = Vector3.BACK * face
		var center := n * 0.064
		for i in 16:
			var a := TAU * i / 16.0
			var b := TAU * (i + 1) / 16.0
			m.decal(center, center + Vector3(cos(a), sin(a), 0) * 0.275,
					center + Vector3(cos(b), sin(b), 0) * 0.275, center, Color("#FFCE32"), true, n)
		for k in 4:
			var a := PI / 4.0 + k * PI / 2.0
			var u := Vector3(cos(a), sin(a), 0)
			var v := Vector3(-sin(a), cos(a), 0) * 0.047
			var p := n * 0.074 + u * 0.13
			u *= 0.09
			m.decal(p - u - v, p - u + v, p + u + v, p + u - v, Color("#FFFADE"), true, n)
	return m.commit()
