shader_type sky;

float star_noise(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(0.0, d.y);
	if (AT_CUBEMAP_PASS) {
		COLOR = mix(vec3(0.65, 0.6, 0.84), vec3(0.19, 0.32, 0.7), abs(d.y));
	} else {
		vec3 col = mix(vec3(0.97, 0.52, 0.36), vec3(0.16, 0.20, 0.55), smoothstep(0.0, 0.22, h));
		col = mix(col, vec3(0.009, 0.015, 0.11), smoothstep(0.1, 0.68, h));
		vec2 grid = vec2(atan(d.x, -d.z) * 55.0, asin(h) * 55.0);
		vec2 f = abs(fract(grid) - 0.5);
		float star = star_noise(floor(grid));
		float size = mix(0.025, 0.095, step(0.994, star));
		col += step(0.92, star) * (1.0 - smoothstep(size, size + 0.055, length(f))) * smoothstep(0.12, 0.38, h);

		// Project the tilted rings onto the same plane as the striped planet.
		vec3 center = normalize(vec3(-0.49, 0.45, -1.0));
		vec3 side = normalize(cross(center, vec3(0.0, 1.0, 0.0)));
		vec2 p = vec2(dot(d, side), dot(d, cross(side, center)));
		p = mat2(vec2(0.954, -0.3), vec2(0.3, 0.954)) * p;
		float r = length(p) / 0.21;
		float ring = length(p * vec2(1.0, 4.7));
		if (dot(d, center) > 0.0) {
			col += vec3(0.32, 0.07, 0.03) * exp(-4.0 * abs(r - 1.0));
			if (r < 1.0) {
				float z = sqrt(max(1.0 - r * r, 0.0));
				float stripe = p.y * 34.0 + z * 1.3;
				float bands = 0.5 + 0.25 * sin(stripe * 2.0) + 0.18 * cos(stripe * 3.0) + 0.07 * sin(stripe * 12.0);
				vec3 gas = mix(vec3(1.08, 0.19, 0.085), vec3(1.7, 0.86, 0.37), bands);
				col = mix(vec3(0.24, 0.066, 0.21), gas, smoothstep(-0.75, 0.25, z + 4.0 * p.y - p.x * 2.0));
			}
			if ((r >= 1.0 || p.y < 0.0) && ring > 0.265 && ring < 0.43) {
				float band = step(0.02, abs(ring - 0.365)) + step(0.394, ring);
				col = mix(col, vec3(1.65, 1.12, 0.72), band * 0.45);
			}
		}
		float moon = length(d - normalize(vec3(0.77, 0.37, -1.0)));
		col += vec3(0.65, 1.1, 1.4) * (1.0 - smoothstep(0.048, 0.05, moon) + 0.25 * exp(-11.0 * moon));
		COLOR = col;
	}
}
