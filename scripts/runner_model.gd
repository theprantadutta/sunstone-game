class_name RunnerModel
extends Node3D
## A runner: a cute cartoon character — big round head, big shiny eyes, a
## smile, rosy cheeks, chunky hair and hat, a short rounded body, mitten hands
## and big shoes — all smooth toon shapes with the codex ink line. Real joints
## (hips, knees, shoulders, elbows, head) drive a procedural run / jump /
## slide / fall / idle cycle. Faces -Z; his right hand (+X) carries the
## Sunstone.
##
## Who they are comes from [look] (face, hair, headwear, build) and what they
## wear from [palette] (outfit colours, the Sunstone's hue): a new character
## is data (see Themes), not code. Set both before adding to the tree.
##
## Joint sign convention (rotation.x): positive swings a hanging limb FORWARD
## (toward -Z). Knees only fold back and elbows only fold forward.

## The explorer, and the fallback for any key a look leaves out.
## hair: "tuft", "bob", "ponytail", "buns", "curly", "none"
## hat: "fedora", "cap", "beanie", "santa", "crown", "band", "none"
## mouth: "smile", "grin", "o"
const DEFAULT_LOOK := {
	"skin": Color("#E8A97C"), "hair": "tuft", "hair_col": Color("#3A2416"),
	"eyes": Color("#7A4A26"), "hat": "fedora", "mouth": "smile",
	"build": 1.0, "fem": false, "blush": true, "freckles": false,
}

const SHIRT := Color("#23AC94") # jade
const SCARF := Color("#D2402F") # cinnabar
const TROUSERS := Color("#D8C49A")
const SHOE := Color("#5A3622")
const HAT := Color("#9A6638")
const HAT_BAND := Color("#3FA7B5") # Maya blue
const PACK := Color("#8A5630")
const STRAP := Color("#4A2E1C")
const EYE_WHITE := Color("#FFFFFF")
const DARK := Color("#21160F")
const BLUSH := Color("#F28A8A")

const HIP_H := 0.6 ## hip height in model units (the poses were written for 0.95)
const HEAD_C := Vector3(0, 0.215, 0) ## head centre in the head joint's space
const HEAD_R := Vector3(0.205, 0.2, 0.19)

enum Pose { IDLE, RUN, JUMP, SLIDE, FALL }

var palette := {}
var look := {}

func _col(key: String, fallback: Color) -> Color:
	return palette.get(key, fallback)

func _l(key: String) -> Variant:
	return look.get(key, DEFAULT_LOOK[key])

var pose := Pose.IDLE
## 0..1: how high he holds the Sunstone (1 while it blazes).
var raise := 0.0
var _phase := 0.0
var _fall_t := 0.0
var _hold_up := 0.0 # idle: the Sunstone raised overhead
var _last_pose := Pose.IDLE
var _since_change := 1.0
var _pose_now := PackedFloat32Array()
var _squash := 0.0
var _blink_t := 2.0
var _look_t := 0.0

var _body: Node3D
var _torso: Node3D
var _head: Node3D
var _eyes: Node3D
var _lids: Node3D
var _stone: Node3D
## The rigid hat, pack, face and arms stay separate for costume swaps.
## The trousers and scarf deform over joints. Both use one skeleton at the
## pelvis, with an extra spine transform carrying the scarf through a slide.
class ClothRig extends Skeleton3D:
	const LEG := 3 # thigh, shin, boot on each side
	const SPINE := 6
	const TAIL := 7
	const KNOT := Vector3(-0.14, 0.41, 0.12)
	const LINK := 0.13
	const SEGMENT := 0.27

	func _bone(label: String, parent: int, pos: Vector3) -> void:
		var index := add_bone(label)
		set_bone_parent(index, parent)
		set_bone_rest(index, Transform3D(Basis.IDENTITY, pos))
		reset_bone_pose(index)

	func build_skeleton(width: float) -> void:
		for side in [-1, 1]:
			var suffix := ".L" if side < 0 else ".R"
			_bone("Thigh" + suffix, -1, Vector3(side * width, -0.02, 0))
			_bone("Shin" + suffix, get_bone_count() - 1, Vector3.DOWN * SEGMENT)
			_bone("Boot" + suffix, get_bone_count() - 1, Vector3.DOWN * SEGMENT)
		_bone("Spine", -1, Vector3.ZERO)
		_bone("Knot", SPINE, KNOT)
		for i in range(1, 4):
			_bone("Tail%d" % i, TAIL + i - 1, Vector3.BACK * LINK)

	func bend(i: int, hip: float, knee: float, ankle: float) -> void:
		set_bone_pose_rotation(i * LEG, Quaternion(Vector3.RIGHT, hip))
		set_bone_pose_rotation(i * LEG + 1, Quaternion(Vector3.RIGHT, knee))
		set_bone_pose_rotation(i * LEG + 2, Quaternion(Vector3.RIGHT, ankle))

	func stream(spine: Transform3D, pitch: float, yaw: float, wind: float, t: float) -> void:
		set_bone_pose(SPINE, spine)
		set_bone_pose_rotation(TAIL, Quaternion.from_euler(Vector3(pitch, yaw, 0)))
		for i in range(1, 4):
			var phase := 12.0 * t - i * 1.15
			var ripple := 0.045 + wind * 0.21
			set_bone_pose_rotation(TAIL + i, Quaternion.from_euler(
				Vector3(ripple * sin(phase), ripple * 0.55 * cos(phase), 0.09 * sin(phase * 0.5))))

	## Positions are in bind space. Each vertex follows at most two adjacent
	## bones. Leave shoes rigid and feather the bend across the kneecap.
	static func bind_mesh(m: Mesher, tail: bool) -> ArrayMesh:
		var surfaces := m.bake()
		for surface in surfaces:
			if surface.is_empty():
				continue
			var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
			var bones := PackedInt32Array()
			var weights := PackedFloat32Array()
			bones.resize(vertices.size() * 4)
			weights.resize(bones.size())
			for j in vertices.size():
				var p := vertices[j]
				var first: int
				var blend: float
				if tail:
					var u := clampf((p.z - KNOT.z) / LINK, 0.0, 3.0)
					first = TAIL + mini(floori(u), 2)
					blend = u - (first - TAIL)
				else:
					first = 0 if p.x < 0.0 else LEG
					blend = smoothstep(0.21, 0.36, -p.y)
					if p.y < -0.455:
						first += 1
						blend = 1.0
				bones[j * 4] = first
				bones[j * 4 + 1] = first + 1
				weights[j * 4] = 1.0 - blend
				weights[j * 4 + 1] = blend
			surface[Mesh.ARRAY_BONES] = bones
			surface[Mesh.ARRAY_WEIGHTS] = weights
		return Mesher.from_arrays(surfaces)

