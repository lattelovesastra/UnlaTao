extends RefCounted

const INK := Color(0.09, 0.08, 0.13)
const PEN := Color(0.15, 0.17, 0.32)
const PAPER := Color(1.0, 0.97, 0.9)
const NIGHT := Color(0.16, 0.14, 0.24)
const RULE := Color(0.55, 0.72, 0.95, 0.45)
const MARGIN := Color(0.95, 0.45, 0.45, 0.55)
const RED := Color(1.0, 0.42, 0.38)
const YELLOW := Color(1.0, 0.84, 0.3)
const BLUE := Color(0.42, 0.68, 1.0)
const GREEN := Color(0.48, 0.86, 0.5)
const PINK := Color(1.0, 0.58, 0.8)
const PURPLE := Color(0.72, 0.58, 1.0)
const ORANGE := Color(1.0, 0.66, 0.3)
const SKY := Color(0.6, 0.84, 1.0)
const TAPES := [Color(1.0, 0.84, 0.3, 0.7), Color(0.6, 0.84, 1.0, 0.7), Color(1.0, 0.58, 0.8, 0.7), Color(0.48, 0.86, 0.5, 0.7)]

static var _tex := {}
static var palette := Theme.new()
static var dark := false
static var _shade := Gradient.new()


static func set_dark(enabled: bool) -> void:
	dark = enabled
	var text := Color("f5f4ff") if dark else PEN
	var surface := Color("303955") if dark else PAPER
	var edge := Color("526182") if dark else Color.WHITE
	var ink := text if dark else INK
	palette.set_stylebox("panel", "PanelContainer", page())
	palette.set_color("font_color", "Label", text)
	palette.set_color("font_color", "Warning", Color("ff9ba7") if dark else Color("ae2440"))
	palette.set_color("font_color", "Button", ink)
	palette.set_color("font_focus_color", "Button", ink)
	palette.set_color("icon_normal_color", "Button", ink)
	palette.set_color("font_disabled_color", "Button", Color(ink, 0.6))
	var normal := box(surface, edge, 5, 16, 5, 8)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	palette.set_stylebox("normal", "Button", normal)
	palette.set_stylebox("disabled", "Button", box(surface.darkened(0.16), edge, 5, 16, 0, 8))
	for key in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		palette.set_color(key, "CheckButton", text)
	for key in ["font_color", "font_uneditable_color", "caret_color"]:
		palette.set_color(key, "LineEdit", text)
	palette.set_color("font_placeholder_color", "LineEdit", Color(text, 0.72))
	palette.set_color("font_selected_color", "LineEdit", PEN)
	palette.set_color("selection_color", "LineEdit", SKY)
	palette.set_stylebox("normal", "LineEdit", box(Color("141a2c") if dark else Color.WHITE, edge if dark else PEN, 2, 9, 0, 9))
	palette.set_stylebox("read_only", "LineEdit", box(surface, edge if dark else PEN, 2, 9, 0, 9))
	palette.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, BLUE, 3, 9, 0, 9))
	var track := box(Color(text, 0.25), Color.TRANSPARENT, 0, 4, 0, 4)
	palette.set_stylebox("slider", "HSlider", track)
	var tint := Color("080d20") if dark else Color("fff5d9")
	_shade.set_color(0, Color(tint, 0.95 if dark else 0.76))
	_shade.set_color(1, Color(tint, 0.22 if dark else 0.0))


static func png(id: String) -> ImageTexture:
	var image := Image.new()
	image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://icons/%s.png" % id))
	return ImageTexture.create_from_image(image)


static func backdrop(parent: Control) -> TextureRect:
	parent.theme = palette
	var shade := TextureRect.new()
	var texture := GradientTexture2D.new()
	texture.gradient = _shade
	texture.fill_to = Vector2(0.62, 0)
	shade.texture = texture
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(shade)
	return shade


