shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color;
varying float distance_along;

void vertex() {
	// Face the viewer along the beam axis, even when looking down the barrel.
	vec3 axis = MODELVIEW_MATRIX[2].xyz;
	vec3 side = cross(MODELVIEW_MATRIX[3].xyz, axis);
	if (dot(side, side) < 0.00001) {
		side = MODELVIEW_MATRIX[0].xyz;
	}
	float fraction = pow(max(0.5 - VERTEX.z, 0.0), 3.0);
	distance_along = fraction * length(axis);
	vec3 center = MODELVIEW_MATRIX[3].xyz + axis * (0.5 - fraction);
	float flare = mix(0.35, 1.0, smoothstep(0.0, 1.8, distance_along));
	POSITION = PROJECTION_MATRIX * vec4(center + normalize(side) * VERTEX.x * flare, 1.0);
}

void fragment() {
	float d = abs(UV.x * 2.0 - 1.0);
	float pulse = 0.5 + 0.5 * sin(distance_along * 5.0 - TIME * 28.0);
	float core = 1.0 - smoothstep(0.13, 0.29 + pulse * 0.08, d);
	ALBEDO = mix(tint.rgb * (1.45 + pulse * 0.35), vec3(3.0), core);
	ALPHA = 1.0 - smoothstep(0.4, 1.0, d);
}