var _rig: ClothRig
var _hips := Vector2.ZERO
var _knees := Vector2.ZERO
var _wind := 0.0
var _flight := 0.0
var _sh_l: Node3D
var _sh_r: Node3D
var _el_l: Node3D
var _el_r: Node3D

func _ready() -> void:
	var skin: Color = _l("skin")
	var build: float = _l("build")
	_body = _joint(self, Vector3(0, HIP_H, 0))

	# The cuffs end above the boots. Keep the left and right silhouettes
	# separate in bind space so they can share the mesh across costumes.
	_rig = ClothRig.new()
	_body.add_child(_rig)
	var width := maxf(0.099, 0.099 * build)
	_rig.build_skeleton(width)
	var pants := _col("trousers", TROUSERS)
	var shoe := _col("shoe", SHOE)
	_part(_rig, _key("legs", [pants, shoe, build]), func(m: Mesher):
		for side in [-1, 1]:
			var root := Vector3(width * side, 0, 0)
			var rows := []
			for profile in [Vector2(0, 0.055), Vector2(0.06, 0.077), Vector2(0.14, 0.079),
					Vector2(0.21, 0.069), Vector2(0.26, 0.061), Vector2(0.29, 0.062),
					Vector2(0.32, 0.061), Vector2(0.37, 0.066), Vector2(0.44, 0.059), Vector2(0.49, 0.055)]:
				var ring := []
				for j in 12:
					var a := TAU * j / 12.0
					ring.append(root + Vector3(cos(a) * profile.y, -profile.x, sin(a) * profile.y * 1.1))
				rows.append(ring)
			m.smooth_grid(rows, pants, root + Vector3.DOWN * 0.22)
			m.prism(Models.at(root + Vector3.DOWN * 0.451), 0.072, 0.074, 0.049, 12, pants.darkened(0.15), false, Color.TRANSPARENT, false)
			var boot := root + Vector3.DOWN * 0.56
			m.prism(Models.at(boot), 0.081, 0.073, 0.10, 12, shoe.darkened(0.19))
			m.ellipsoid(Models.at(boot + Vector3(0, 0.019, -0.045)), Vector3(0.096, 0.083, 0.15), shoe, 6, 12)
			m.ellipsoid(Models.at(boot + Vector3(0, -0.044, -0.046)), Vector3(0.098, 0.025, 0.153), Color("#FFEDC3"), 4, 12, false)
			for k in 2:
				m.box(Models.at(boot + Vector3(0, 0.084 - k * 0.008, -0.07 - k * 0.036), Basis(Vector3.RIGHT, -0.2)), Vector3(0.09, 0.012, 0.015), Models.OCHRE, false, false))

	# --- torso ---
	_torso = _joint(_body, Vector3.ZERO)
	_part(_torso, _key("torso", [_col("shirt", SHIRT), _col("trousers", TROUSERS), _col("pack", PACK), _col("scarf", SCARF), build]), func(m: Mesher):
		var shirt := _col("shirt", SHIRT)
		var w := build
		m.ellipsoid(Models.at(Vector3(0, 0.0, 0)), Vector3(0.15 * w, 0.1, 0.12), _col("trousers", TROUSERS), 6, 12)
		# A tucked waist, rounded chest and shoulders following the arm sockets.
		var rings := []
		for section in [Vector3(0.11, -0.01, 0.09), Vector3(0.15, 0.05, 0.119),
				Vector3(0.169, 0.17, 0.139), Vector3(0.188, 0.32, 0.143),
				Vector3(0.171, 0.38, 0.13), Vector3(0.105, 0.432, 0.081)]:
			var ring := []
			for i in 14:
				var a := TAU * i / 14.0
				ring.append(Vector3(cos(a) * section.x * w, section.y, sin(a) * section.z))
			rings.append(ring)
		m.smooth_grid(rings, shirt, Vector3(0, 0.22, 0))
		m.ellipsoid(Models.at(Vector3(0, 0.03, 0)), Vector3(0.175 * w, 0.03, 0.135), STRAP, 3, 14) # belt
		m.ellipsoid(Models.at(Vector3(0, 0.035, -0.132)), Vector3(0.044, 0.034, 0.012), Models.GOLD, 3, 8, false) # buckle
		# A big rounded pack with a bedroll on top.
		var pack := _col("pack", PACK)
		m.ellipsoid(Models.at(Vector3(0, 0.24, 0.15)), Vector3(0.135, 0.15, 0.075), pack, 6, 10)
		m.ellipsoid(Models.at(Vector3(0, 0.34, 0.165)), Vector3(0.13, 0.04, 0.07), pack.darkened(0.25), 4, 10)
		m.capsule(Models.at(Vector3(-0.17, 0.42, 0.15), Basis(Vector3.FORWARD, PI / 2.0)), 0.045, 0.045, 0.34, Color("#5E8A44"), 8)
		for x in [-0.08, 0.08]:
			m.box(Models.at(Vector3(x, 0.236, -0.123), Basis(Vector3.RIGHT, -0.056)), Vector3(0.041, 0.333, 0.027), STRAP, false, false)
			m.box(Models.at(Vector3(x, 0.13, -0.134), Basis(Vector3.RIGHT, -0.09)), Vector3(0.02, 0.112, 0.012), pack, false, false)
			m.box(Models.at(Vector3(x, 0.255, -0.153)), Vector3(0.049, 0.024, 0.015), Models.GOLD, false, false)
		# A sun clasp on the pack reads from the chase camera.
		m.ellipsoid(Models.at(Vector3(0, 0.265, 0.224)), Vector3(0.069, 0.069, 0.014), Models.GOLD, 4, 12, false)
		Models.kin_decal(m, Vector3(0, 0.265, 0.228), 0.05, Vector3.RIGHT, Vector3.UP, STRAP)
		# The scarf, a fat roll round the neck with a tail flying behind.
		var sc := _col("scarf", SCARF)
		m.ellipsoid(Models.at(Vector3(0, 0.423, 0)), Vector3(0.167, 0.061, 0.153), sc, 5, 14)
		# Folded neckerchief, with a warm edge and a brass slide.
		m.ellipsoid(Models.at(Vector3(0, 0.367, -0.128), Basis(Vector3.FORWARD, 0.13)), Vector3(0.114, 0.08, 0.036), sc, 5, 12, false)
		m.ellipsoid(Models.at(Vector3(0.012, 0.3, -0.152)), Vector3(0.032, 0.028, 0.012), Models.GOLD, 4, 10, false)
		for side in [-1, 1]:
			var pouch := Models.at(Vector3(side * 0.158, 0.049, -0.015), Basis(Vector3.BACK, -side * 0.12))
			m.ellipsoid(pouch, Vector3(0.047, 0.061, 0.067), pack, 4, 10)
			m.ellipsoid(pouch.translated_local(Vector3(0, 0.017, -0.05)), Vector3(0.039, 0.017, 0.024), Models.GOLD, 3, 8, false)
		m.ellipsoid(Models.at(Vector3(-0.137, 0.412, 0.105)), Vector3(0.065, 0.055, 0.065), sc, 4, 9))
	_part(_rig, _key("scarf", [_col("scarf", SCARF)]), func(m: Mesher):
		var cloth := _col("scarf", SCARF)
		for i in 2:
			var xf := Models.at(ClothRig.KNOT, Basis(Vector3.UP, -0.56 + 0.38 * i) * Basis(Vector3.RIGHT, 0.21 * i))
			var length := 0.51 - i * 0.13
			var rows := []
			for j in 13:
				var u := j / 12.0
				var ring := []
				for k in 8:
					var a := TAU * k / 8.0
					var tip := 0.048 * absf(cos(a)) if j == 12 else 0.0
					ring.append(xf * Vector3((0.064 - u * 0.015) * cos(a), 0.017 * sin(a), length * u + tip))
				rows.append(ring)
			m.smooth_grid(rows, cloth, xf * Vector3.BACK * length * 0.5)
			for z in [0.82, 0.91]:
				m.box(Models.sub(xf, Vector3(0, 0, length * z)), Vector3(0.102, 0.037, 0.018), Models.GOLD, false, false), true)

	# --- head ---
	_head = _joint(_torso, Vector3(0, 0.43, 0))
	_head.scale = Vector3.ONE * 1.27
	_part(_head, _key("head", [str(look), _col("hat", HAT), _col("band", HAT_BAND)]), func(m: Mesher): _build_head(m))
	_eyes = _joint(_head, Vector3.UP * EYE_Y)
	_part(_eyes, _key("eyes", [_l("eyes"), _l("fem")]), _build_eyes)
	_lids = _joint(_head, Vector3.ZERO)
	_part(_lids, "lids", func(m: Mesher):
		for side in [-1, 1]:
			var closed := _on_face(0.54, side * 0.36, 0.006)
			m.ellipsoid(closed, Vector3(0.043, 0.006, 0.005), DARK, 3, 10, false))
	_lids.visible = false

	# --- arms ---
	var shoulders: Array[Node3D] = []
	var elbows: Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var sh := _joint(_torso, Vector3(0.19 * side * build, 0.36, 0))
		_part(sh, _key("upper", [_col("shirt", SHIRT)]), func(m: Mesher):
			m.capsule(Models.at(Vector3(0, -0.2, 0)), 0.054, 0.066, 0.22, _col("shirt", SHIRT)))
		var el := _joint(sh, Vector3(0, -0.18, 0))
		var holds_stone: bool = side > 0
		_part(el, _key("fore", [_col("shirt", SHIRT), skin, side, _col("gem", Models.GOLD)]), func(m: Mesher):
			m.capsule(Models.at(Vector3(0, -0.17, 0)), 0.04, 0.047, 0.18, skin)
			m.prism(Models.at(Vector3(0, -0.153, 0)), 0.055, 0.053, 0.061, 12, STRAP)
			m.prism(Models.at(Vector3(0, -0.13, 0)), 0.056, 0.055, 0.016, 12, Models.GOLD, false, Color.TRANSPARENT, false)
			m.ellipsoid(Models.at(Vector3(0, -0.2, -0.01)), Vector3(0.058, 0.062, 0.055), skin, 6, 10) # mitten hand
			m.ellipsoid(Models.at(Vector3(-side * 0.045, -0.18, -0.03)), Vector3(0.022, 0.03, 0.022), skin, 4, 8) # thumb
			if holds_stone:
				m.blob(Models.at(Vector3(0, -0.27, -0.05)), 0.075, _col("gem", Models.GOLD), 0.1, 11, true))
		if holds_stone:
			_stone = _joint(el, Vector3(0, -0.27, -0.05))
		shoulders.append(sh)
		elbows.append(el)
	_sh_l = shoulders[0]; _sh_r = shoulders[1]
	_el_l = elbows[0]; _el_r = elbows[1]