static func box(fill: Color, border := Color(1, 1, 1), bw := 5, radius := 14, shadow := 6, margin := 12.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	if shadow > 0:
		s.shadow_color = Color(0.0, 0.0, 0.0, 0.3)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(shadow * 0.3, shadow * 0.6)
	return s


static func sticker(fill: Color, margin := 12.0, shadow := 6) -> StyleBoxFlat:
	return box(fill, Color(1, 1, 1), 5, 16, shadow, margin)


static func page() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("1d2439") if dark else PAPER
	s.set_corner_radius_all(6)
	s.set_content_margin_all(28)
	s.content_margin_left = 84
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	s.shadow_size = 22
	s.shadow_offset = Vector2(0, 10)
	return s


static func decorate(p: Control, seed_v := 0) -> void:
	p.theme = palette
	p.draw.connect(func() -> void:
		var sz := p.size
		var line := Color(RULE, 0.15) if dark else RULE
		var y := 86.0
		while y < sz.y - 14.0:
			p.draw_line(Vector2(10, y), Vector2(sz.x - 10, y), line, 1.5, true)
			y += 34.0
		p.draw_line(Vector2(62, 8), Vector2(62, sz.y - 8), MARGIN, 2.0, true)
		var hy := 34.0
		while hy < sz.y - 20.0:
			p.draw_circle(Vector2(26, hy), 9.0, Color("0d1020") if dark else Color(0.2, 0.18, 0.25))
			p.draw_arc(Vector2(26, hy - 8.0), 11.0, PI * 1.05, PI * 1.95, 12, Color(0.55, 0.56, 0.62), 4.0, true)
			hy += 42.0
		var t1: Color = TAPES[seed_v % TAPES.size()]
		var t2: Color = TAPES[(seed_v + 1) % TAPES.size()]
		_tape(p, Vector2(sz.x - 70, 4), 0.5, t1)
		_tape(p, Vector2(sz.x * 0.45, sz.y - 6), -0.08, t2))


static func _tape(ci: CanvasItem, at: Vector2, ang: float, c: Color) -> void:
	ci.draw_set_transform(at, ang, Vector2.ONE)
	var w := 110.0
	var h := 30.0
	var pts := PackedVector2Array()
	for i in 7:
		pts.append(Vector2(-w * 0.5 + w * i / 6.0, -h * 0.5 + (3.0 if i % 2 == 1 else 0.0)))
	for i in 7:
		pts.append(Vector2(w * 0.5 - w * i / 6.0, h * 0.5 - (3.0 if i % 2 == 1 else 0.0)))
	ci.draw_colored_polygon(pts, c)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func pen(text: String, size: int, alpha := 1.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.self_modulate.a = alpha
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func label(text: String, size: int, c := PAPER, outline := true) -> Label:
	var l := pen(text, size)
	l.add_theme_color_override("font_color", c)
	if outline:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", maxi(6, size / 4))
	return l


static func heading(text: String, size: int, marker := YELLOW) -> Label:
	var l := label(text, size, PEN, false)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(marker, 0.85)
	s.set_corner_radius_all(4)
	s.content_margin_left = 8
	s.content_margin_right = 10
	s.content_margin_top = -2
	s.content_margin_bottom = 0
	s.skew = Vector2(-0.15, 0)
	l.add_theme_stylebox_override("normal", s)
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return l


static func button(b: Button, accent: Color, size := 26, wide := 0.0) -> Button:
	b.add_theme_font_size_override("font_size", size)
	for st: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, INK)
	var hover := sticker(accent, 8, 12)
	var pressed := sticker(accent.darkened(0.1), 8, 2)
	for style in [hover, pressed]:
		style.content_margin_left = 16
		style.content_margin_right = 16
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("hover_pressed", pressed)
	if wide > 0.0:
		b.custom_minimum_size.x = wide
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	b.focus_entered.connect(func() -> void: wobble(b, 1.05, -1.5))
	b.focus_exited.connect(func() -> void: wobble(b, 1.0, 0.0))
	return b


static func slider(s: HSlider, accent: Color) -> void:
	var fill := box(accent, Color.TRANSPARENT, 0, 4, 0, 4)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob := _knob(accent)
	s.add_theme_icon_override("grabber", knob)
	s.add_theme_icon_override("grabber_highlight", _knob(accent.lightened(0.2)))


static func toggle(c: CheckButton, accent: Color) -> void:
	c.add_theme_icon_override("checked", _switch(true, accent))
	c.add_theme_icon_override("unchecked", _switch(false, accent))
	c.add_theme_icon_override("checked_mirrored", _switch(true, accent))
	c.add_theme_icon_override("unchecked_mirrored", _switch(false, accent))
	var clear := StyleBoxEmpty.new()
	for k: String in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		c.add_theme_stylebox_override(k, clear)


static func _aa_img(w: int, h: int, f: Callable) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, f.call(Vector2(x + 0.5, y + 0.5)))
	return ImageTexture.create_from_image(img)


