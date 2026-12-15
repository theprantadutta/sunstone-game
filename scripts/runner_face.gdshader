shader_type spatial;
render_mode unshaded, cull_back;

// Local coordinates stay attached to the sculpt during the launch orbit.
// All pigments in this material are authored in sRGB.
uniform vec3 complexion;
uniform vec3 iris;
uniform vec3 brow;
uniform float blink = 0.0;
uniform vec2 gaze = vec2(0.0);
uniform float smile = 0.5;
uniform float spacing = 0.079;
uniform float brow_tilt = 0.0;
uniform bool lashes = false;
uniform bool freckles = false;
uniform bool blush = true;
uniform float brim = 0.0;
uniform vec3 head_center;
varying vec3 local;

float edge(float d, float aa) {
	return 1.0 - smoothstep(-aa, aa, d);
}

float oval(vec2 p, vec2 r, float aa) {
	return edge((length(p / r) - 1.0) * min(r.x, r.y), aa);
}

void vertex() {
	local = VERTEX - head_center;
}

void fragment() {
	vec2 p = local.xy;
	float aa = max(0.00028, 0.58 * length(fwidth(p)));
	vec3 n = normalize(NORMAL);
	float key = smoothstep(-0.74, 0.96, dot(n, normalize(vec3(-0.52, 0.75, 0.55))));
	float rim = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 skin = complexion * mix(vec3(0.77, 0.58, 0.60), vec3(1.075, 1.04, 1.00), key);
	skin *= 1.0 - brim * 0.18 * smoothstep(0.026, 0.12, p.y);
	skin += vec3(0.34, 0.18, 0.08) * rim * rim;
	vec3 col = skin;
	if (local.z < -0.055) {
		float side = sign(p.x);
		vec2 q = vec2(abs(p.x), p.y);
		vec2 cheek = q - vec2(0.116, -0.077);
		float pink = 1.0 - smoothstep(0.12, 1.0, length(cheek / vec2(0.058, 0.032)));
		col = mix(col, vec3(0.99, 0.34, 0.28), pink * (blush ? 0.41 : 0.12));
		if (freckles) {
			float dots = oval(cheek, vec2(0.004), aa);
			dots += oval(cheek + vec2(0.014, -0.006), vec2(0.0035), aa);
			dots += oval(cheek - vec2(0.016, 0.005), vec2(0.0031), aa);
			col = mix(col, brow * 0.77, dots * 0.77);
		}

		// Rounded lower lids and a curved upper lash. The iris stays round
		// while the two lids move over it.
		vec2 eye = q - vec2(spacing, -0.023);
		float u = eye.x / 0.047;
		float arch = 1.0 - u * u;
		float lid = 0.011 * max(0.0, arch);
		float height = 0.049 * (1.0 - blink);
		float opening = sqrt(max(0.0, arch));
		float top = mix(0.041 * opening, lid, blink);
		float bottom = mix(-0.042 * opening, lid, blink);
		float bounds = max(abs(eye.x) - 0.047, max(eye.y - top, bottom - eye.y));
		vec3 white = mix(vec3(1.0, 0.985, 0.955), vec3(0.69, 0.62, 0.74), smoothstep(0.012, 0.05, eye.y));
		vec2 pupil = eye - vec2(-0.005 + gaze.x * side, 0.003 + gaze.y);
		float r = length(pupil);
		vec3 ink = vec3(0.115, 0.058, 0.108);
		vec3 disc = mix(iris * 1.34 + vec3(0.15, 0.095, 0.025), ink, smoothstep(-0.034, 0.018, pupil.y));
		disc = mix(disc, ink, smoothstep(0.030, 0.036, r));
		disc = mix(disc, vec3(0.075, 0.032, 0.09), edge(r - 0.023, aa));
		disc = mix(disc, vec3(1.0), edge(length(pupil - vec2(0.011 * side, 0.017)) - 0.009, aa));
		disc = mix(disc, vec3(1.0, 0.95, 0.82), edge(length(pupil + vec2(0.012 * side, 0.016)) - 0.004, aa));
		white = mix(white, disc, edge(r - 0.036, aa));
		col = mix(col, white, edge(bounds, aa) * smoothstep(0.0, 0.009, height));
		float liner = length(vec2(max(abs(eye.x) - 0.047, 0.0), eye.y - top));
		float arc = abs(length(vec2(eye.x, (eye.y - blink * lid) * 1.146 / max(0.15, 1.0 - blink))) - 0.047);
		liner = mix(arc, liner, smoothstep(0.0, 0.75, blink));
		float taper = mix(smoothstep(-0.01, 0.018, eye.y), 1.0, blink);
		col = mix(col, ink, edge(liner - (0.0024 + 0.0024 * max(arch, 0.0)), aa) * taper);
		if (lashes) {
			vec2 flick = eye - vec2(0.045, 0.015 * (1.0 - blink));
			float lash = length(vec2(flick.x + 0.57 * flick.y, flick.y - 0.57 * flick.x) / vec2(0.015, 0.004));
			col = mix(col, ink, edge((lash - 1.0) * 0.004, aa));
		}
		float bx = clamp(eye.x, -0.03, 0.03);
		float by = 0.049 + 0.011 * (1.0 - bx * bx / 0.0009) + bx * (brow_tilt + 0.09 * side);
		float brow_d = distance(vec2(eye.x, p.y), vec2(bx, by));
		col = mix(col, brow * 0.72, edge(brow_d - (0.0065 - 0.08 * bx), aa));

		// Soft nose bridge and an upturned smile with a single continuous
		// outline. Lips, teeth and tongue share the same curved boundary.
		float nose = length((p - vec2(0.0, -0.062)) / vec2(0.021, 0.016));
		col *= 1.0 - 0.12 * (1.0 - smoothstep(0.0, 1.1, nose));
		col += vec3(0.19, 0.11, 0.08) * (1.0 - smoothstep(0.0, 0.011, length(p - vec2(0.004, -0.054))));
		float x = p.x / (0.041 + 0.013 * smile);
		float curve = max(0.0, 1.0 - x * x);
		float y = p.y + 0.093 - 0.005 * x;
		float lip = -0.011 * curve;
		float jaw = lip - 0.032 * smile * curve;
		float mouth = max(y - lip, jaw - y);
		float corners = max(abs(x) - 1.0, 0.0) * 0.052;
		float border = length(vec2(corners, max(mouth, 0.0)));
		vec3 inside = vec3(0.28, 0.063, 0.12);
		inside = mix(inside, vec3(1.0, 0.42, 0.42), oval(vec2(x * 0.05, y + 0.038), vec2(0.032, 0.013), aa));
		inside = mix(inside, vec3(1.0, 0.98, 0.9), edge(lip - y - smile * 0.011 * curve, aa) * smoothstep(0.42, 0.7, smile));
		col = mix(col, vec3(0.31, 0.087, 0.094), edge(border - 0.004, aa));
		col = mix(col, inside, edge(mouth, aa) * edge(corners - 0.001, aa) * smoothstep(0.0, 0.006, lip - jaw));
	}
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(max(col, vec3(0.0)), vec3(2.2));
}