## Where the Sunstone is, in the world.
func stone_global() -> Vector3:
	return _stone.global_position if _stone else global_position + Vector3(0, 1.2, 0)

# ----------------------------------------------------------------- head ---

## A point on the head: [t] from the crown (0) to the chin (1), [phi] round
## from the face (0) toward his right (+). [out] lifts it off the skin.
func _head_point(t: float, phi: float, out := 0.0) -> Vector3:
	var a := t * PI
	var ring := sin(a)
	var front := maxf(cos(phi), 0.0)
	# Round, with soft full cheeks and a small rounded chin.
	var cheeks := 1.0 + 0.06 * exp(-pow((t - 0.66) / 0.12, 2.0))
	var chin := 1.0 - 0.18 * smoothstep(0.75, 1.0, t) * front
	var p := Vector3(sin(phi) * ring * HEAD_R.x * cheeks * chin, cos(a) * HEAD_R.y, -cos(phi) * ring * HEAD_R.z * (1.0 - 0.06 * front))
	var n := Vector3(p.x / HEAD_R.x, p.y / HEAD_R.y, p.z / HEAD_R.z).normalized()
	return HEAD_C + p + n * out

## A transform on the face at ([t], [phi]): +X toward his right, +Y up the
## face, and -Z out of the skin (so ellipsoids placed here lie on the face
## and boxes face outward, as everywhere else).
func _on_face(t: float, phi: float, out := 0.0) -> Transform3D:
	var p := _head_point(t, phi, out)
	var outward := (_head_point(t, phi, 0.01) - _head_point(t, phi, 0.0)).normalized()
	var east := (_head_point(t, phi + 0.05) - _head_point(t, phi - 0.05)).normalized()
	var x := (east - outward * east.dot(outward)).normalized()
	var up := x.cross(outward).normalized()
	return Transform3D(Basis(x, up, -outward), p)

