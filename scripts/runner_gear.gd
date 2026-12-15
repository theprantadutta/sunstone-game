extends RefCounted
## Small keepsakes and travel gear. Faces look along -Z in local space.
## Bake details into their owner's mesh so nothing needs its own draw call.

const GOLD := Color("#FFBF3F")
const BRASS := Color("#B56829")
const JADE := Color("#20D3BD")
const INK := Color("#282042")
const CREAM := Color("#FFF2CC")
const CORAL := Color("#FF5262")

static func _disc(m: Mesher, xf: Transform3D, r: float, depth: float, col: Color) -> void:
	m.ellipsoid(xf, Vector3(r, r, depth), col, 5, 16, false)

static func _flower(m: Mesher, frame: Transform3D, r: float) -> void:
	for k in 5:
		var petal := frame * Models.at(Vector3.ZERO, Basis(Vector3.BACK, k * TAU / 5.0))
		m.ellipsoid(petal.translated_local(Vector3.UP * r * 0.56), Vector3(0.36, 0.49, 0.18) * r, CREAM, 4, 9, false)
	_disc(m, frame.translated_local(Vector3.FORWARD * r * 0.18), r * 0.41, r * 0.26, GOLD)

static func badge(m: Mesher, xf: Transform3D, kind: String, r: float) -> void:
	var face := xf.translated_local(Vector3.FORWARD * r * 0.16)
	_disc(m, xf, r * 1.05, r * 0.26, GOLD)
	var field := INK if kind != "compass" else CREAM
	_disc(m, face, r * 0.86, r * 0.16, field)
	var stamp := face.translated_local(Vector3.FORWARD * r * 0.18)
	match kind:
		"moon":
			_disc(m, stamp, r * 0.63, r * 0.11, CREAM)
			_disc(m, stamp.translated_local(Vector3(0.24, 0.16, -0.12) * r), r * 0.54, r * 0.08, field)
			_disc(m, stamp.translated_local(Vector3(0.35, 0.27, -0.24) * r), r * 0.13, r * 0.05, JADE)
		"sun":
			for k in 8:
				var ray := stamp * Models.at(Vector3.ZERO, Basis(Vector3.BACK, k * PI / 4.0))
				m.ellipsoid(ray.translated_local(Vector3.UP * r * 0.58), Vector3(0.1, 0.16, 0.065) * r, GOLD, 3, 6, false)
			_disc(m, stamp, r * 0.36, r * 0.12, GOLD)
		"flower":
			_flower(m, stamp, r * 0.71)
		_:
			# A two-colour needle recessed in a brass compass case.
			var needle := stamp * Models.at(Vector3.ZERO, Basis(Vector3.BACK, -0.54))
			for side in [-1, 1]:
				var tip: Vector3 = needle * (Vector3.UP * side * 0.81 * r)
				m.decal(needle * (Vector3.LEFT * r * 0.22), tip, tip, needle * (Vector3.RIGHT * r * 0.22),
						CORAL if side > 0 else INK, false, -needle.basis.z)
			_disc(m, stamp.translated_local(Vector3.FORWARD * r * 0.055), r * 0.14, r * 0.08, BRASS)

static func headpiece(m: Mesher, kind: String, center: Vector3) -> void:
	match kind:
		"moon":
			badge(m, Models.at(center + Vector3(0.155, 0.071, -0.14), Basis(Vector3.UP, -0.66)), kind, 0.049)
			for side in [-1, 1]:
				m.ellipsoid(Models.at(center + Vector3(0.227 * side, -0.091, -0.052)), Vector3(0.016, 0.03, 0.018), JADE, 5, 10)
		"sun":
			for side in [-1, 1]:
				var ear := Models.at(center + Vector3(0.223 * side, -0.009, -0.009), Basis(Vector3.UP, -1.39 * side))
				_disc(m, ear, 0.084, 0.049, INK)
				_disc(m, ear.translated_local(Vector3.FORWARD * 0.024), 0.076, 0.043, JADE)
				badge(m, ear.translated_local(Vector3.FORWARD * 0.061), kind, 0.053)
				m.ellipsoid(ear.translated_local(Vector3(0, 0.086, 0.006)), Vector3(0.025, 0.079, 0.018), INK, 5, 8, false)
		"flower":
			_flower(m, Models.at(center + Vector3(-0.163, 0.089, -0.156), Basis(Vector3.UP, 0.62)), 0.058)

