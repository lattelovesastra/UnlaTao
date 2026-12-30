shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float spin = atan(p.y, p.x) * 3.0 + 9.0 * r + TIME * 2.3;
	float wave = fract(r * 3.2 + TIME * 0.65 + 0.08 * sin(spin));
	float curl = smoothstep(0.7, 1.0, wave) * (0.5 + 0.5 * cos(spin));
	vec3 tint = mix(vec3(0.035, 0.02, 0.26), vec3(0.02, 0.78, 1.4), r * r);
	ALBEDO = tint + vec3(0.21, 0.93, 1.45) * (curl + smoothstep(0.87, 1.0, r));
	ALPHA = 0.6 + 0.4 * r;
}
