class_name Codex
## A sunset codex palette. Three shared materials keep the road legible through dusk:
##
## - [world]: warm sunlight, cool fill and a golden rim on characters. Night
##   keeps a trace of each pigment until the stone's sight runs out.
## - [glow]: flames, sun-drops, the Sunstone, jaguar eyes — always bright,
##   because they ARE light.
## - [outline]: the scribe's ink line around every shape (an inverted hull,
##   pushed out along a per-vertex direction the Mesher stores in UV/UV2).
##   Walnut ink in the light, aubergine in the dark.
##
## The light itself is a handful of circles on the ground plane: the Sunstone,
## up to eight braziers, and the dusk/dawn flood around the runner. [update]
## pushes them to every material once a frame. A low stone brings the mist closer.

const MAX_LIGHTS := 8

const NIGHT_LO := Color("#231C33")
const NIGHT_HI := Color("#784B55")
const NIGHT_INK := Color("#342238")
const INK := Color("#281932")

const _PAINT_UNIFORMS := """
uniform vec4 stone = vec4(0.0, 0.0, 0.0, 3.0);
uniform float amb = 0.0;
uniform vec4 lights[8];
uniform float wob_t = 0.0;
uniform vec3 fade_col : source_color = vec3(0.07, 0.09, 0.23);
uniform float fade_near = 30.0;
uniform float fade_far = 58.0;
uniform float sight = 1000.0;

// Low charge brings the haze forward, but never hides the next few lanes.
float swallowed(vec2 p, float m) {
	float d = distance(p, stone.xz);
	float depth = clamp(sight, 8.0, 30.0);
	return (1.0 - m) * 0.86 * smoothstep(5.0 + depth * 0.36, 25.0 + depth * 0.66, d);
}

// Vertex pigments are stored in sRGB. Compatibility outputs sRGB directly.
vec3 pigment(vec3 rgb) {
	return OUTPUT_IS_SRGB ? rgb : pow(rgb, vec3(2.2));
}

// Ease the whole sky through twilight. Keep direct light local, with a
// broad penumbra instead of cutting a moving line across the road.
float paint(vec2 p) {
	float daylight = smoothstep(0.0, 58.0, amb);
	if (daylight >= 0.999) {
		return 1.0;
	}
	float ds = distance(p, stone.xz);
	float radius = max(stone.w, 0.1);
	float local = 1.0 - smoothstep(radius * 0.38, radius + 4.3, ds);
	for (int i = 0; i < 8; i++) {
		vec4 lamp = lights[i];
		if (lamp.w <= 0.0) {
			break;
		}
		float d = distance(p, lamp.xz);
		local = max(local, 1.0 - smoothstep(0.3 * lamp.w, lamp.w + 2.8, d));
	}
	return mix(daylight, 1.0, local);
}
"""