static func pack(m: Mesher, kind: String, leather: Color, fabric: Color) -> void:
	var xf := Models.at(Vector3(0, 0.23, 0.174), Basis(Vector3.UP, PI))
	if kind == "sun":
		# A small hand drum with contrasting rims and zigzag lacing.
		m.prism(Models.sub(xf, Vector3.BACK * 0.075, Basis(Vector3.RIGHT, -PI / 2)), 0.126, 0.153, 0.165, 16, leather)
		for i in 12:
			var rim := xf * Models.at(Vector3.ZERO, Basis(Vector3.BACK, i * TAU / 12))
			m.ellipsoid(Models.sub(rim, Vector3(0, 0.14, 0), Basis(Vector3.UP, 0.39 if i % 2 else -0.39)), Vector3(0.009, 0.013, 0.094), CREAM, 3, 6, false)
		_disc(m, xf.translated_local(Vector3.FORWARD * 0.087), 0.158, 0.025, GOLD)
		badge(m, xf.translated_local(Vector3.FORWARD * 0.109), kind, 0.126)
		return

	m.ellipsoid(xf, Vector3(0.156, 0.153, 0.097), leather, 7, 16)
	if kind == "flower":
		# Nina carries a coral camera with a jade lens and flower shutter.
		m.ellipsoid(Models.sub(xf, Vector3(0, 0, -0.067)), Vector3(0.17, 0.121, 0.058), CORAL, 6, 16)
		m.ellipsoid(Models.sub(xf, Vector3(0, 0.084, -0.075)), Vector3(0.151, 0.032, 0.047), CREAM, 5, 12, false)
		var lens := xf.translated_local(Vector3.FORWARD * 0.114)
		_disc(m, lens, 0.095, 0.045, INK)
		_disc(m, lens.translated_local(Vector3.FORWARD * 0.029), 0.077, 0.033, JADE)
		_disc(m, lens.translated_local(Vector3.FORWARD * 0.049), 0.054, 0.027, INK)
		_disc(m, lens.translated_local(Vector3(0.02, 0.018, -0.073)), 0.016, 0.006, CREAM)
		_flower(m, xf.translated_local(Vector3(-0.115, 0.086, -0.121)), 0.036)
		return

	m.ellipsoid(Models.sub(xf, Vector3(0, 0.056, -0.064)), Vector3(0.148, 0.083, 0.05), leather.lightened(0.15), 5, 14, false)
	if kind == "moon":
		for side in [-1, 1]:
			m.ellipsoid(Models.sub(xf, Vector3(0.126 * side, -0.065, -0.012)), Vector3(0.047, 0.092, 0.054), fabric, 5, 10)
			_disc(m, Models.sub(xf, Vector3(0.131 * side, -0.139, -0.035)), 0.028, 0.026, JADE)
	else:
		var roll := Models.sub(xf, Vector3(0, 0.133, -0.036), Basis(Vector3.FORWARD, PI / 2))
		m.capsule(roll.translated_local(Vector3.DOWN * 0.19), 0.049, 0.049, 0.38, CREAM, 12)
		for side in [-1, 1]:
			m.prism(roll.translated_local(Vector3.UP * (side * 0.101 - 0.019)), 0.053, 0.053, 0.038, 12, leather.darkened(0.4), false, Color.TRANSPARENT, false)
	badge(m, Models.sub(xf, Vector3(0, -0.008, -0.105)), kind, 0.091)