const EYE_Y := 0.196
func _build_eyes(m: Mesher) -> void:
	var fem: bool = _l("fem")
	# Eyes: big and shiny — white, a large dark iris, two highlights.
	var eye_col: Color = _l("eyes")
	for side in [-1.0, 1.0]:
		var xf := _on_face(0.53, side * 0.36, 0.004)
		xf.origin.y -= EYE_Y
		# A tapered lash line above a dark limbal ring. Two unlit glints keep
		# the eyes readable even when the hat and the sun are behind him.
		var iris := xf.translated_local(Vector3(-side * 0.004, -0.003, -0.012))
		m.ellipsoid(xf.translated_local(Vector3(0, 0.006, 0.001)), Vector3(0.055, 0.062, 0.011), DARK, 6, 16, false)
		m.ellipsoid(xf, Vector3(0.054, 0.06, 0.014), EYE_WHITE, 7, 16, false)
		m.ellipsoid(iris, Vector3(0.041, 0.051, 0.009), DARK, 6, 16, false)
		m.ellipsoid(iris.translated_local(Vector3(0, -0.005, -0.004)), Vector3(0.037, 0.044, 0.009), eye_col.lightened(0.1), 6, 16, false)
		m.ellipsoid(iris.translated_local(Vector3(0, 0.005, -0.01)), Vector3(0.03, 0.037, 0.007), Color("#160E24"), 5, 14, false)
		m.ellipsoid(iris.translated_local(Vector3(0.013, 0.02, -0.018)), Vector3(0.013, 0.014, 0.004), Color.WHITE, 4, 10, false, true)
		m.ellipsoid(iris.translated_local(Vector3(-0.015, -0.017, -0.017)), Vector3(0.006, 0.006, 0.003), Color("#FFE5B3"), 3, 8, false, true)
		if fem:
			# Lashes: three little strokes at the outer corner.
			for k in 3:
				var a: float = side * (0.6 + k * 0.35)
				m.box(xf.translated_local(Vector3(side * 0.038, 0.035 - k * 0.012, -0.006)) * Transform3D(Basis(Vector3.BACK, a)), Vector3(0.022, 0.006, 0.004), DARK, false, false)