const _WORLD_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;
%s
uniform vec3 night_lo : source_color = vec3(0.07, 0.09, 0.23);
uniform vec3 night_hi : source_color = vec3(0.17, 0.21, 0.45);
uniform vec3 stone_col : source_color = vec3(1.0, 0.8, 0.45);
uniform sampler2D grain : filter_linear, repeat_enable;
uniform sampler2D canopy : filter_linear_mipmap, repeat_enable;
uniform float grain_amount = 1.0;
uniform float grain_scale = 256.0;
uniform vec3 sun_dir = vec3(-0.4, 0.9, 0.22);

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 base = pigment(COLOR.rgb);
	vec3 n = normalize(wnorm);
	float sun = smoothstep(-0.65, 0.95, dot(n, normalize(sun_dir)));
	float up = n.y * 0.5 + 0.5;
	bool character = COLOR.a > 0.9 && COLOR.a < 0.99;
	vec3 shade = mix(vec3(0.56, 0.54, 0.76), vec3(1.08, 1.0, 0.94), sun);
	vec3 col = base * shade;
	if (character) {
		float rim = 1.0 - max(dot(n, normalize(CAMERA_POSITION_WORLD - wpos)), 0.0);
		col = base * (shade * 0.83 + 0.26) + vec3(1.0, 0.65, 0.28) * rim * rim * up * 0.30;
	}
	// Preserve the local pigment of each House and the value contrast of
	// the stonework. The unlit paving reads as rose sandstone under dusk.
	vec3 night = mix(night_lo, night_hi, sun * 0.46 + up * 0.32) * 0.40;
	night += col * vec3(0.51, 0.49, 0.58);
	if (character) {
		night = mix(night, col, 0.32);
	}
	if (COLOR.a < 0.9) {
		// Fade the hatch before its stripes become subpixel and shimmer.
		float stroke = abs(fract((wpos.x + wpos.z) * 1.6) - 0.5);
		float h = smoothstep(0.28, 0.47, stroke) * (1.0 - smoothstep(8.0, 22.0, distance(CAMERA_POSITION_WORLD, wpos)));
		col *= 1.0 - 0.11 * h;
		night *= 1.0 - 0.08 * h;
	}
	// Broken sunlight on the paving. Sample in world coordinates so patches
	// stay on their own stones when the camera swings or the player jumps.
	float daylight = smoothstep(7.0, 25.0, amb);
	if (!character && daylight > 0.0 && abs(wpos.y) < 0.055 && n.y > 0.9) {
		float leafy = texture(canopy, (wpos.xz + vec2(wob_t * 0.09, 0.0)) * 0.059).r;
		float shade_mask = smoothstep(0.49, 0.61, leafy) * daylight;
		float clear = smoothstep(1.2, 4.3, distance(stone.xz, wpos.xz));
		col *= mix(vec3(1.0), vec3(0.89, 0.89, 0.94), shade_mask * clear);
	}
	float m = paint(wpos.xz);
	// A warm wash close to the stone: its own light on the ground.
	float near = 1.0 - clamp(length(wpos.xz - stone.xz) / max(stone.w, 0.01), 0.0, 1.0);
	float warmth = 1.0 - smoothstep(stone.w, stone.w + 4.0, amb);
	col *= mix(vec3(1.0), vec3(0.93, 0.86, 0.82) + stone_col * near * 0.075, warmth);
	col = mix(night, col, m);
	col = mix(col, fade_col, swallowed(wpos.xz, m));
	col = mix(col, fade_col, smoothstep(fade_near, fade_far, distance(CAMERA_POSITION_WORLD, wpos)));
	// The bark-paper grain of the page, in screen space so it never swims.
	vec3 g = texture(grain, SCREEN_UV * VIEWPORT_SIZE / grain_scale).rgb;
	col *= mix(vec3(1.0), g, character ? 0.0 : grain_amount);
	ALBEDO = col;
}
""" % _PAINT_UNIFORMS

const _GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back;
%s
uniform float strength = 1.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Keep emissive details distinct at night without a field of white points.
	vec3 col = pigment(COLOR.rgb * 0.88) * strength;
	col = mix(col, fade_col, swallowed(wpos.xz, 0.0) * (1.0 - smoothstep(0.0, 58.0, amb)) * 0.72);
	col = mix(col, fade_col, smoothstep(fade_near, fade_far, distance(CAMERA_POSITION_WORLD, wpos)));
	ALBEDO = col;
}
""" % _PAINT_UNIFORMS

const _OUTLINE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, world_vertex_coords;
%s
uniform float width = 0.031;
uniform vec3 ink : source_color = vec3(0.1, 0.08, 0.06);
uniform vec3 night_ink : source_color = vec3(0.5, 0.56, 0.82);
varying vec3 wpos;

void vertex() {
	vec3 dir = mat3(MODEL_MATRIX) * vec3(UV.x, UV.y, UV2.x);
	// Skinning rotates normals but leaves the packed UV directions untouched.
	if (COLOR.a > 0.9 && COLOR.a < 0.99) {
		dir = normalize(NORMAL) * length(dir);
	}
	float dist = length(CAMERA_POSITION_WORLD - VERTEX);
	VERTEX += dir * width * clamp(dist / 20.0, 0.06, 3.0);
	wpos = VERTEX;
}

