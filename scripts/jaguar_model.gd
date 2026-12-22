class_name JaguarModel
extends Node3D
## A stone jaguar of Xibalba: a long, low cat of pale carved stone, painted
## rosettes, a Maya-blue collar, cinnabar jaws. In the dark it wakes — its eyes
## burn gold and it gallops on four jointed legs; caught in light it is stone
## again, eyes dead, frozen mid-stride. Faces -Z.

const STONE := Color("#BDB59C")
const STONE_DARK := Color("#8F8873")
const ROSETTE := Color("#3B342C")

## Held as stone by light. Set every frame by the game.
var frozen := false:
	set(v):
		if frozen == v:
			return
		frozen = v
		if _eyes:
			_eyes.visible = not v
		if _statue and _statue.visible:
			_statue.mesh = _waiting_mesh(v)

## Far down the road a waiting jaguar is only a few pixels across. Use
## one rigid mesh until it gets close or starts the crouch. The head,
## paws, collar and glowing eyes stay in the same places on both models.
var _statue: MeshInstance3D
static var _waiting := {}

static func _waiting_mesh(stone: bool) -> ArrayMesh:
	if _waiting.has(stone):
		return _waiting[stone]
	var m := Mesher.new()
	m.soft = true
	m.skip_ink = true
	m.ellipsoid(Models.at(Vector3(0, 0.72, 0.09)), Vector3(0.35, 0.32, 0.77), STONE, 5, 9)
	m.ellipsoid(Models.at(Vector3(0, 0.77, -0.43)), Vector3(0.36, 0.34, 0.38), STONE, 4, 8)
	var collar := Models.at(Vector3(0, 0.807, -0.665), Basis(Vector3.RIGHT, -1.23))
	m.prism(collar, 0.321, 0.293, 0.133, 9, Models.MAYA_BLUE)
	var head := Vector3(0, 0.94, -0.82)
	m.ellipsoid(Models.at(head + Vector3(0, 0.017, -0.133)), Vector3(0.324, 0.277, 0.272), STONE, 5, 9)
	m.ellipsoid(Models.at(head + Vector3(0, -0.09, -0.38)), Vector3(0.19, 0.09, 0.1), Models.BONE, 3, 7)
	for side in [-1.0, 1.0]:
		m.ellipsoid(Models.at(head + Vector3(side * 0.223, 0.222, -0.091)), Vector3(0.105, 0.13, 0.075), ROSETTE, 3, 6)
		var eye := _eye_frame(side).translated(head)
		m.ellipsoid(eye, Vector3(0.093, 0.084, 0.046), ROSETTE, 3, 6)
		if not stone:
			m.ellipsoid(eye.translated_local(Vector3.FORWARD * 0.031), Vector3(0.068, 0.061, 0.032), Models.GOLD, 3, 6, false, true)
		for z in [-0.5, 0.55]:
			var foot := Vector3(side * 0.2, 0, z)
			m.prism(Models.at(foot), 0.08, 0.13, 0.72, 6, STONE_DARK)
			m.ellipsoid(Models.at(foot + Vector3(0, 0.05, -0.056)), Vector3(0.117, 0.084, 0.163), STONE, 3, 6)
	m.prism(Models.at(Vector3(0, 0.82, 0.69), Basis(Vector3.RIGHT, 1.06)), 0.07, 0.05, 1.05, 5, STONE_DARK)
	_waiting[stone] = m.commit()
	return _waiting[stone]

func set_distant(distant: bool) -> void:
	if _statue.visible == distant:
		return
	_statue.visible = distant
	_body.visible = not distant
	if distant:
		_statue.mesh = _waiting_mesh(frozen)

var _phase := randf() * TAU
var _body: Node3D
var _head: Node3D
var _eyes: Node3D
var _legs: Array[Node3D] = []
var _tail: Node3D
var _tail_tip: Node3D