func _build_head(m: Mesher) -> void:
	var skin: Color = _l("skin")
	var hair_col: Color = _l("hair_col")
	var rows := []
	for k in 17:
		var ring := []
		for j in 24:
			ring.append(_head_point(k / 16.0, TAU * j / 24.0))
		rows.append(ring)
	m.smooth_grid(rows, skin, HEAD_C)
	m.capsule(Models.at(Vector3(0, -0.04, 0.0)), 0.06, 0.06, 0.1, skin.darkened(0.05), 8, false) # neck
	for side in [-1.0, 1.0]:
		var e := _head_point(0.56, side * (PI / 2.0 - 0.05), 0.0)
		m.ellipsoid(Models.at(e, Basis(Vector3.UP, side * 0.25)), Vector3(0.026, 0.045, 0.035), skin.darkened(0.04), 4, 8)
	for side in [-1.0, 1.0]:
		# Brows: chunky little arcs.
		var bx := _on_face(0.385, side * 0.39, 0.009)
		m.ellipsoid(bx * Transform3D(Basis(Vector3.BACK, side * 0.085)), Vector3(0.042, 0.011, 0.008), hair_col.darkened(0.15), 4, 10, false)
		if _l("blush"):
			m.ellipsoid(_on_face(0.67, side * 0.58, 0.002), Vector3(0.038, 0.018, 0.005), skin.lerp(BLUSH, 0.60), 4, 12, false)
		if _l("freckles"):
			for k in 3:
				m.ellipsoid(_on_face(0.64 + (k % 2) * 0.03, side * (0.42 + k * 0.08), 0.003), Vector3(0.005, 0.005, 0.002), skin.darkened(0.3), 2, 6, false)
	# A small button nose.
	m.ellipsoid(_on_face(0.63, 0.0, 0.004), Vector3(0.019, 0.014, 0.012), skin.lerp(Color("#E06C40"), 0.25), 4, 10, false)
	# The mouth.
	var lip := Color("#8E3B32")
	match _l("mouth"):
		"grin":
			_smile(m, 0.72, 0.3, 0.035, 0.012, lip)
			m.ellipsoid(_on_face(0.745, 0.0, 0.003), Vector3(0.045, 0.018, 0.004), Color("#5A1E18"), 3, 10, false)
			m.ellipsoid(_on_face(0.735, 0.0, 0.005), Vector3(0.036, 0.008, 0.003), Color.WHITE, 2, 8, false)
		"o":
			m.ellipsoid(_on_face(0.75, 0.0, 0.003), Vector3(0.018, 0.022, 0.004), Color("#5A1E18"), 3, 10, false)
		_:
			_smile(m, 0.744, 0.335, 0.042, 0.011, Color("#71232B"))
			for side in [-1, 1]:
				m.ellipsoid(_on_face(0.702, side * 0.335, 0.005), Vector3(0.009, 0.006, 0.006), lip, 3, 6, false)
	_build_hair(m, hair_col)
	_build_hat(m)

## A curved smile across the face: [t] its height, [half] how far round it
## reaches (radians), [curve] how much the corners lift, [w] its thickness.
func _smile(m: Mesher, t: float, half: float, curve: float, w: float, col: Color) -> void:
	var n := 7
	for k in n:
		var u0 := lerpf(-1.0, 1.0, float(k) / n)
		var u1 := lerpf(-1.0, 1.0, float(k + 1) / n)
		var a := _head_point(t - curve * u0 * u0, u0 * half, 0.004)
		var b := _head_point(t - curve * u1 * u1, u1 * half, 0.004)
		var mid := (a + b) / 2.0
		var dir := b - a
		var outward := (mid - HEAD_C).normalized()
		var basis := Basis(dir.normalized(), outward.cross(dir).normalized(), -outward)
		m.box(Transform3D(basis.orthonormalized(), mid), Vector3(dir.length() * 1.15, w, 0.006), col, false, false)

