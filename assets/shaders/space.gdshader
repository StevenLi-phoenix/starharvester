shader_type canvas_item;
render_mode unshaded;
// Ink-blue sky with three depths of stars and two faint clouds of dust.
uniform vec2 view_size = vec2(1920.0, 1080.0);
uniform vec2 camera = vec2(0.0);
uniform float zoom = 1.0;
uniform float gold = 0.0; // tint during alignments and the finale

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return 0.5 * noise(p) + 0.27 * noise(p * 2.03 + 5.2) + 0.15 * noise(p * 4.1 + 1.7) + 0.08 * noise(p * 8.3 + 9.1);
}

vec3 stars(vec2 px, float cell, float size, float density, float speed) {
	vec2 g = px / cell;
	vec2 id = floor(g);
	float pick = hash(id);
	if (pick > density) {
		return vec3(0.0);
	}
	vec2 centre = 0.2 + 0.6 * vec2(hash(id + 3.1), hash(id + 8.7));
	float d = length((fract(g) - centre) * cell);
	float r = size * (0.5 + 0.9 * hash(id + 5.5));
	float twinkle = 0.78 + 0.22 * sin(TIME * (0.6 + 2.0 * hash(id + 1.1)) * speed + 40.0 * pick);
	float light = (1.0 - smoothstep(r * 0.5, r * 1.3, d)) * twinkle;
	vec3 tint = mix(vec3(0.70, 0.80, 1.0), vec3(1.0, 0.88, 0.66), hash(id + 7.3));
	return tint * light;
}

void fragment() {
	vec2 px = UV * view_size - view_size * 0.5;
	float scale = view_size.y / 1080.0;
	float depth = pow(zoom, 0.18);
	vec2 drift = camera * scale;

	vec2 q = (px / scale / depth + drift * 0.05) / 900.0;
	float cloud = fbm(q * 1.4 + 3.0);
	float veil = fbm(q * 2.6 - 7.0 + cloud);
	vec3 rgb = mix(vec3(0.026, 0.034, 0.090), vec3(0.050, 0.062, 0.150), smoothstep(0.2, 0.8, cloud));
	rgb += vec3(0.10, 0.045, 0.155) * smoothstep(0.50, 0.80, cloud) * veil;
	rgb += vec3(0.015, 0.085, 0.105) * smoothstep(0.52, 0.82, veil) * (1.0 - cloud);
	rgb += vec3(0.055, 0.050, 0.075) * gold * (0.4 + 0.6 * smoothstep(0.35, 0.8, cloud));

	rgb += stars(px / depth + drift * 0.04, 46.0 * scale, 0.85 * scale, 0.42, 1.0) * 0.42;
	rgb += stars(px / depth + drift * 0.08 + 310.0, 104.0 * scale, 1.35 * scale, 0.40, 1.0) * 0.72;
	rgb += stars(px / depth + drift * 0.14 + 90.0, 260.0 * scale, 2.1 * scale, 0.34, 1.6) * 1.0;

	float vignette = smoothstep(1.25, 0.35, length(px / view_size));
	COLOR = vec4(rgb * mix(0.62, 1.0, vignette), 1.0);
}
