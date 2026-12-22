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
## The smile opening, brow tilt and eye spacing also shape the expression.
const DEFAULT_LOOK := {
	"skin": Color("#E8A97C"), "hair": "tuft", "hair_col": Color("#3A2416"),
	"eyes": Color("#8D4F24"), "hat": "fedora", "smile": 0.62,
	"spacing": 0.078, "brow_tilt": -0.03, "token": "compass",
	"build": 1.0, "fem": false, "blush": true, "freckles": false,
}

const Gear := preload("res://scripts/runner_gear.gd")

const SHIRT := Color("#23AC94") # jade
const SCARF := Color("#D2402F") # cinnabar
const TROUSERS := Color("#D8C49A")
const SHOE := Color("#5A3622")
const HAT := Color("#9A6638")
const HAT_BAND := Color("#3FA7B5") # Maya blue
const PACK := Color("#8A5630")
const STRAP := Color("#4A2E1C")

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
var _fall_kind := "trip" ## Falls.KINDS
var fall := PackedFloat32Array() ## this frame of the fall, all of Falls.COLS
var _stagger := 0.0 ## 1 → 0: thrown off balance by a clip
var _stagger_side := 1.0
var _hold_up := 0.0 # idle: the Sunstone raised overhead
var _last_pose := Pose.IDLE
var _since_change := 1.0
var _pose_now := PackedFloat32Array()
var _pose_from := PackedFloat32Array()
var _blend_time := 0.0
var _lead_left := true
var slide_weight := 0.0
var _squash := 0.0
var _blink_t := 2.0
var _look_t := 0.0