## Hair: a soft cap over the skull with chunky bangs, plus the style's extra.
func _build_hair(m: Mesher, col: Color) -> void:
	var style: String = _l("hair")
	if style == "none":
		return
	var rows := []
	for k in 8:
		var ring := []
		for j in 18:
			var phi := TAU * j / 18.0
			var back := (1.0 - cos(phi)) / 2.0
			var tmax := lerpf(0.3, 0.74 if style != "bob" else 0.8, back * back * (3.0 - 2.0 * back))
			ring.append(_head_point(tmax * k / 7.0, phi, 0.018 + 0.02 * (1.0 - k / 7.0)))
		rows.append(ring)
	m.smooth_grid(rows, col, HEAD_C)
	# Locks wrapping the temples and nape break up the back silhouette.
	for side in [-1, 1]:
		for j in 5:
			var lock := _on_face(0.44 + j * 0.056, side * (1.12 + j * 0.43), 0.014)
			lock.basis *= Basis(Vector3.BACK, side * 0.48)
			m.ellipsoid(lock, Vector3(0.051, 0.072, 0.029), col.lightened(0.022 * (j % 3)), 4, 9, false)
			m.ellipsoid(lock.translated_local(Vector3(0.012, 0.006, -0.026)), Vector3(0.005, 0.039, 0.003), col.lightened(0.13), 3, 6, false)
	# Bangs: a few fat locks over the forehead.
	for k in (0 if style == "curly" else 4):
		var phi := lerpf(-0.55, 0.55, k / 3.0)
		var p := _on_face(0.3, phi, 0.02)
		m.ellipsoid(p * Transform3D(Basis(Vector3.BACK, phi * 0.8)), Vector3(0.05, 0.045, 0.03), col, 5, 8)
	match style:
		"tuft":
			for k in 3:
				var tip := Basis(Vector3.FORWARD, (k - 1) * 0.45) * Basis(Vector3.RIGHT, -0.4)
				m.capsule(Models.at(HEAD_C + Vector3((k - 1) * 0.04, HEAD_R.y * 0.85, 0.02), tip), 0.035, 0.012, 0.12, col, 6)
		"bob":
			for side in [-1.0, 1.0]:
				m.ellipsoid(Models.at(HEAD_C + Vector3(side * 0.17, -0.06, 0.03)), Vector3(0.06, 0.11, 0.12), col, 5, 10)
		"ponytail":
			# Side locks and earrings frame the band when seen from the plaza.
			for side in [-1, 1]:
				m.ellipsoid(_on_face(0.49, side * 1.07, 0.022), Vector3(0.037, 0.099, 0.036), col, 5, 9)
				m.ellipsoid(_on_face(0.675, side * 1.41, 0.032), Vector3(0.021, 0.037, 0.016), Models.GOLD, 4, 8, false)
			m.ellipsoid(Models.at(HEAD_C + Vector3(0, 0.08, 0.2)), Vector3(0.03, 0.03, 0.03), Models.CINNABAR, 3, 8)
			m.capsule(Models.at(HEAD_C + Vector3(0, 0.07, 0.22), Basis(Vector3.RIGHT, 2.6)), 0.055, 0.025, 0.3, col, 8)
		"buns":
			for side in [-1, 1]:
				var bun := HEAD_C + Vector3(side * 0.188, 0.179, 0.046)
				m.ellipsoid(Models.at(bun), Vector3(0.098, 0.09, 0.096), col, 6, 12)
				m.ellipsoid(Models.at(bun + Vector3(-side * 0.032, -0.03, -0.074)), Vector3(0.052, 0.034, 0.03), Color("#29CDBC"), 4, 9)
				m.ellipsoid(Models.at(bun + Vector3(-side * 0.032, -0.03, -0.103)), Vector3.ONE * 0.019, Models.GOLD, 3, 7)
		"curly":
			for k in 12:
				var a := TAU * k / 12.0
				var center := HEAD_C + Vector3(sin(a) * 0.173, 0.136 + cos(a * 3.0) * 0.012, cos(a) * 0.173)
				m.ellipsoid(Models.at(center), Vector3(0.073, 0.068, 0.074), col.lightened(0.045 * (k % 2)), 5, 9)
			for k in 6:
				var a := TAU * k / 6.0
				var center := HEAD_C + Vector3(sin(a) * 0.092, 0.207, cos(a) * 0.092)
				m.ellipsoid(Models.at(center), Vector3(0.089, 0.063, 0.085), col, 4, 9)

func _build_hat(m: Mesher) -> void:
	var hat := _col("hat", HAT)
	var top := HEAD_C + Vector3(0, HEAD_R.y * 0.62, 0.01)
	var tilt := Basis(Vector3.RIGHT, -0.12)
	match _l("hat"):
		"fedora":
			var hx := Models.at(top + Vector3(0, 0.018, 0), tilt)
			m.ellipsoid(hx, Vector3(0.324, 0.027, 0.294), hat, 5, 28)
			m.ellipsoid(hx.translated_local(Vector3(0, 0.013, 0)), Vector3(0.304, 0.024, 0.273), hat.lightened(0.16), 4, 24, false)
			m.ellipsoid(hx.translated_local(Vector3(0, 0.075, 0)), Vector3(0.181, 0.115, 0.165), hat, 7, 18)
			m.ellipsoid(hx.translated_local(Vector3(0, 0.155, 0)), Vector3(0.045, 0.02, 0.09), hat.darkened(0.2), 3, 10, false) # the crease
			m.ellipsoid(hx.translated_local(Vector3(0, 0.056, 0)), Vector3(0.196, 0.044, 0.187), _col("band", HAT_BAND), 5, 22)
			m.ellipsoid(hx.translated_local(Vector3(0, 0.078, 0)), Vector3(0.188, 0.013, 0.177), Models.GOLD, 3, 20, false)
			# A jade plume held behind a sun pin, visible from both sides.
			var pin := hx.translated_local(Vector3(-0.16, 0.056, -0.075))
			var plume := pin * Transform3D(Basis(Vector3.BACK, 0.55) * Basis(Vector3.RIGHT, 0.36), Vector3.ZERO)
			m.ellipsoid(plume.translated_local(Vector3(0, 0.096, 0)), Vector3(0.043, 0.124, 0.018), Color("#28D8BD"), 5, 10)
			m.ellipsoid(plume.translated_local(Vector3(0, 0.076, -0.018)), Vector3(0.005, 0.095, 0.004), Models.JADE, 3, 6, false)
			m.ellipsoid(pin, Vector3(0.037, 0.037, 0.032), Models.GOLD, 4, 10)
		"cap":
			m.ellipsoid(Models.at(top + Vector3(0, -0.01, 0)), Vector3(0.215, 0.13, 0.205), hat, 6, 14)
			m.ellipsoid(Models.at(top + Vector3(0, -0.03, -0.2), Basis(Vector3.RIGHT, 0.15)), Vector3(0.15, 0.018, 0.12), hat.darkened(0.15), 3, 12)
		"beanie":
			m.ellipsoid(Models.at(top + Vector3(0, -0.02, 0)), Vector3(0.22, 0.15, 0.21), hat, 6, 14)
			m.ellipsoid(Models.at(top + Vector3(0, -0.07, 0)), Vector3(0.225, 0.04, 0.215), _col("band", HAT_BAND), 3, 14)
			m.ellipsoid(Models.at(top + Vector3(0, 0.15, 0)), Vector3(0.05, 0.05, 0.05), Color.WHITE, 4, 8)
		"santa":
			m.ellipsoid(Models.at(top + Vector3(0, -0.025, 0)), Vector3(0.244, 0.055, 0.236), Color.WHITE, 6, 18)
			var wool := Color("#D91E39")
			var cap := []
			for section in [Vector3(0.0, -0.026, 0.224), Vector3(0.0, 0.054, 0.214),
					Vector3(-0.018, 0.113, 0.185), Vector3(-0.078, 0.166, 0.135),
					Vector3(-0.158, 0.19, 0.074), Vector3(-0.24, 0.131, 0.028)]:
				var ring := []
				for i in 18:
					var a := TAU * i / 18
					ring.append(top + Vector3(section.x + section.z * cos(a), section.y, section.z * sin(a)))
				cap.append(ring)
			m.smooth_grid(cap, wool, top + Vector3(0, 0.04, 0))
			m.ellipsoid(Models.at(top + Vector3(-0.243, 0.108, 0)), Vector3.ONE * 0.064, Color.WHITE, 5, 10)
		"band":
			m.ellipsoid(Models.at(HEAD_C + Vector3(0, HEAD_R.y * 0.45, 0)), Vector3(HEAD_R.x * 1.08, 0.025, HEAD_R.z * 1.08), _col("band", HAT_BAND), 3, 16)
		"crown":
			# A quetzal-feather crown: a jade band with a gold jewel and a fan of
			# long green, blue and red plumes.
			var band_y := HEAD_C + Vector3(0, HEAD_R.y * 0.42, 0)
			m.ellipsoid(Models.at(band_y), Vector3(HEAD_R.x * 1.1, 0.04, HEAD_R.z * 1.1), Color("#2FA07A"), 3, 18)
			m.ellipsoid(Models.at(band_y + Vector3(0, 0.0, -HEAD_R.z * 1.1)), Vector3(0.04, 0.04, 0.02), Models.GOLD, 3, 8)
			var plumes := [Color("#1F8A5A"), Color("#3FA7B5"), Color("#2FB86A"), Color("#D2402F"), Color("#2FB86A"), Color("#3FA7B5"), Color("#1F8A5A")]
			for k in plumes.size():
				var a := lerpf(-1.0, 1.0, k / 6.0)
				var ptilt := Basis(Vector3.FORWARD, -a * 0.6) * Basis(Vector3.RIGHT, 0.35)
				m.capsule(Models.at(band_y + Vector3(a * 0.12, 0.02, 0.06), ptilt), 0.03, 0.012, 0.42 - absf(a) * 0.12, plumes[k], 6)

