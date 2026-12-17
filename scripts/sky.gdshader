shader_type sky;

uniform vec3 horizon : source_color;
uniform vec3 sunset : source_color;
uniform vec3 zenith : source_color;
uniform float day;
uniform sampler2D ridges : filter_linear, repeat_disable;

// The environment draws this background where opaque geometry left sky.
// Ambient and reflected light are disabled, so no detailed cubemap is needed.
void sky() {
	if (AT_CUBEMAP_PASS) {
		COLOR = horizon;
	} else {
		vec3 ray = EYEDIR;
		float h = max(ray.y, 0.0);
		vec3 gradient = mix(horizon, sunset, smoothstep(0.0, 0.29, h) * day);
		gradient = mix(gradient, zenith, smoothstep(0.10, 0.64, h) * day);
		vec3 evening = mix(horizon, vec3(0.112, 0.067, 0.19), smoothstep(0.0, 0.37, h));
		evening += vec3(0.29, 0.095, 0.035) * (1.0 - smoothstep(0.0, 0.19, h));
		gradient = mix(evening, gradient, day);
		gradient = mix(gradient, vec3(0.034, 0.038, 0.125), smoothstep(0.0, 0.40, h) * (1.0 - day));
		// Amber haze around the plaza sun and a pale horizon down the causeway.
		// Fade to the same fog colour as the road at ground level.
		float air = smoothstep(0.0, 0.07, h);
		vec2 offset = ray.xy - vec2(-0.43, 0.124);
		float halo = 1.0 - smoothstep(0.13, 0.56, length(offset));
		gradient = mix(gradient, vec3(0.86, 0.64, 0.44), halo * day * air * max(ray.z, 0.0));
		float dusk = air * max(-ray.z, 0.0) * (1.0 - smoothstep(0.1, 0.32, h));
		gradient = mix(gradient, vec3(0.81, 0.54, 0.40), day * dusk * 0.5);
		// Bands of cool light behind the mountains at night.
		float wave = h + 0.048 * sin(9.0 * ray.x + TIME * 0.16) + 0.024 * sin(ray.x * 14.0);
		float ribbon = 1.0 - smoothstep(0.0, 0.135, abs(wave - 0.22));
		gradient += vec3(0.093, 0.043, 0.098) * ribbon * ribbon * air * (1.0 - day);

		// Sparse pinpricks of starlight, fixed in the sky as the camera turns.
		vec2 grid = ray.xy * 42.0;
		vec3 p = fract(floor(grid).xyx * vec3(0.1031, 0.11369, 0.13787));
		p += dot(p, p.yzx + 19.19);
		vec3 seed = fract((p.xxy + p.yzz) * p.zyx);
		float d = length(fract(grid) - (0.15 + seed.xy * 0.7));
		float star = (1.0 - smoothstep(0.0, 0.11, d)) * smoothstep(0.73, 1.0, seed.z);
		float twinkle = 0.77 + 0.23 * sin(TIME * 2.2 + seed.x * 40.0);
		gradient += vec3(0.85, 0.95, 1.0) * star * twinkle * smoothstep(0.0, 0.14, h) * (1.0 - day);

		// Layered, hazy mountains above the distant causeway.
		vec2 silhouette = texture(ridges, vec2(0.5 + ray.x * 0.5, 0.5)).rg * 0.23;
		float land = smoothstep(0.0, 0.065, h) * smoothstep(0.0, 0.6, -ray.z);
		vec3 ridge_color = mix(vec3(0.185, 0.094, 0.21), sunset * 0.72, day);
		gradient = mix(gradient, ridge_color, land * (1.0 - smoothstep(silhouette.r - 0.002, silhouette.r, h)) * 0.35);
		gradient = mix(gradient, ridge_color, land * (1.0 - smoothstep(silhouette.g - 0.002, silhouette.g, h)) * 0.63);
		COLOR = gradient;
	}
}
