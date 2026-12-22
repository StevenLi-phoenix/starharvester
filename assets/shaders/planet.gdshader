shader_type canvas_item;
// A small illustrated planet: a few flat tones, a crisp terminator, soft air.
// Drawn on a square whose half-size is `extent` planet radii.

uniform int kind = 0; // 0 ocean 1 moon 2 lava 3 desert 4 asteroid 5 gas 6 ice
uniform float seed = 0.0;
uniform float extent = 1.5;
uniform vec2 light = vec2(-1.0, 0.0); // towards the star, screen space
uniform vec3 deep : source_color = vec3(0.1, 0.2, 0.5);
uniform vec3 mid : source_color = vec3(0.2, 0.5, 0.6);
uniform vec3 high : source_color = vec3(0.8, 0.8, 0.6);
uniform vec3 accent : source_color = vec3(1.0);
uniform vec3 air : source_color = vec3(0.5, 0.8, 1.0);
uniform float air_strength = 0.6;
uniform float reveal = 1.0; // 0 = undiscovered silhouette
uniform float flare = 0.0;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	return 0.52 * noise(p) + 0.27 * noise(p * 2.1 + 3.1) + 0.14 * noise(p * 4.3 + 7.7) + 0.07 * noise(p * 8.9 + 1.3);
}

// Round basins with a bright lip. x: floor 0..1, y: lip 0..1
vec2 craters(vec3 n, float scale, float density) {
	vec3 p = n * scale + seed;
	vec3 cell = floor(p);
	vec2 result = vec2(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec3 c = cell + vec3(float(x), float(y), 0.0);
			float pick = hash(c + 5.0);
			if (pick > density) {
				continue;
			}
			vec3 centre = c + 0.5 + 0.3 * vec3(hash(c) - 0.5, hash(c + 1.7) - 0.5, 0.0);
			float d = length((p - centre).xy);
			float r = 0.18 + 0.26 * hash(c + 9.1);
			result.x = max(result.x, 1.0 - smoothstep(r * 0.86, r * 0.92, d));
			result.y = max(result.y, smoothstep(r * 0.86, r * 0.92, d) * (1.0 - smoothstep(r * 1.06, r * 1.13, d)));
		}
	}
	return result;
}