func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.position = pos
	parent.add_child(j)
	return j

## Built meshes, keyed by part and by every look/outfit value that part
## uses. Trying on a hat rebuilds only the head; trying it on again is free.
static var _meshes := {}

func _part(parent: Node3D, key: String, build: Callable, tail := false) -> void:
	if not _meshes.has(key):
		var m := Mesher.new()
		m.soft = true
		build.call(m)
		_meshes[key] = ClothRig.bind_mesh(m, tail) if parent == _rig else m.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent == _rig:
		mi.skeleton = NodePath("..")
		mi.skin = _rig.create_skin_from_rest_transforms()
	parent.add_child(mi)

func _key(part: String, colors: Array) -> String:
	var k := part
	for c in colors:
		k += "|" + (c.to_html() if c is Color else str(c))
	return k

func start_fall() -> void:
	pose = Pose.FALL
	_fall_t = 0.0

## A quick knee-bend when he touches down from a jump.
func land() -> void:
	_squash = 1.0

## Advances the animation. [run_speed] (units/s) sets the stride rate.
func animate(delta: float, run_speed: float, vertical_speed := 0.0) -> void:
	_flight = clampf(vertical_speed / 8.0, -1.0, 1.0)
	_wind = lerpf(_wind, clampf(run_speed / 10.0, 0.0, 1.0), 1.0 - exp(-9.0 * delta))
	if pose != _last_pose:
		_last_pose = pose
		_since_change = 0.0
	_since_change += delta
	var t := _target(delta, run_speed)
	var k := lerpf(1.0 - exp(-22.0 * delta), 1.0, smoothstep(0.08, 0.28, _since_change))
	if _pose_now.is_empty():
		_pose_now = t
	else:
		for i in t.size():
			_pose_now[i] = lerpf(_pose_now[i], t[i], k)
	_apply(_pose_now)
	# Blazing: the Sunstone held high over his head, whatever his legs do.
	if raise > 0.001 and pose != Pose.FALL:
		_sh_r.rotation.x = lerpf(_sh_r.rotation.x, 2.95, raise)
		_el_r.rotation.x = lerpf(_el_r.rotation.x, 0.12, raise)
		_torso.rotation.z = lerpf(0.0, -0.08, raise)
	# Open the carrying arm out around the hat, keeping the stone clear of the face.
	_sh_r.rotation.z = 0.12 + 0.59 * smoothstep(1.6, 2.85, _sh_r.rotation.x)
	_sh_l.rotation.z = -0.12 - 0.16 * (1.0 - _wind)
	if _squash > 0.0:
		_squash = maxf(_squash - delta * 6.0, 0.0)
		var dip := sin(_squash * PI) * 0.09
		_body.position.y -= dip
		_knees -= Vector2.ONE * dip * 3.0
		_hips += Vector2.ONE * dip * 1.5
	# Feet roll through toe-off, then level out before the next footfall.
	# The same ankle control keeps idle breathing from lifting the soles.
	var ground := pose == Pose.RUN or pose == Pose.IDLE
	for i in 2:
		var shin := _hips[i] + _knees[i]
		var roll := clampf(shin * 0.58, -1.05, 0.26)
		_rig.bend(i, _hips[i], _knees[i], roll - shin if pose != Pose.FALL else 0.0)
		if ground:
			var reach := 0.02 + 0.27 * (cos(_hips[i]) + cos(shin))
			var sole := 0.069 * cos(roll) + maxf(0.0, -sin(roll) * 0.17)
			_body.position.y = maxf(_body.position.y, reach + sole)
	var pitch := lerpf(1.08, 0.24, _wind) + 0.12 * sin(_look_t * 12.0) * _wind + _flight * 0.25
	var yaw := sin(_look_t * 6.3) * 0.16 - _torso.rotation.y
	_rig.stream(_torso.transform, pitch, yaw, _wind, _look_t)
	# Blinks, and at rest looks about.
	_blink_t -= delta
	if _blink_t <= 0.0:
		var open := smoothstep(0.016, 0.077, absf(_blink_t + 0.077))
		_eyes.scale.y = maxf(0.06, open)
		_eyes.visible = open >= 0.19
		_lids.visible = not _eyes.visible
		if _blink_t < -0.154:
			_lids.visible = false
			_blink_t = randf_range(2.2, 5.0)
	_look_t += delta
	if pose == Pose.IDLE:
		_head.rotation = Vector3(-0.06 + sin(_look_t * 0.7) * 0.05, sin(_look_t * 0.65) * 0.21 - 0.095, sin(_look_t * 0.6) * 0.05)
	else:
		_head.rotation = Vector3(0.08 if pose == Pose.RUN else 0.0, -_torso.rotation.y * 0.8, 0.0)