func _ready() -> void:
	_statue = MeshInstance3D.new()
	_statue.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_statue.hide()
	add_child(_statue)
	_body = Node3D.new()
	_body.position = Vector3(0, 0.72, 0)
	add_child(_body)
	_part(_body, func(m: Mesher):
		var belly := Vector3(0, 0, 0.09)
		var radii := Vector3(0.349, 0.321, 0.773)
		m.ellipsoid(Models.at(belly), radii, STONE, 9, 18)
		m.ellipsoid(Models.at(Vector3(0, 0.05, -0.43)), Vector3(0.364, 0.341, 0.38), STONE, 7, 14, false)
		# Fit the painted rings to the curvature of the flanks.
		for side in [-1.0, 1.0]:
			for dot in [Vector2(0.42, 0.12), Vector2(0.64, 0.56), Vector2(1.09, -0.22), Vector2(1.34, 0.28), Vector2(1.29, 0.69)]:
				var v := Vector3(side * sin(dot.x), cos(dot.x), 0) * sqrt(1.0 - dot.y * dot.y)
				v.z = dot.y
				var normal := (v / radii).normalized()
				var xf := Models.at(belly + v * radii, Basis.looking_at(normal, Vector3.FORWARD))
				m.ellipsoid(xf, Vector3(0.065, 0.057, 0.018), ROSETTE, 4, 8, false)
				m.ellipsoid(xf.translated_local(Vector3.FORWARD * 0.014), Vector3(0.031, 0.029, 0.009), STONE_DARK, 3, 7, false)
		var collar := Models.at(Vector3(0, 0.087, -0.665), Basis(Vector3.RIGHT, -1.23))
		m.prism(collar, 0.321, 0.293, 0.133, 18, Models.MAYA_BLUE)
		m.prism(collar, 0.326, 0.324, 0.023, 18, Models.GOLD)
		m.ellipsoid(Models.at(Vector3(0, -0.213, -0.87)), Vector3(0.088, 0.105, 0.05), Models.GOLD, 5, 10))

	_head = Node3D.new()
	_head.position = Vector3(0, 0.22, -0.82)
	_body.add_child(_head)
	_part(_head, func(m: Mesher):
		m.ellipsoid(Models.at(Vector3(0, 0.017, -0.133)), Vector3(0.324, 0.277, 0.272), STONE, 9, 18)
		m.ellipsoid(Models.at(Vector3(0, -0.151, -0.336)), Vector3(0.157, 0.08, 0.126), ROSETTE, 5, 12, false)
		m.ellipsoid(Models.at(Vector3(0, -0.183, -0.414)), Vector3(0.085, 0.031, 0.052), Models.CINNABAR, 4, 10, false)
		for side in [-1.0, 1.0]:
			var ear := Models.at(Vector3(0.223 * side, 0.222, -0.091), Basis(Vector3.BACK, -0.51 * side))
			m.ellipsoid(ear, Vector3(0.105, 0.13, 0.075), ROSETTE, 6, 12)
			m.ellipsoid(ear.translated_local(Vector3.FORWARD * 0.05), Vector3(0.078, 0.099, 0.049), STONE_DARK, 5, 10, false)
			var eye := _eye_frame(side)
			m.ellipsoid(eye, Vector3(0.093, 0.084, 0.046), ROSETTE, 6, 12, false)
			# A carved eyelid remains in the socket when the gold goes out.
			m.ellipsoid(eye.translated_local(Vector3.FORWARD * 0.027), Vector3(0.064, 0.058, 0.025), STONE_DARK, 5, 12, false)
			m.ellipsoid(eye.translated_local(Vector3.FORWARD * 0.049), Vector3(0.043, 0.007, 0.006), ROSETTE, 4, 8, false)
			m.ellipsoid(eye.translated_local(Vector3(0, 0.085, 0.014)), Vector3(0.104, 0.03, 0.046), STONE_DARK, 4, 10, false)
			m.ellipsoid(Models.at(Vector3(side * 0.081, -0.08, -0.38)), Vector3(0.108, 0.083, 0.099), Models.BONE, 6, 12, false)
			m.prism(Models.at(Vector3(side * 0.111, -0.129, -0.428), Basis(Vector3.RIGHT, PI)), 0.036, 0.007, 0.097, 8, Models.BONE)
			for i in 2:
				m.ellipsoid(Models.at(Vector3(side * (0.082 + 0.045 * i), -0.083 + 0.01 * i, -0.476 + 0.011 * i)), Vector3.ONE * 0.011, ROSETTE, 3, 6, false)
			m.ellipsoid(Models.at(Vector3(side * 0.066, 0.216, -0.296)), Vector3(0.033, 0.041, 0.03), ROSETTE, 4, 9, false)
		m.ellipsoid(Models.at(Vector3(0, -0.026, -0.458)), Vector3(0.073, 0.049, 0.046), ROSETTE, 5, 12, false))
	_eyes = Node3D.new()
	_head.add_child(_eyes)
	_part(_eyes, func(m: Mesher):
		for side in [-1.0, 1.0]:
			var eye := _eye_frame(side).translated_local(Vector3.FORWARD * 0.031)
			m.ellipsoid(eye, Vector3(0.068, 0.061, 0.032), Models.GOLD, 6, 12, false, true)
			m.ellipsoid(eye.translated_local(Vector3.FORWARD * 0.024), Vector3(0.03, 0.052, 0.021), ROSETTE, 5, 10, false)
			m.ellipsoid(eye.translated_local(Vector3(0.003, 0.019, -0.034)), Vector3.ONE * 0.014, Color.WHITE, 4, 7, false, true))

	for corner in [Vector3(-0.2, 0, -0.5), Vector3(0.2, 0, -0.5), Vector3(-0.2, 0, 0.55), Vector3(0.2, 0, 0.55)]:
		var leg := Node3D.new()
		leg.position = corner + Vector3(0, -0.12, 0)
		_body.add_child(leg)
		_part(leg, func(m: Mesher):
			m.capsule(Models.at(Vector3(0, -0.609, 0)), 0.079, 0.133, 0.735, STONE_DARK, 9)
			m.ellipsoid(Models.at(Vector3(0, -0.559, -0.056)), Vector3(0.117, 0.084, 0.163), STONE, 6, 12))
		_legs.append(leg)

	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.1, 0.78)
	_body.add_child(_tail)
	_part(_tail, func(m: Mesher):
		m.capsule(Models.at(Vector3(0, -0.05, -0.09), Basis(Vector3.RIGHT, 1.059)), 0.071, 0.052, 0.702, STONE, 9))
	_tail_tip = Node3D.new()
	_tail_tip.position = Vector3(0, 0.27, 0.48)
	_tail.add_child(_tail_tip)
	_part(_tail_tip, func(m: Mesher):
		var tip := Models.at(Vector3(0, -0.047, 0.014), Basis(Vector3.RIGHT, -0.3))
		m.capsule(tip, 0.052, 0.044, 0.478, STONE, 9)
		m.capsule(tip.translated_local(Vector3.UP * 0.329), 0.049, 0.056, 0.168, ROSETTE, 9, false))
	_eyes.visible = not frozen