// The lit ground at a point of the disc, `q` in planet radii.
vec3 ground(vec2 q, float time) {
	float z = sqrt(max(0.0, 1.0 - dot(q, q)));
	vec3 n = vec3(q, z);
	vec3 s = n + seed;

	vec3 color = mid;
	vec3 glow = vec3(0.0);
	float soft = 0.02;
	if (kind == 0) {
		float land = fbm(s * 2.1);
		color = mix(deep, mid, smoothstep(0.40, 0.40 + soft, land));
		color = mix(color, vec3(0.93, 0.86, 0.62), smoothstep(0.485, 0.485 + soft, land));
		color = mix(color, high, smoothstep(0.51, 0.51 + soft, land));
		color = mix(color, high * 0.78, smoothstep(0.60, 0.60 + soft, land));
		color = mix(color, accent, smoothstep(0.80, 0.83, abs(n.y) + 0.12 * fbm(s * 5.0)));
		float cloud = fbm(vec3(n.x * 1.6 + time * 0.012, n.y * 4.2, n.z * 1.6) + seed + 11.0);
		color = mix(color, vec3(1.0), 0.88 * smoothstep(0.57, 0.60, cloud));
	} else if (kind == 1) {
		float tone = fbm(s * 2.6);
		color = mix(mid, deep, smoothstep(0.50, 0.50 + soft, tone));
		vec2 big = craters(n, 2.6, 0.55);
		vec2 small = craters(n + 3.3, 6.0, 0.45);
		color = mix(color, deep * 0.88, max(big.x, small.x * 0.8));
		color = mix(color, high, max(big.y, small.y));
	} else if (kind == 2) {
		float crust = fbm(s * 2.4);
		color = mix(deep, mid, smoothstep(0.46, 0.46 + soft, crust));
		float crack = abs(fbm(s * 3.0 + 5.0) - 0.5);
		float river = 1.0 - smoothstep(0.012, 0.030, crack);
		float hot = 0.75 + 0.25 * sin(time * 0.8 + crust * 20.0);
		color = mix(color, accent, river);
		glow = accent * river * hot * 1.3 + high * (1.0 - smoothstep(0.0, 0.010, crack)) * hot;
	} else if (kind == 3) {
		float dune = fbm(vec3(n.x * 1.6, n.y * 5.5 + 0.6 * sin(n.x * 3.0), n.z * 1.6) + seed);
		color = mix(mid, high, smoothstep(0.50, 0.50 + soft, dune));
		color = mix(color, deep, smoothstep(0.60, 0.60 + soft, dune));
		float canyon = abs(fbm(s * 2.3 + 9.0) - 0.5);
		color = mix(color, deep * 0.8, 1.0 - smoothstep(0.008, 0.018, canyon));
		color = mix(color, accent, smoothstep(0.86, 0.89, -n.y + 0.10 * fbm(s * 6.0)));
	} else if (kind == 4) {
		float tone = fbm(s * 3.2);
		color = mix(mid, deep, smoothstep(0.50, 0.50 + soft, tone));
		vec2 pit = craters(n, 3.4, 0.7);
		color = mix(color, deep * 0.8, pit.x);
		color = mix(color, high, pit.y);
		color = mix(color, accent, smoothstep(0.64, 0.66, fbm(s * 5.0 + 4.0)));
	} else if (kind == 5) {
		float wave = n.y + 0.035 * sin(n.x * 5.0 + time * 0.05 + seed) + 0.05 * (fbm(vec3(n.x * 2.0 + time * 0.02, n.y * 9.0, seed)) - 0.5);
		float band = fract(wave * 3.4 + 0.2);
		color = mix(mid, high, smoothstep(0.30, 0.34, band) * (1.0 - smoothstep(0.62, 0.66, band)));
		color = mix(color, deep, smoothstep(0.80, 0.84, band));
		vec2 eye = (q - vec2(0.32, 0.30)) * vec2(1.0, 1.9);
		float storm = length(eye);
		color = mix(color, accent, 1.0 - smoothstep(0.20, 0.22, storm));
		color = mix(color, high, smoothstep(0.12, 0.13, storm) * (1.0 - smoothstep(0.15, 0.16, storm)));
	} else {
		float sheet = fbm(s * 2.2);
		color = mix(mid, high, smoothstep(0.48, 0.48 + soft, sheet));
		float crack = abs(fbm(s * 3.6 + 2.0) - 0.5);
		color = mix(color, deep, 1.0 - smoothstep(0.010, 0.020, crack));
		color = mix(color, accent, smoothstep(0.62, 0.64, sheet));
	}

	// Three tones of light with a slightly soft edge, warm by day, ink by night.
	vec3 to_star = normalize(vec3(light, 0.42));
	float lambert = dot(n, to_star);
	float day = smoothstep(-0.10, 0.02, lambert) * 0.66 + smoothstep(0.34, 0.44, lambert) * 0.34;
	vec3 night = color * vec3(0.20, 0.24, 0.46);
	vec3 lit = color * mix(vec3(0.90, 0.92, 0.95), vec3(1.0, 0.96, 0.86), smoothstep(0.2, 0.9, lambert)) * (1.0 + 0.16 * flare);
	color = mix(night, lit, day) + glow;
	return color;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * extent;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float edge = 1.0;
	if (kind == 4) {
		edge += 0.035 * sin(angle * 5.0 + seed) + 0.025 * sin(angle * 9.0 + seed * 2.3);
	}
	float aa = fwidth(r) * 0.9;
	float body = 1.0 - smoothstep(edge - aa, edge + aa, r);
	vec2 q = p / edge;
	// Far away many details share one pixel: look several times and average.
	float pixel = max(fwidth(p.x), fwidth(p.y));
	int looks = pixel > 0.022 ? 4 : pixel > 0.009 ? 2 : 1;
	if (r > edge + pixel) {
		looks = 0; // only air out here
	}
	vec3 color = vec3(0.0);
	for (int i = 0; i < looks; i++) {
		for (int k = 0; k < looks; k++) {
			vec2 at = q + ((vec2(float(i), float(k)) + 0.5) / float(looks) - 0.5) * pixel;
			color += ground(at / max(1.0, length(at)), TIME);
		}
	}
	color /= max(1.0, float(looks * looks));
	// Air glowing just inside the rim on the day side.
	float inner = pow(clamp(r / edge, 0.0, 1.0), 7.0);
	float facing = smoothstep(-0.35, 0.7, dot(normalize(p + 1e-5), normalize(light)));
	color = mix(color, air, clamp(inner * air_strength * (0.10 + 0.62 * facing), 0.0, 0.85));

	float halo_r = (r - edge) / (extent - edge);
	float halo = pow(clamp(1.0 - halo_r, 0.0, 1.0), 5.0) * air_strength * (0.10 + 0.62 * facing);
	vec3 rgb = mix(air, color, body);
	float alpha = max(body, halo * (1.0 - body));

	// Unsettled: the same world as an ink drawing, only hinting at its colours.
	vec3 ink = vec3(0.09, 0.12, 0.26) + 0.10 * inner + dot(rgb, vec3(0.30, 0.42, 0.28)) * vec3(0.34, 0.40, 0.62);
	rgb = mix(ink, rgb, reveal * reveal);
	COLOR = vec4(rgb, alpha * mix(0.75, 1.0, reveal)) * COLOR;
}