## The pose this frame wants, as [hip l, hip r, knee l, knee r, shoulder l,
## shoulder r, elbow l, elbow r, body y, body pitch, torso pitch, torso twist].
## Body heights were written for a hip of 0.95 and are scaled to [HIP_H].
func _target(delta: float, run_speed: float) -> PackedFloat32Array:
	match pose:
		Pose.IDLE:
			_phase += delta * 1.6
			_hold_up = minf(_hold_up + delta * 1.5, 1.0)
			return PackedFloat32Array([0.18, -0.07, 0.16, 0.04,
				-0.36 + 0.07 * sin(_phase), lerpf(0.2, 2.9, _hold_up), 0.99, lerpf(0.4, 0.1, _hold_up),
				1.0, 0.0, 0.025 + sin(_phase) * 0.028, -0.13 + 0.08 * sin(_phase * 0.5)])
		Pose.RUN:
			_hold_up = 0.0
			# Short cartoon legs take quick steps.
			var step := 1.0 + run_speed * 0.04
			var hz := minf(run_speed / (2.0 * step), 3.25)
			_phase += delta * TAU * maxf(hz, 1.4)
			var s := sin(_phase)
			var c := cos(_phase)
			# Bend the trailing knee during recovery, ahead of the hip swing.
			var kl := 0.24 + smoothstep(-0.08, 1.0, c - 0.35 * s) * 1.44
			var kr := 0.24 + smoothstep(-0.08, 1.0, -c + 0.35 * s) * 1.44
			return PackedFloat32Array([s * 0.86 + 0.21, -s * 0.86 + 0.21, kl, kr,
				-s * 0.83 - 0.16, s * 0.83 - 0.16, 1.27 - 0.16 * c, 1.27 + 0.16 * c,
				0.94 + s * s * 0.13, 0.0, -0.22, s * 0.16])
		Pose.JUMP:
			var tuck := 1.0 - _flight * _flight
			var reach := smoothstep(-0.1, 0.92, -_flight)
			return PackedFloat32Array([0.88 + 0.42 * tuck - 0.44 * reach, 0.22 + 0.48 * tuck,
				0.96 + tuck - 0.63 * reach, 1.68 - 0.96 * reach,
				1.25 + 0.82 * tuck - 1.52 * reach, 1.63 + 0.65 * tuck - 0.86 * reach,
				0.61, 0.53, 0.98, 0.0, -0.19 - 0.18 * tuck, 0.19 * _flight])
		Pose.SLIDE:
			return PackedFloat32Array([0.5, 0.25, 0.2, 0.6,
				-0.7, 1.1, 0.4, 0.9,
				0.42, 1.0, 0.0, 0.0])
		_: # FALL
			_fall_t += delta
			return PackedFloat32Array([0.4, -0.3, 0.6, 0.9,
				-2.8, -2.5, 0.2, 0.3,
				maxf(0.25, 0.95 - _fall_t * 2.5), minf(_fall_t * 5.0, 1.45), 0.0, 0.0])

func _apply(p: PackedFloat32Array) -> void:
	_hips = Vector2(p[0], p[1])
	_knees = Vector2(-p[2], -p[3])
	_sh_l.rotation.x = p[4]
	_sh_r.rotation.x = p[5]
	_el_l.rotation.x = p[6]
	_el_r.rotation.x = p[7]
	_body.position.y = p[8] * HIP_H / 0.95
	_body.rotation = Vector3(p[9], 0.0, 0.0)
	_torso.rotation = Vector3(p[10], p[11], 0.0)
