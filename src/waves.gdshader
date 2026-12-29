shader_type canvas_item;
render_mode unshaded;

// Draw a folded sheet between two travelling curves. Fade the fine lines into
// their average at tight folds so they don't shimmer as the ribbon turns.
float ribbon(float y, float a, float b, float count) {
	float width = max(abs(a - b), 0.001);
	float v = (y - min(a, b)) / width;
	float u = v * count;
	float du = max(fwidth(u), 0.001);
	float line = 1.0 - smoothstep(0.0, du, abs(fract(u + 0.5) - 0.5));
	line = mix(line, 0.19, smoothstep(0.24, 0.72, du));
	float edge = min(v, 1.0 - v);
	float inside = smoothstep(-fwidth(y), fwidth(y), edge * width);
	float fold = exp(-12.0 * abs(edge));
	float sheen = 0.5 + 0.5 * cos(v * 6.283 + 0.7);
	return inside * (0.075 + 0.22 * sheen + 0.22 * fold + line * 0.42);
}

void fragment() {
	float x = (UV.x - 0.5) * SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float y = UV.y;
	float t = TIME * 0.48;
	vec2 grid = vec2(x, y) * 15.0;
	vec2 f = fract(grid);
	vec2 px = fwidth(grid);
	vec2 cell = mod(floor(grid), 2.0);
	vec2 seams = smoothstep(vec2(0.0), px, min(f, 1.0 - f));
	float check = abs(cell.x - cell.y);
	float base = 0.036 + 0.039 * check + 0.026 * (1.0 - min(seams.x, seams.y));
	float a = 0.49 + 0.18 * sin(4.8 * x - t) + 0.062 * sin(7.5 * x + t * 0.6);
	float b = 0.51 + 0.16 * sin(5.1 * x - t + 2.4) - 0.085 * cos(3.0 * x + t * 0.8);
	float c = 0.61 + 0.17 * cos(4.7 * x + t * 0.76) + 0.055 * sin(8.0 * x - t);
	float d = 0.66 + 0.15 * cos(5.5 * x + t * 0.76 - 1.8);
	float silver = ribbon(y, a, b, 25.0) + 0.66 * ribbon(y, c, d, 19.0);
	silver += 0.32 * ribbon(y, b, c, 12.0);
	float light = smoothstep(0.08, 0.55, UV.x) * (1.0 - 0.3 * smoothstep(0.83, 1.0, UV.x));
	float gray = base + silver * (0.16 + 0.72 * light);
	COLOR = vec4(vec3(gray), 1.0);
}
