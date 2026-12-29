shader_type sky;

uniform bool night = false;

float hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
			mix(hash(i + vec2(0, 1)), hash(i + 1.0), f.x), f.y);
}

float stars(vec2 p) {
	vec2 cell = floor(p);
	float size = hash(cell);
	vec2 d = abs(fract(p) - 0.2 - 0.6 * vec2(hash(cell + 1.0), hash(cell - 1.0)));
	float star = 1.0 - smoothstep(0.01, 0.085, length(d));
	star += step(0.982, size) * (1.0 - smoothstep(0.0, 0.22, max(d.x, d.y) + 4.0 * min(d.x, d.y)));
	return star * smoothstep(0.68, 1.0, size);
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(0.0, d.y);
	// Both sky variants feed the same daylight into the arena's ambient lighting.
	if (AT_CUBEMAP_PASS) {
		COLOR = mix(vec3(0.38, 0.52, 0.76), vec3(0.07, 0.21, 0.57), sqrt(abs(d.y)));
	} else {
		vec3 horizon = night ? vec3(0.18, 0.08, 0.36) : vec3(0.35, 0.63, 0.94);
		vec3 zenith = night ? vec3(0.002, 0.004, 0.025) : vec3(0.012, 0.14, 0.65);
		vec3 col = mix(horizon, zenith, 1.0 - exp(-4.3 * abs(d.y)));
		if (night) {
			vec2 uv = vec2(atan(d.x, -d.z), asin(clamp(h, 0.0, 1.0)));
			col += vec3(0.86, 0.93, 1.0) * stars(uv * 27.0) * smoothstep(0.0, 0.18, h);
		}
		vec3 axis = normalize(vec3(0.07, 0.46, -1.0));
		float r = length(d - axis);
		vec3 disc = night ? vec3(0.86, 1.1, 1.58) : vec3(2.4, 1.6, 0.55);
		col += disc * (0.25 * exp(-6.5 * r) + 0.18 * exp(-30.0 * abs(r - 0.09)));
		if (night) {
			vec2 m = (d.xy - axis.xy) * 11.0;
			float craters = min(length(m - vec2(-0.38, 0.28)) - 0.19, length(m - vec2(-0.53, -0.06)) - 0.09);
			craters = min(craters, length(m - vec2(0.44, -0.34)) - 0.26);
			disc *= 0.65 + 0.35 * smoothstep(0.0, 0.02, craters);
		}
		col = mix(col, disc, 1.0 - smoothstep(0.092, 0.096, r));
		vec2 p = d.xz * 1.55 / (h + 0.08);
		float cloud = noise2(p) + 0.32 * noise2(p * 2.6);
		float bank = smoothstep(0.74, 0.79, cloud) * smoothstep(0.0, 0.09, h) * (1.0 - smoothstep(0.17, 0.5, h));
		vec3 mist = night ? vec3(0.072, 0.068, 0.22) : vec3(0.8, 0.97, 1.12);
		COLOR = mix(col, mist, bank * 0.74);
	}
}