static func _eye_frame(side: float) -> Transform3D:
	var turn := Basis(Vector3.UP, -0.414 * side) * Basis(Vector3.BACK, 0.14 * side)
	return Models.at(Vector3(side * 0.144, 0.059, -0.362), turn)

## Every jaguar looks the same, so each part's mesh is built once and shared:
## spawning one in the middle of a run costs nothing.
static var _meshes := {}
var _part_n := 0

func _part(parent: Node3D, build: Callable) -> void:
	_part_n += 1
	var key := _part_n
	if not _meshes.has(key):
		var m := Mesher.new()
		m.soft = true
		m.compact = true
		build.call(m)
		_meshes[key] = m.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Compress at the curb before springing. Reset the entire stance on
## reuse, including the leg rotations left by the previous gallop.
func crouch(t: float) -> void:
	_head.rotation.y = 0.0
	var load_amount := smoothstep(0.0, 0.8, t)
	_body.position.y = 0.72 - 0.135 * load_amount
	_body.rotation.x = -0.14 * load_amount
	_head.rotation.x = 0.22 * load_amount
	_tail.rotation.y = 0.44 * sin(t * TAU)
	_tail_tip.rotation.x = -0.64 * load_amount
	for i in 4:
		_legs[i].rotation.x = (0.56 if i < 2 else -0.36) * load_amount

## The leap that ends a run: [t] 0..1 through the air, front paws reaching,
## then (t ≥ 1) standing over him, head low, tail lashing.
func pounce(t: float, time: float) -> void:
	var air := sin(PI * clampf(t, 0.0, 1.0))
	var over := smoothstep(0.8, 1.3, t)
	_body.position.y = 0.72 - 0.06 * over + 0.015 * sin(time * 5.0) * over
	_body.rotation.x = 0.42 * air * (1.0 - over) - 0.1 * over
	_head.rotation.x = -0.15 * air - (0.42 + 0.06 * sin(time * 3.1)) * over
	_head.rotation.y = 0.12 * sin(time * 2.3) * over
	_legs[0].rotation.x = 1.25 * air + 0.24 * over
	_legs[1].rotation.x = 1.05 * air + 0.1 * over
	_legs[2].rotation.x = -1.1 * air - 0.12 * over
	_legs[3].rotation.x = -0.95 * air - 0.2 * over
	_tail.rotation.y = sin(time * 7.0) * 0.5
	_tail_tip.rotation.x = sin(time * 7.0 + 1.0) * 0.4

## Gallop: front and back legs move in pairs, the spine rocks, the tail lashes.
func animate(delta: float, speed: float) -> void:
	if frozen:
		return # turned back to stone mid-stride
	_phase += delta * TAU * clampf(speed / 4.0, 0.9, 3.0)
	var s := sin(_phase)
	_legs[0].rotation.x = s * 0.9
	_legs[1].rotation.x = s * 0.7
	_legs[2].rotation.x = -s * 0.9
	_legs[3].rotation.x = -s * 0.7
	_body.rotation.x = s * 0.1
	_body.position.y = 0.72 + absf(s) * 0.16
	_head.rotation = Vector3(-s * 0.12, 0.0, 0.0)
	_tail.rotation.y = sin(_phase * 0.5) * 0.45
	_tail_tip.rotation.x = sin(_phase * 0.5 + 1.0) * 0.4