var _body: Node3D
var _torso: Node3D
var _head: Node3D
var _face: ShaderMaterial
var _smile_open := 0.0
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

	func bend(i: int, hip: float, knee: float, ankle: float, spread: float) -> void:
		var tilt := Quaternion(Vector3.BACK, spread if i else -spread)
		set_bone_pose_rotation(i * LEG, tilt * Quaternion(Vector3.RIGHT, hip))
		set_bone_pose_rotation(i * LEG + 1, Quaternion(Vector3.RIGHT, knee))
		set_bone_pose_rotation(i * LEG + 2, Quaternion(Vector3.RIGHT, ankle) * tilt.inverse())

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
	var width := maxf(0.112, 0.112 * build)
	_rig.build_skeleton(width)
	var pants := _col("trousers", TROUSERS)
	var shoe := _col("shoe", SHOE)
	_part(_rig, _key("legs", [pants, shoe, build, _col("scarf", SCARF)]), func(m: Mesher):
		for side in [-1, 1]:
			var root := Vector3(width * side, 0, 0)
			var rows := []
			for profile in [Vector2(0, 0.081), Vector2(0.06, 0.092), Vector2(0.14, 0.091),
					Vector2(0.21, 0.082), Vector2(0.26, 0.071), Vector2(0.29, 0.070),
					Vector2(0.32, 0.073), Vector2(0.37, 0.078), Vector2(0.44, 0.067), Vector2(0.49, 0.055)]:
				var ring := []
				for j in 12:
					var a := TAU * j / 12.0
					ring.append(root + Vector3(cos(a) * profile.y, -profile.x, sin(a) * profile.y * 1.1))
				rows.append(ring)
			m.smooth_grid(rows, pants, root + Vector3.DOWN * 0.22)
			m.ellipsoid(Models.at(root + Vector3.DOWN * 0.418), Vector3(0.085, 0.041, 0.089), pants.lightened(0.13), 5, 12, false)
			var boot := root + Vector3.DOWN * 0.56
			var trim := _col("scarf", SCARF)
			m.ellipsoid(Models.at(boot + Vector3.UP * 0.063), Vector3(0.094, 0.071, 0.097), shoe.darkened(0.21), 6, 14, false)
			m.ellipsoid(Models.at(boot + Vector3.UP * 0.092), Vector3(0.097, 0.027, 0.1), trim, 4, 14, false)
			m.ellipsoid(Models.at(boot + Vector3(0, 0.021, -0.055)), Vector3(0.109, 0.082, 0.163), shoe, 7, 16)
			m.ellipsoid(Models.at(boot + Vector3(0, -0.038, -0.055)), Vector3(0.11, 0.031, 0.165), Color("#FFEDC3"), 5, 16, false)
			m.ellipsoid(Models.at(boot + Vector3(0, 0.063, -0.096)), Vector3(0.063, 0.054, 0.067), shoe.lightened(0.15), 5, 12, false)
			for k in 3:
				m.ellipsoid(Models.at(boot + Vector3(0, 0.119 - k * 0.009, -0.079 - k * 0.027)), Vector3(0.054, 0.008, 0.009), Color("#FFE8B2"), 3, 8, false))

	# --- torso ---
	_torso = _joint(_body, Vector3.ZERO)
	_part(_torso, _key("torso", [_col("shirt", SHIRT), _col("trousers", TROUSERS), _col("pack", PACK), _col("scarf", SCARF), build, _l("token")]), func(m: Mesher):
		var shirt := _col("shirt", SHIRT)
		var w := build
		m.ellipsoid(Models.at(Vector3(0, 0.0, 0)), Vector3(0.193 * w, 0.096, 0.137), _col("trousers", TROUSERS), 6, 12)
		# A tucked waist, rounded chest and shoulders following the arm sockets.
		var rings := []
		for section in [Vector3(0.157, -0.014, 0.106), Vector3(0.19, 0.05, 0.132),
				Vector3(0.193, 0.17, 0.15), Vector3(0.204, 0.307, 0.151),
				Vector3(0.192, 0.369, 0.135), Vector3(0.112, 0.421, 0.096)]:
			var ring := []
			for i in 20:
				var a := TAU * i / 20.0
				ring.append(Vector3(cos(a) * section.x * w, section.y, sin(a) * section.z))
			rings.append(ring)
		m.smooth_grid(rings, shirt, Vector3(0, 0.22, 0))
		var pack := _col("pack", PACK)
		var sc := _col("scarf", SCARF)
		Gear.pack(m, _l("token"), pack, sc)
		m.ellipsoid(Models.at(Vector3(0, 0.041, 0)), Vector3(0.205 * w, 0.044, 0.151), STRAP, 5, 18)
		m.ellipsoid(Models.at(Vector3(0, 0.042, -0.15)), Vector3(0.05, 0.035, 0.013), Models.GOLD, 5, 14, false)
		for side in [-1, 1]:
			var strap := Models.at(Vector3(0.111 * w * side, 0.225, -0.121), Basis(Vector3.BACK, -side * 0.147))
			m.ellipsoid(strap, Vector3(0.032, 0.191, 0.026), pack.darkened(0.38), 7, 10, false)
			m.ellipsoid(strap.translated_local(Vector3(0, -0.017, -0.024)), Vector3(0.033, 0.016, 0.008), Models.GOLD, 4, 10, false)
		# A neckerchief with a folded edge that tapers to a point at the clasp.
		m.ellipsoid(Models.at(Vector3(0, 0.404, 0)), Vector3(0.168, 0.065, 0.161), sc.darkened(0.14), 6, 20)
		var folds := []
		for i in 8:
			var v := i / 7.0
			var row := []
			for j in 17:
				var u := (j - 8) / 8.0
				var corner := absf(u)
				var x := u * lerpf(0.17, 0.03, v)
				var y := lerpf(0.394, 0.214, v) + 0.068 * v * corner
				var z := -0.16 + 0.097 * u * u * (1.0 - v) - 0.017 * sin(v * PI)
				row.append(Vector3(x, y, z))
			folds.append(row)
		m.smooth_grid(folds, sc, Vector3(0, 0.31, 0), false, false)
		Gear.badge(m, Models.at(Vector3(0, 0.229, -0.174)), _l("token"), 0.037)
		for side in [-1, 1]:
			var pouch := Models.at(Vector3(side * 0.182 * w, 0.061, -0.015), Basis(Vector3.BACK, -side * 0.12))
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
	_head = _joint(_torso, Vector3(0, 0.427, -0.008))
	_head.scale = Vector3.ONE * 1.36
	_build_face()
	_part(_head, _key("head", [str(look), _col("hat", HAT), _col("band", HAT_BAND)]), _build_head)

	# --- arms ---
	var shoulders: Array[Node3D] = []
	var elbows: Array[Node3D] = []
	for side in [-1.0, 1.0]:
		var sh := _joint(_torso, Vector3(0.195 * side * build, 0.327, 0))
		_part(sh, _key("upper", [_col("shirt", SHIRT), _col("scarf", SCARF)]), func(m: Mesher):
			var shirt := _col("shirt", SHIRT)
			m.capsule(Models.at(Vector3(0, -0.198, 0)), 0.064, 0.082, 0.263, shirt, 14)
			m.ellipsoid(Models.at(Vector3(0, -0.127, 0)), Vector3(0.078, 0.036, 0.078), shirt.lightened(0.18), 5, 12, false)
			m.ellipsoid(Models.at(Vector3(0, -0.144, 0)), Vector3(0.074, 0.018, 0.074), _col("scarf", SCARF), 4, 12, false))
		var el := _joint(sh, Vector3(0, -0.18, 0))
		var holds_stone: bool = side > 0
		_part(el, _key("fore", [_col("shirt", SHIRT), skin, side, _col("gem", Models.GOLD)]), func(m: Mesher):
			m.capsule(Models.at(Vector3(0, -0.184, 0)), 0.051, 0.055, 0.234, skin, 14)
			m.ellipsoid(Models.at(Vector3(0, -0.135, 0)), Vector3(0.064, 0.043, 0.064), STRAP, 6, 12, false)
			m.ellipsoid(Models.at(Vector3(0, -0.134, 0)), Vector3(0.067, 0.021, 0.067), Models.GOLD, 4, 14, false)
			m.ellipsoid(Models.at(Vector3(0, -0.204, -0.012)), Vector3(0.067, 0.069, 0.063), skin, 7, 14)
			m.ellipsoid(Models.at(Vector3(-side * 0.048, -0.191, -0.049)), Vector3(0.031, 0.044, 0.032), skin, 5, 10, false)
			if holds_stone:
				var stone := Models.at(Vector3(0, -0.306, -0.046))
				m.ellipsoid(stone, Vector3.ONE * 0.089, _col("gem", Models.GOLD), 10, 20, true, true)
				m.ellipsoid(stone, Vector3(0.097, 0.021, 0.097), Models.GOLD, 4, 16, false)
				for z in [-1, 1]:
					var glint := stone.translated_local(Vector3(0.021, -0.04, z * 0.074))
					m.ellipsoid(glint, Vector3.ONE * 0.016, Color.WHITE, 4, 8, false, true))
		if holds_stone:
			_stone = _joint(el, Vector3(0, -0.306, -0.046))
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
	var cheeks := 1.0 + 0.086 * exp(-pow((t - 0.65) / 0.15, 2.0))
	var chin := 1.0 - 0.18 * smoothstep(0.73, 1.0, t) * front
	var p := Vector3(sin(phi) * ring * HEAD_R.x * cheeks * chin, cos(a) * HEAD_R.y, -cos(phi) * ring * HEAD_R.z)
	# Soft, wider cheeks and a low nose, formed in the same surface.
	if front > 0.0:
		p.z -= 0.030 * pow(front, 3.0) * smoothstep(0.45, 0.69, t) * (1.0 - smoothstep(0.71, 0.96, t))
		p.z -= 0.016 * exp(-pow(p.x / 0.022, 2.0) - pow((p.y + 0.058) / 0.018, 2.0))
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

## One shared sculpt for all runners. The central rings are closer together
## around the cheeks and nose. Each instance owns its expression uniforms.
func _face_mesh(compact: bool) -> ArrayMesh:
	var key := "face_run" if compact else "face"
	if not _meshes.has(key):
		var m := Mesher.new()
		m.soft = true
		var rows := []
		var levels := [0.0, 0.07, 0.14, 0.21, 0.27, 0.32, 0.36, 0.4, 0.44, 0.48, 0.52, 0.55, 0.57, 0.585, 0.595, 0.607, 0.62, 0.64, 0.67, 0.7, 0.74, 0.78, 0.82, 0.86, 0.91, 0.96, 1.0]
		if compact:
			levels = [0.0, 0.14, 0.27, 0.36, 0.44, 0.52, 0.57, 0.595, 0.62, 0.67, 0.74, 0.82, 0.91, 1.0]
		var half := 12 if compact else 22
		for t in levels:
			var ring := []
			for j in range(-half, half):
				var u := float(j) / half
				ring.append(_head_point(t, PI * u * (0.31 + 0.69 * absf(u))))
			rows.append(ring)
		m.smooth_grid(rows, Color.WHITE, HEAD_C)
		_meshes[key] = m.commit()
	return _meshes[key]

func _build_face() -> void:
	var skin: Color = _l("skin")
	var iris: Color = _l("eyes")
	var hair: Color = _l("hair_col")
	_face = ShaderMaterial.new()
	_face.shader = preload("res://scripts/runner_face.gdshader")
	_face.next_pass = Codex.outline()
	_face.set_shader_parameter("complexion", Vector3(skin.r, skin.g, skin.b))
	_face.set_shader_parameter("iris", Vector3(iris.r, iris.g, iris.b))
	_face.set_shader_parameter("brow", Vector3(hair.r, hair.g, hair.b))
	_face.set_shader_parameter("head_center", HEAD_C)
	_face.set_shader_parameter("lashes", _l("fem"))
	_face.set_shader_parameter("brim", 1.0 if _l("hat") in ["fedora", "cap"] else 0.0)
	for key in ["spacing", "brow_tilt", "freckles", "blush", "smile"]:
		_face.set_shader_parameter(key, _l(key))
	_smile_open = _l("smile")
	var face := MeshInstance3D.new()
	face.mesh = _face_mesh(false)
	if prepare_chase:
		_register_lod(face, _face_mesh(true))
	face.material_override = _face
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(face)

func _build_head(m: Mesher) -> void:
	var skin: Color = _l("skin")
	var hair_col: Color = _l("hair_col")
	m.capsule(Models.at(Vector3(0, -0.045, 0)), 0.063, 0.062, 0.113, skin.darkened(0.05), 12, false)
	for side in [-1, 1]:
		var e := _head_point(0.565, side * 1.54)
		m.ellipsoid(Models.at(e), Vector3(0.037, 0.051, 0.036), skin, 6, 12, false)
		m.ellipsoid(Models.at(e + Vector3(0.014 * side, 0.0, -0.026)), Vector3(0.019, 0.029, 0.012), skin.lerp(Color("#B14336"), 0.36), 5, 10, false)
	_build_hair(m, hair_col)
	_build_hat(m)
	Gear.headpiece(m, _l("token"), HEAD_C)

## Hair: a soft cap over the skull with chunky bangs, plus the style's extra.
func _build_hair(m: Mesher, col: Color) -> void:
	var style: String = _l("hair")
	if style == "none":
		return
	var rows := []
	var covered: bool = _l("hat") in ["fedora", "cap", "beanie", "santa"]
	var bands := 6 if m.compact else 10
	var around := 18 if m.compact else 26
	for k in bands + 1:
		var ring := []
		for j in around:
			var phi := TAU * j / around
			var back := (1.0 - cos(phi)) / 2.0
			var tmax := lerpf(0.27 if covered else 0.3, 0.74 if style != "bob" else 0.8, back * back * (3.0 - 2.0 * back))
			var t := tmax * k / bands
			var depth := 0.016 * smoothstep(0.15, 0.43, t) if covered else 0.036 - 0.02 * k / bands
			ring.append(_head_point(t, phi, depth))
		rows.append(ring)
	m.smooth_grid(rows, col, HEAD_C)
	# Locks wrapping the temples and nape break up the back silhouette.
	for side in [-1, 1]:
		for j in 5:
			var lock := _on_face(0.44 + j * 0.056, side * (1.12 + j * 0.43), 0.014)
			lock.basis *= Basis(Vector3.BACK, side * 0.48)
			m.ellipsoid(lock, Vector3(0.051, 0.072, 0.029), col.lightened(0.022 * (j % 3)), 6, 12, false)
			m.ellipsoid(lock.translated_local(Vector3(0.012, 0.006, -0.026)), Vector3(0.005, 0.039, 0.003), col.lightened(0.13), 3, 6, false)
	# A longer lock sweeps over the part, with a shorter curl at the temple.
	if _l("hat") == "fedora" or (not covered and style != "curly"):
		var fringe := 0.328 if covered else 0.306
		var sweep := -1.0 if style == "buns" else 1.0
		for section in [Vector3(-0.62, 0.53, 0.062), Vector3(0.49, 0.35, 0.085), Vector3(-0.09, -0.29, 0.095)]:
			var fringe_xf := _on_face(fringe, section.x * sweep, 0.012)
			fringe_xf.basis *= Basis(Vector3.BACK, section.y * sweep)
			m.ellipsoid(fringe_xf, Vector3(section.z, 0.027 if covered else 0.044, 0.027), col, 7, 16, false)
	# Keep high hairstyles tucked inside the hat.
	if covered and style in ["tuft", "buns", "curly"]:
		return
	match style:
		"tuft":
			for k in 3:
				var tip := Basis(Vector3.FORWARD, (k - 1) * 0.45) * Basis(Vector3.RIGHT, -0.4)
				m.capsule(Models.at(HEAD_C + Vector3((k - 1) * 0.04, HEAD_R.y * 0.85, 0.02), tip), 0.035, 0.012, 0.12, col, 6)
		"bob":
			for side in [-1.0, 1.0]:
				m.ellipsoid(Models.at(HEAD_C + Vector3(side * 0.17, -0.06, 0.03)), Vector3(0.06, 0.11, 0.12), col, 5, 10)
		"ponytail":
			# Side locks frame the band when seen from the plaza.
			for side in [-1, 1]:
				m.ellipsoid(_on_face(0.49, side * 1.07, 0.022), Vector3(0.037, 0.099, 0.036), col, 7, 14)
			m.ellipsoid(Models.at(HEAD_C + Vector3(0, 0.08, 0.2)), Vector3(0.03, 0.03, 0.03), Models.CINNABAR, 3, 8)
			m.capsule(Models.at(HEAD_C + Vector3(0, 0.07, 0.22), Basis(Vector3.RIGHT, 2.6)), 0.055, 0.025, 0.3, col, 8)
		"buns":
			for side in [-1, 1]:
				var bun := HEAD_C + Vector3(side * 0.188, 0.179, 0.046)
				m.ellipsoid(Models.at(bun), Vector3(0.098, 0.09, 0.096), col, 8, 16)
				m.ellipsoid(Models.at(bun + Vector3(-side * 0.032, -0.03, -0.074)), Vector3(0.052, 0.034, 0.03), Color("#29CDBC"), 4, 9)
				m.ellipsoid(Models.at(bun + Vector3(-side * 0.032, -0.03, -0.103)), Vector3.ONE * 0.019, Models.GOLD, 3, 7)
		"curly":
			for k in 12:
				var a := TAU * k / 12.0
				var center := HEAD_C + Vector3(sin(a) * 0.173, 0.143 + cos(a * 3.0) * 0.012, cos(a) * 0.173)
				m.ellipsoid(Models.at(center), Vector3(0.073, 0.067, 0.074), col.lightened(0.045 * (k % 2)), 7, 14)
			for k in 6:
				var a := TAU * k / 6.0
				var center := HEAD_C + Vector3(sin(a) * 0.092, 0.207, cos(a) * 0.092)
				m.ellipsoid(Models.at(center), Vector3(0.089, 0.063, 0.085), col, 6, 12)

func _build_hat(m: Mesher) -> void:
	var hat := _col("hat", HAT)
	var top := HEAD_C + Vector3(0, HEAD_R.y * 0.62, 0.01)
	var tilt := Basis(Vector3.RIGHT, -0.12)
	match _l("hat"):
		"fedora":
			var hx := Models.at(top + Vector3(0, 0.018, 0), tilt)
			m.ellipsoid(hx, Vector3(0.324, 0.027, 0.294), hat, 5, 28)
			m.ellipsoid(hx.translated_local(Vector3(0, 0.013, 0)), Vector3(0.304, 0.024, 0.273), hat.lightened(0.16), 4, 24, false)
			m.ellipsoid(hx.translated_local(Vector3(0, 0.075, 0)), Vector3(0.181, 0.115, 0.165), hat, 9, 28)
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
			top.y += 0.028
			var visor := Models.at(top + Vector3(0, -0.027, -0.175), Basis(Vector3.RIGHT, -0.09))
			m.ellipsoid(Models.at(top + Vector3(0, -0.009, 0)), Vector3(0.218, 0.133, 0.212), hat, 9, 24)
			m.ellipsoid(visor, Vector3(0.187, 0.023, 0.143), _col("band", HAT_BAND), 6, 24)
			m.ellipsoid(Models.at(top + Vector3(0, 0.133, 0)), Vector3(0.027, 0.014, 0.027), _col("band", HAT_BAND), 5, 12)
			Gear.badge(m, Models.at(top + Vector3(0, 0.032, -0.205), Basis(Vector3.RIGHT, 0.5)), _l("token"), 0.037)
		"beanie":
			top.y += 0.024
			m.ellipsoid(Models.at(top), Vector3(0.213, 0.163, 0.2), hat, 10, 24)
			m.ellipsoid(Models.at(top + Vector3(0, -0.035, 0)), Vector3(0.25, 0.061, 0.248), _col("band", HAT_BAND), 8, 26)
			m.ellipsoid(Models.at(top + Vector3(0, 0.176, 0)), Vector3.ONE * 0.061, Color.WHITE, 7, 14)
		"santa":
			m.ellipsoid(Models.at(top + Vector3(0, -0.025, 0)), Vector3(0.247, 0.056, 0.243), Color.WHITE, 8, 24)
			var wool := Color("#D91E39")
			var cap := []
			for section in [Vector3(0.0, -0.026, 0.224), Vector3(0.0, 0.054, 0.214),
					Vector3(-0.018, 0.113, 0.185), Vector3(-0.078, 0.166, 0.135),
					Vector3(-0.158, 0.19, 0.074), Vector3(-0.24, 0.131, 0.028)]:
				var ring := []
				for i in 24:
					var a := TAU * i / 24
					ring.append(top + Vector3(section.x + section.z * cos(a), section.y, section.z * sin(a)))
				cap.append(ring)
			m.smooth_grid(cap, wool, top + Vector3(0, 0.04, 0))
			m.ellipsoid(Models.at(top + Vector3(-0.243, 0.108, 0)), Vector3.ONE * 0.064, Color.WHITE, 7, 14)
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
				var ptilt := Basis(Vector3.FORWARD, a * 0.53) * Basis(Vector3.RIGHT, 0.35)
				var feather := Models.at(band_y + Vector3(a * 0.101, 0.02, 0.06), ptilt)
				var length := 0.20 - absf(a) * 0.039
				m.ellipsoid(feather.translated_local(Vector3.UP * length), Vector3(0.049, length, 0.018), plumes[k], 7, 10)
				m.ellipsoid(feather.translated_local(Vector3(0, length, -0.015)), Vector3(0.004, length * 0.75, 0.005), Models.GOLD, 4, 6, false)

func _joint(parent: Node3D, pos: Vector3) -> Node3D:
	var j := Node3D.new()
	j.position = pos
	parent.add_child(j)
	return j

## Built meshes, keyed by part and by every look/outfit value that part
## uses. Trying on a hat rebuilds only the head; trying it on again is free.
static var _meshes := {}

## Only the playable runner needs a second set of meshes, for the chase camera.
## Both use the same bones and expression material. They're built a part at a
## time (build_chase_part, on the title) or all at once when use_chase needs them.
var prepare_chase := false
var _chase_jobs: Array[Callable] = []
var _instances: Array[MeshInstance3D] = []
var _portrait: Array[ArrayMesh] = []
var _chase: Array[ArrayMesh] = []

func _register_lod(instance: MeshInstance3D, compact: ArrayMesh) -> void:
	_instances.append(instance)
	_portrait.append(instance.mesh)
	_chase.append(compact)

## Builds the next missing chase mesh; false when there are none left.
func build_chase_part() -> bool:
	if _chase_jobs.is_empty():
		return false
	_chase_jobs.pop_front().call()
	return true

func use_chase(enabled: bool) -> void:
	while enabled and build_chase_part():
		pass
	for i in _instances.size():
		_instances[i].mesh = _chase[i] if enabled else _portrait[i]

func _part_mesh(key: String, build: Callable, skinned: bool, tail: bool, compact: bool) -> ArrayMesh:
	if compact:
		key += "|chase"
	if not _meshes.has(key):
		var m := Mesher.new()
		m.soft = true
		m.compact = compact
		build.call(m)
		_meshes[key] = ClothRig.bind_mesh(m, tail) if skinned else m.commit()
	return _meshes[key]

func _part(parent: Node3D, key: String, build: Callable, tail := false) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _part_mesh(key, build, parent == _rig, tail, false)
	if prepare_chase:
		var slot := _instances.size()
		var skinned := parent == _rig
		_register_lod(mi, null)
		_chase_jobs.append(func(): _chase[slot] = _part_mesh(key, build, skinned, tail, true))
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

## Ends a run: [kind] is one of Falls.KINDS.
func start_fall(kind := "trip") -> void:
	pose = Pose.FALL
	_fall_kind = kind
	_fall_t = 0.0
	_stagger = 0.0
	fall = Falls.sample(kind, 0.0)

## Back on his feet at once, with no blend from however he was lying.
func stand(as_pose := Pose.RUN) -> void:
	pose = as_pose
	_last_pose = as_pose
	_pose_from.clear()
	_since_change = 1.0
	_stagger = 0.0
	fall.clear()

## Knocked sideways without falling: [side] is where the blow came from.
func stagger(side: float) -> void:
	_stagger = 1.0
	_stagger_side = signf(side) if side != 0.0 else 1.0

## The middle of his head, in the world.
func head_global() -> Vector3:
	return _head.global_transform * HEAD_C

## A quick knee-bend when he touches down from a jump.
func land() -> void:
	_squash = 1.0

## Advances the animation. [run_speed] (units/s) sets the stride rate.
func animate(delta: float, run_speed: float, vertical_speed := 0.0) -> void:
	_flight = clampf(vertical_speed / 8.0, -1.0, 1.0)
	_wind = lerpf(_wind, clampf(run_speed / 10.0, 0.0, 1.0), 1.0 - exp(-9.0 * delta))
	if pose != _last_pose:
		_pose_from = _pose_now.duplicate()
		_since_change = 0.0
		if pose == Pose.JUMP:
			_lead_left = sin(_phase) >= 0.0
			_squash = 0.0
			_blend_time = 0.09
		elif pose == Pose.SLIDE:
			_squash = 0.0
			_blend_time = 0.105
		elif pose == Pose.RUN and _last_pose in [Pose.SLIDE, Pose.JUMP]:
			# Resume on the landing foot, independent of time spent airborne.
			_phase = 0.55 if _lead_left else PI + 0.55
			_blend_time = 0.155 if _last_pose == Pose.SLIDE else 0.11
		else:
			_blend_time = 0.12
		_last_pose = pose
	_since_change += delta
	_pose_now = _target(delta, run_speed)
	if _since_change < _blend_time and not _pose_from.is_empty():
		var k := smoothstep(0.0, _blend_time, _since_change)
		for i in _pose_now.size():
			_pose_now[i] = lerpf(_pose_from[i], _pose_now[i], k)
	_apply(_pose_now)
	slide_weight = smoothstep(0.32, 1.26, -_torso.rotation.x)
	# Blazing: the Sunstone held high over his head, whatever his legs do.
	var lift := raise * (1.0 - slide_weight)
	if lift > 0.001 and pose != Pose.FALL:
		_sh_r.rotation.x = lerpf(_sh_r.rotation.x, 2.95, lift)
		_el_r.rotation.x = lerpf(_el_r.rotation.x, 0.12, lift)
		_torso.rotation.z = lerpf(0.0, -0.08, lift)
	# Open the carrying arm out around the hat, keeping the stone clear of the face.
	_sh_r.rotation.z = 0.12 + 0.59 * smoothstep(1.6, 2.85, _sh_r.rotation.x)
	_sh_l.rotation.z = -0.12 - 0.16 * (1.0 - _wind)
	_sh_l.rotation.z -= 0.56 * slide_weight
	_sh_r.rotation.z += 0.47 * slide_weight
	if pose == Pose.FALL:
		_sh_l.rotation.z = -0.12 - fall[Falls.SPLAY]
		_sh_r.rotation.z = 0.12 + fall[Falls.SPLAY]
	elif _stagger > 0.0:
		# Tips away from the blow, arms out for balance, and catches himself.
		_stagger = maxf(_stagger - delta * 2.4, 0.0)
		var tip := sin(_stagger * PI) * _stagger
		_torso.rotation.z += _stagger_side * 0.75 * tip
		_torso.rotation.y += _stagger_side * 0.5 * tip
		_sh_l.rotation.z -= 1.5 * tip
		_sh_r.rotation.z += 1.5 * tip
	if _squash > 0.0:
		_squash = maxf(_squash - delta * 6.0, 0.0)
		var dip := sin(_squash * PI) * 0.062
		_body.position.y -= dip
		_knees -= Vector2.ONE * dip * 3.0
		_hips += Vector2.ONE * dip * 1.5
	# Feet roll through toe-off, then level out before the next footfall.
	# The same ankle control keeps idle breathing from lifting the soles.
	var stance := 0.1 * (1.0 - _wind) if pose == Pose.IDLE else 0.0
	stance += 0.115 * slide_weight
	var ground := pose in [Pose.RUN, Pose.IDLE, Pose.SLIDE]
	for i in 2:
		var shin := _hips[i] + _knees[i]
		var roll := clampf(shin * 0.58, -1.05, 0.26)
		roll = lerpf(roll, -0.06, slide_weight)
		_rig.bend(i, _hips[i], _knees[i], roll - shin if pose != Pose.FALL else 0.0, stance)
		if ground:
			var reach := 0.02 + 0.27 * cos(stance) * (cos(_hips[i]) + cos(shin))
			var sole := 0.069 * cos(roll) + maxf(0.0, -sin(roll) * 0.17)
			_body.position.y = maxf(_body.position.y, reach + sole)
	var pitch := lerpf(1.08, 0.24, _wind) + 0.12 * sin(_look_t * 12.0) * _wind + _flight * 0.25
	# Keep the scarf streaming behind the shoulders as the chest folds.
	pitch = lerpf(pitch, -_torso.rotation.x + 0.21, slide_weight)
	var yaw := sin(_look_t * 6.3) * 0.16 - _torso.rotation.y
	_rig.stream(_torso.transform, pitch, yaw, _wind, _look_t)
	# Shut the lids over the iris, then ease them open. All four runners
	# use the same expression timing in the shop and on the road.
	var knocked_out: bool = pose == Pose.FALL and _fall_t >= float(Falls.KINDS[_fall_kind].out)
	_blink_t -= delta
	if knocked_out:
		_face.set_shader_parameter("blink", minf((_fall_t - float(Falls.KINDS[_fall_kind].out)) * 9.0, 1.0))
		_blink_t = -0.12 # opens again as soon as he's up
	elif _blink_t <= 0.0:
		_face.set_shader_parameter("blink", 1.0 - smoothstep(0.016, 0.085, absf(_blink_t + 0.085)))
		if _blink_t < -0.17:
			_blink_t = randf_range(2.2, 5.0)
	var smile: float = _l("smile")
	var want := smile if pose == Pose.IDLE else (0.92 if pose == Pose.JUMP or (pose == Pose.FALL and not knocked_out) else 0.1)
	_smile_open = lerpf(_smile_open, want, 1.0 - exp(-10.0 * delta))
	_face.set_shader_parameter("smile", _smile_open)
	var glance := sin(_look_t * 0.65) if pose == Pose.IDLE else 0.0
	_face.set_shader_parameter("gaze", Vector2(-0.004 * glance, 0.003 * sin(_look_t * 1.2)))
	_look_t += delta
	if pose == Pose.IDLE:
		_head.rotation = Vector3(-0.06 + sin(_look_t * 0.7) * 0.05, sin(_look_t * 0.65) * 0.21 - 0.095, sin(_look_t * 0.6) * 0.05)
	elif pose == Pose.FALL:
		# Dazed: the head lolls once he's down.
		var loll := 1.0 if knocked_out else 0.0
		_head.rotation = Vector3(0.05, 0.22 * loll * sin(_look_t * 1.7), 0.16 * loll * sin(_look_t * 1.3))
	else:
		_head.rotation = Vector3(lerpf(0.08, 0.21, slide_weight), -_torso.rotation.y * 0.8, -0.09 * slide_weight)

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
			# Opposite arm and knee drive together. Tuck both boots over
			# the obstacle, then open the lead knee to meet the road.
			var tuck := 1.0 - _flight * _flight
			var reach := smoothstep(0.1, 0.96, -_flight)
			var lead := 1.04 + 0.38 * tuck - 0.72 * reach
			var trail := -0.34 + 0.86 * tuck + 0.21 * reach
			var knee := 1.10 + 0.48 * tuck - 0.78 * reach
			var heel := 1.31 + 0.56 * tuck - 0.65 * reach
			var drive := 1.04 + 0.28 * tuck - 0.83 * reach
			var back := -0.94 + 0.49 * reach
			var turn := 1.0 if _lead_left else -1.0
			return PackedFloat32Array([lead if _lead_left else trail, trail if _lead_left else lead,
				knee if _lead_left else heel, heel if _lead_left else knee,
				back if _lead_left else drive, drive if _lead_left else back,
				1.02, 1.08, 0.995, 0.0, -0.18 - 0.14 * tuck, turn * (0.19 - 0.13 * reach)])
		Pose.SLIDE:
			# Knees lead, heels trail behind. The supporting arm skims the
			# road and the other protects the stone. Keep the pelvis upright.
			var settle := smoothstep(0.09, 0.25, _since_change)
			return PackedFloat32Array([1.04, 1.15, 2.59, 2.62,
				0.26, 0.01, 0.41, 0.27, 0.44 - 0.048 * settle, 0.0,
				-1.32 + 0.035 * settle, -0.16 + 0.06 * settle])
		_: # FALL
			_fall_t += delta
			fall = Falls.sample(_fall_kind, _fall_t)
			return fall.slice(0, 12)

func _apply(p: PackedFloat32Array) -> void:
	_hips = Vector2(p[0], p[1])
	_knees = Vector2(-p[2], -p[3])
	_sh_l.rotation.x = p[4]
	_sh_r.rotation.x = p[5]
	_el_l.rotation.x = p[6]
	_el_r.rotation.x = p[7]
	_body.position.y = p[8] * HIP_H / 0.95
	_body.rotation = Vector3(p[9], 0.0, 0.0)
	if pose == Pose.FALL:
		_body.rotation.y = fall[Falls.YAW]
		_body.rotation.z = fall[Falls.ROLL]
	_torso.rotation = Vector3(p[10], p[11], 0.0)
