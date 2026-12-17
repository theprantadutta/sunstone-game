class_name BatModel
extends Node3D
## A bat of Camazotz: a dark body, two jointed leather wings that beat, ears,
## and ember eyes that glow in the dark. Faces -Z.

const SKIN := Color("#3A2847")
const SKIN_DARK := Color("#251A30")
const MEMBRANE := Color("#884987")

var _wings: Array[Node3D] = []
var _tips: Array[Node3D] = []
var _phase := randf() * TAU

# Both panels share the same cross-section at the wrist. The concave
# trailing edge folds with the tip, staying joined throughout the beat.
static func _wing(m: Mesher, side: float, outer: bool) -> void:
	var leading_edge := []
	var seam := []
	var membrane := []
	for i in 13:
		var t := i / 12.0
		var x := side * t * (0.36 if outer else 0.39)
		var arch := sin(PI * t)
		var leading := lerpf(-0.18, 0.064, t) - 0.067 * arch if outer else -0.115 - 0.065 * t - 0.015 * arch
		var scallop := absf(sin(TAU * t))
		var trailing := lerpf(0.215, 0.064, t) if outer else 0.163 + 0.052 * t
		var a := Vector3(x, 0.041 * arch, leading)
		var b := Vector3(x, -0.008 * scallop, maxf(leading, trailing - 0.086 * scallop))
		leading_edge.append(a)
		seam.append(a + Vector3.BACK * (0.025 * (1.0 - t) if outer else 0.025))
		membrane.append(b)
	for center in [Vector3.DOWN, Vector3.UP]:
		m.smooth_grid([leading_edge, seam], SKIN_DARK, center, false, false)
		m.smooth_grid([seam, membrane], MEMBRANE, center, false, false)

func _ready() -> void:
	scale = Vector3.ONE * 1.35
	_part(self, func(m: Mesher):
		m.ellipsoid(Models.at(Vector3.ZERO), Vector3(0.119, 0.116, 0.183), SKIN, 6, 12)
		m.ellipsoid(Models.at(Vector3(0, 0.034, -0.139)), Vector3(0.158, 0.139, 0.133), SKIN_DARK, 8, 16)
		for side in [-1.0, 1.0]:
			var ear := Models.at(Vector3(0.099 * side, 0.153, -0.135), Basis(Vector3.BACK, -0.42 * side))
			m.ellipsoid(ear, Vector3(0.057, 0.107, 0.044), SKIN, 6, 10)
			m.ellipsoid(ear.translated_local(Vector3(0, 0.014, -0.027)), Vector3(0.034, 0.077, 0.023), Color("#D97491"), 5, 9, false)
			var eye := Models.at(Vector3(0.068 * side, 0.058, -0.251), Basis(Vector3.UP, -0.39 * side))
			m.ellipsoid(eye, Vector3(0.042, 0.048, 0.022), Color("#FF6642"), 6, 10, false, true)
			m.ellipsoid(eye.translated_local(Vector3.FORWARD * 0.012), Vector3(0.03, 0.037, 0.02), SKIN_DARK, 5, 10, false)
			m.ellipsoid(eye.translated_local(Vector3(0.006, 0.014, -0.03)), Vector3.ONE * 0.01, Color.WHITE, 4, 7, false, true)
			m.prism(Models.at(Vector3(side * 0.034, -0.026, -0.251), Basis(Vector3.RIGHT, PI)), 0.014, 0.003, 0.039, 7, Models.BONE)
		m.ellipsoid(Models.at(Vector3(0, -0.014, -0.257)), Vector3(0.056, 0.029, 0.027), MEMBRANE, 5, 10, false)
		m.ellipsoid(Models.at(Vector3(0, 0.004, -0.28)), Vector3(0.023, 0.014, 0.013), Color("#F59093"), 4, 8, false))
	for side in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.position = Vector3(side * 0.1, 0.02, -0.02)
		add_child(wing)
		_part(wing, _wing.bind(side, false))
		var tip := Node3D.new()
		tip.position = Vector3(side * 0.39, 0, 0)
		wing.add_child(tip)
		_part(tip, _wing.bind(side, true))
		_wings.append(wing)
		_tips.append(tip)

## Every bat looks the same, so each part's mesh is built once and shared:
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

func animate(delta: float, beat := 1.0) -> void:
	_phase += delta * TAU * 3.2 * beat
	var f := sin(_phase)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_wings[i].rotation.z = side * f * 0.75
		_tips[i].rotation.z = side * (sin(_phase - 0.68) * 0.48 + 0.12)