static func _knob(c: Color) -> ImageTexture:
	var key := "knob%d" % c.to_rgba32()
	if _tex.has(key):
		return _tex[key]
	var t := _aa_img(30, 30, func(p: Vector2) -> Color:
		var d := p.distance_to(Vector2(15, 14))
		var sh := clampf(13.5 - p.distance_to(Vector2(15, 16.5)), 0.0, 1.0) * 0.3
		if d < 8.5:
			return Color(1, 1, 1).lerp(c, clampf(8.5 - d, 0.0, 1.0))
		if d < 12.0:
			var a := clampf(12.0 - d, 0.0, 1.0)
			return Color(1, 1, 1, a)
		return Color(0, 0, 0, sh))
	_tex[key] = t
	return t


static func _switch(on: bool, c: Color) -> ImageTexture:
	var key := "sw%s%d" % [on, c.to_rgba32()]
	if _tex.has(key):
		return _tex[key]
	var fill := c if on else Color(0.78, 0.76, 0.74)
	var kx := 39.0 if on else 17.0
	var t := _aa_img(56, 32, func(p: Vector2) -> Color:
		var q := Vector2(clampf(p.x, 16.0, 40.0), 16.0)
		var d := p.distance_to(q)
		var kd := p.distance_to(Vector2(kx, 16.0))
		if kd < 9.0:
			return fill.lerp(Color(1, 1, 1), clampf(9.0 - kd, 0.0, 1.0))
		if d < 11.0:
			return fill
		if d < 15.0:
			return Color(1, 1, 1, clampf(15.0 - d, 0.0, 1.0))
		return Color(0, 0, 0, 0))
	_tex[key] = t
	return t


# One reversible transition per control, independent of pause, hitstop and slow motion.
static func motion(c: Control) -> Tween:
	if c.has_meta("motion"):
		(c.get_meta("motion") as Tween).kill()
	var tw := c.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	c.set_meta("motion", tw)
	return tw


static func active(c: Control) -> bool:
	return c.visible and c.mouse_behavior_recursive != Control.MOUSE_BEHAVIOR_DISABLED


static func panel(root: Control, on: bool, sheet: Control = null) -> void:
	if active(root) == on:
		return
	var tw := motion(root)
	# Release clicks and focus immediately, even while the old sheet is still fading.
	root.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if on else Control.MOUSE_BEHAVIOR_DISABLED
	root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if on else Control.FOCUS_BEHAVIOR_DISABLED
	var small := Vector2.ONE * 0.94
	if not root.visible:
		root.modulate.a = 0.0
		if sheet:
			sheet.scale = small
		root.show()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if on else Tween.EASE_IN)
	tw.tween_property(root, "modulate:a", 1.0 if on else 0.0, 0.17 if on else 0.12)
	if sheet:
		# Slide the columns in from the left; lift the notebooks from below.
		sheet.pivot_offset_ratio = Vector2(-0.9, 0.5) if sheet is VBoxContainer else Vector2(0.5, 1.12)
		tw.parallel().tween_property(sheet, "scale", Vector2.ONE if on else small, 0.24 if on else 0.12)
	if not on:
		tw.tween_callback(root.hide)


static func fade_in(c: Control) -> void:
	motion(c).tween_property(c, "modulate:a", 1.0, 0.16).from(0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


static func wobble(c: Control, sc: float, deg: float) -> void:
	if not c.is_inside_tree():
		return
	var tw := motion(c)
	tw.tween_property(c, "scale", Vector2.ONE * sc, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(c, "rotation_degrees", deg, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func pop_in(c: Control, delay := 0.0) -> void:
	c.scale = Vector2.ONE * 0.6
	c.modulate.a = 0.0
	var tw := c.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	tw.tween_interval(delay)
	tw.tween_property(c, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(c, "modulate:a", 1.0, 0.12)


static func burst(ci: CanvasItem, center: Vector2, r: float, spikes: int, fill: Color, seed_v := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in spikes * 2:
		var a := TAU * i / (spikes * 2) + seed_v
		var rr := r if i % 2 == 0 else r * (0.62 + 0.08 * sin(i * 2.3 + seed_v * 5.0))
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	var outer := PackedVector2Array()
	for p in pts:
		outer.append(p + (p - center).normalized() * 5.0)
	ci.draw_colored_polygon(outer, Color(1, 1, 1, fill.a))
	ci.draw_colored_polygon(pts, fill)