void fragment() {
	// Ink follows the sky. Skip the lamp loop on the second pass.
	float m = smoothstep(0.0, 58.0, amb);
	vec3 col = mix(night_ink, ink, m);
	col = mix(col, fade_col, 0.55 * smoothstep(10.0, 32.0, distance(CAMERA_POSITION_WORLD, wpos)));
	col = mix(col, fade_col, swallowed(wpos.xz, m));
	col = mix(col, fade_col, smoothstep(fade_near, fade_far, distance(CAMERA_POSITION_WORLD, wpos)));
	ALBEDO = col;
}
""" % _PAINT_UNIFORMS

static var _world: ShaderMaterial
static var _world_flat: ShaderMaterial
static var _glow: ShaderMaterial
static var _outline: ShaderMaterial
static var _extra: Array[ShaderMaterial] = []

static func world() -> ShaderMaterial:
	_ensure()
	return _world

## The world shading without the ink-line pass (ground, decals).
static func world_flat() -> ShaderMaterial:
	_ensure()
	return _world_flat

static func glow() -> ShaderMaterial:
	_ensure()
	return _glow

static func outline() -> ShaderMaterial:
	_ensure()
	return _outline

## Any other material that uses the paint uniforms (water, decals) joins here
## so [update] feeds it too.
static func register(m: ShaderMaterial) -> void:
	_ensure()
	_extra.append(m)
	m.set_shader_parameter("lights", _empty_lights())

static func paint_uniforms() -> String:
	return _PAINT_UNIFORMS

static func _ensure() -> void:
	if _world != null:
		return
	_outline = _material(_OUTLINE_SHADER)
	_outline.set_shader_parameter("ink", INK)
	_outline.set_shader_parameter("night_ink", NIGHT_INK)
	_world = _material(_WORLD_SHADER)
	_world.set_shader_parameter("night_lo", NIGHT_LO)
	_world.set_shader_parameter("night_hi", NIGHT_HI)
	# Seamless and mipmapped to avoid distant shimmer. Local seed, independent
	# of the daily route and the player's random stream.
	var foliage := FastNoiseLite.new()
	foliage.seed = 412
	foliage.frequency = 0.036
	foliage.fractal_octaves = 4
	var shade := foliage.get_seamless_image(128, 128)
	shade.generate_mipmaps()
	_world.set_shader_parameter("canopy", ImageTexture.create_from_image(shade))
	_world_flat = _world.duplicate()
	_world.next_pass = _outline
	_glow = _material(_GLOW_SHADER)
	_glow.next_pass = _outline

static func _material(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("lights", _empty_lights())
	return m

static func _empty_lights() -> PackedVector4Array:
	var a := PackedVector4Array()
	a.resize(MAX_LIGHTS)
	return a

## Once a frame: where the light is. [stone] = (x, y, z, radius) of the
## Sunstone's circle; [amb] = radius of the dusk/dawn flood around it (0 at
## night, huge in daylight); [lights] = up to eight (x, y, z, radius) braziers;
## [fade] = the colour far things melt into; [sight] = metres from the stone's
## circle centre past which unlit things vanish.
## The paper grain multiplied over the painted world (white = no change).
## [amount] 0 switches it off.
static func set_grain(tex: Texture2D, amount := 1.0, scale := 256.0) -> void:
	_ensure()
	for m in [_world, _world_flat]:
		m.set_shader_parameter("grain", tex)
		m.set_shader_parameter("grain_amount", amount)
		m.set_shader_parameter("grain_scale", scale)

## The tint of the Sunstone's light (its hue from the Market).
static func set_stone_color(c: Color) -> void:
	_ensure()
	_world.set_shader_parameter("stone_col", c)
	_world_flat.set_shader_parameter("stone_col", c)

static func update(stone: Vector4, amb: float, lights: PackedVector4Array, fade: Color, t: float, sight := 1000.0) -> void:
	_ensure()
	var l := lights
	if l.size() != MAX_LIGHTS:
		l = lights.duplicate()
		l.resize(MAX_LIGHTS)
	for m in [_world, _world_flat, _glow, _outline] + _extra:
		m.set_shader_parameter("stone", stone)
		m.set_shader_parameter("amb", amb)
		m.set_shader_parameter("lights", l)
		m.set_shader_parameter("fade_col", fade)
		m.set_shader_parameter("wob_t", t)
		m.set_shader_parameter("sight", sight)
