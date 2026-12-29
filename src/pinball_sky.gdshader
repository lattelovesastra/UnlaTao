shader_type sky;

float hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(0.0, d.y);
	if (AT_CUBEMAP_PASS) {
		COLOR = mix(vec3(0.56, 0.4, 0.5), vec3(0.18, 0.13, 0.48), sqrt(abs(d.y)));
	} else {
		vec3 col = mix(vec3(1.0, 0.29, 0.085), vec3(0.44, 0.042, 0.31), smoothstep(0.0, 0.28, h));
		col = mix(col, vec3(0.032, 0.012, 0.19), smoothstep(0.12, 0.77, h));
		float az = atan(d.x, -d.z) / (2.0 * PI) + 0.5;
		vec2 uv = vec2(az * 112.0, h * 18.0);
		vec2 p = abs(fract(uv) - 0.5);
		float sparkle = 1.0 - smoothstep(0.0, 0.035, min(p.x, p.y) + 0.24 * max(p.x, p.y));
		col += sparkle * step(0.78, hash(floor(uv))) * smoothstep(0.2, 0.6, h);
		// Striped sunset over a two-layer toy skyline.
		vec3 sun = normalize(vec3(0.0, 0.72, -1.0));
		float r = length(d - sun);
		col += vec3(0.58, 0.16, 0.045) * exp(-6.0 * r);
		float gap = clamp((sun.y + 0.025 - h) * 4.5, 0.0, 0.78);
		float stripes = gap > 0.0 ? smoothstep(gap - 0.025, gap + 0.025, fract(h * 42.0)) : 1.0;
		vec3 light = mix(vec3(1.65, 0.18, 0.16), vec3(2.1, 1.55, 0.38), smoothstep(sun.y - 0.11, sun.y + 0.08, h));
		col = mix(col, light, (1.0 - smoothstep(0.131, 0.134, r)) * stripes);
		for (int i = 0; i < 2; i++) {
			float layer = float(i);
			float x = az * (142.0 - layer * 46.0);
			float roof = (0.25 + 0.75 * hash(vec2(floor(x), layer))) * (0.15 - layer * 0.065);
			vec2 cells = vec2(x * 4.0, h * 114.0);
			vec2 pane = abs(fract(cells) - 0.5);
			float lit = step(0.81, hash(floor(cells))) * step(max(pane.x, pane.y), 0.21);
			vec3 tower = mix(vec3(0.23, 0.047, 0.25), vec3(0.06, 0.024, 0.14), layer);
			tower += vec3(0.62, 0.29, 0.08) * lit * smoothstep(0.0, 0.015, h);
			col = mix(col, tower, 1.0 - smoothstep(roof - 0.001, roof, h));
		}
		COLOR = col;
	}
}
