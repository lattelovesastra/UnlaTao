shader_type canvas_item;
render_mode unshaded;

uniform vec2 origin;
uniform float progress : hint_range(0.0, 1.0);
uniform vec4 ink : source_color;

void fragment() {
	// Work in units of screen height, even on an ultrawide viewport.
	vec2 aspect = vec2(TEXTURE_PIXEL_SIZE.y / TEXTURE_PIXEL_SIZE.x, 1.0);
	vec2 p = (UV - origin) * aspect;
	float reach = length(max(origin, 1.0 - origin) * aspect);
	float radius = mix(-0.06, reach + 0.11, progress);
	float a = atan(p.y, p.x + 0.00001);
	float ripple = sin(a * 7.0 + progress * 4.0) + 0.5 * cos(a * 13.0 - progress * 6.0);
	float d = length(p) - radius + ripple * min(0.014, length(p) * 0.06);
	float old = smoothstep(-0.044, 0.044, d);
	float wash = 0.25 * (1.0 - smoothstep(0.0, 0.046, abs(d)));
	float line = 1.0 - smoothstep(0.001, 0.0035, abs(d));
	float dash = 1.0 - smoothstep(0.001, 0.0025, abs(d + 0.018 + ripple * 0.003));
	float paint = wash + 0.65 * line + 0.5 * dash * smoothstep(-0.2, 0.3, sin(a * 56.0));
	float alpha = mix(old, 1.0, paint);
	COLOR = vec4(mix(COLOR.rgb, ink.rgb, paint / max(alpha, 0.001)), alpha);
}
