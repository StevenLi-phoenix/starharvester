shader_type canvas_item;
// The sun: boiling disc plus corona. Drawn on a square of `extent` star radii.
uniform float extent = 4.0;
uniform float flare = 0.0;
uniform float dim = 0.0; // the sphere closing around it
uniform vec3 core : source_color = vec3(1.0, 0.97, 0.84);
uniform vec3 body_color : source_color = vec3(1.0, 0.80, 0.36);
uniform vec3 edge_color : source_color = vec3(0.98, 0.49, 0.20);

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
	return 0.55 * noise(p) + 0.28 * noise(p * 2.1 + 7.0) + 0.17 * noise(p * 4.4 + 3.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * extent;
	float r = length(p);
	float a = atan(p.y, p.x);
	float aa = fwidth(r);
	float disc = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);

	// Surface: white heart, amber limb, slow granules in three flat tones.
	float z = sqrt(max(0.0, 1.0 - min(r * r, 1.0)));
	vec2 s = p * (1.0 + 0.45 * (1.0 - z));
	float boil = fbm(s * 3.2 + vec2(TIME * 0.05, -TIME * 0.035));
	boil = fbm(s * 4.2 + boil * 2.2 + TIME * 0.03);
	float heat = z * 0.95 + (boil - 0.5) * 0.75 + 0.2 * flare;
	vec3 surface = mix(edge_color, body_color, smoothstep(0.16, 0.30, heat));
	surface = mix(surface, mix(body_color, core, 0.55), smoothstep(0.44, 0.50, heat));
	surface = mix(surface, core, smoothstep(0.70, 0.80, heat));
	surface = mix(surface, core, 0.25 * pow(1.0 - z, 3.0));

	// Corona: smooth falloff plus slow rays that wrap around without a seam.
	vec2 dir = vec2(cos(a), sin(a));
	float rays = 0.6 * noise(dir * 3.5 + vec2(TIME * 0.05, 2.0)) + 0.4 * noise(dir * 9.0 - TIME * 0.07);
	float reach = clamp((extent - r) / (extent - 1.0), 0.0, 1.0);
	float glow = pow(reach, 2.2) * 0.34 + 0.62 * exp(-3.4 * max(0.0, r - 1.0)) + 0.30 * exp(-14.0 * max(0.0, r - 1.0));
	glow *= (0.62 + 0.70 * rays * smoothstep(1.0, 1.6, r) + 0.28 * (1.0 - smoothstep(1.0, 1.6, r))) * (1.0 + 0.7 * flare) * smoothstep(0.0, 0.12, reach);
	vec3 halo = mix(edge_color * vec3(0.9, 0.75, 0.95), body_color, clamp(glow * 1.25, 0.0, 1.0));
	glow = min(glow, 0.96);

	vec3 rgb = mix(halo, surface, disc);
	float alpha = mix(glow, 1.0, disc) * (1.0 - 0.85 * dim * (1.0 - disc));
	COLOR = vec4(rgb, alpha);
}
