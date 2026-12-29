extends Control

signal closed

const UI := preload("res://ui.gd")
const Outfits := preload("res://outfits.gd")
const Preview := preload("res://outfit_preview.gd")
const PALETTE := [
	"090809", "273252", "676d89", "fff0d9", "ffffff", "ffc18d", "bd784f", "704536", "fc614c", "9b3853",
	"ff9739", "ffce46", "a6e962", "40bd82", "6cfbee", "48b0ea", "4790ff", "5849aa", "a186ff", "f582aa",
]

var main: Node
var outfits: Outfits
var selected := 0
var editing := -1
var draft: Dictionary
var tab := "body"
var part := "head"
var confirming := false
var preview: Preview
var center := CenterContainer.new()
var heading: Label
var caption: Label
var name_edit: LineEdit
var create_btn: Button
var back_btn: Button
var gallery: VBoxContainer
var scroll: ScrollContainer
var grid: GridContainer
var edit_btn: Button
var delete_btn: Button
var equip_btn: Button
var gallery_hint: Label
var editor: VBoxContainer
var tabs: HBoxContainer
var choices: HBoxContainer
var color_label: Label
var hex_edit: LineEdit
var palette: GridContainer
var message: Label
var save_btn: Button
var reset_btn: Button


func _ready() -> void:
	outfits = main.outfits
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := PanelContainer.new()
	UI.decorate(page, 2)
	center.add_child(page)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	page.add_child(column)
	var header := _row(column, 16)
	heading = UI.pen("Скины", 42)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(heading)
	name_edit = _field(header, 331, 20)
	name_edit.placeholder_text = "Название скина"
	name_edit.text_changed.connect(func(t: String) -> void:
		draft.name = t
		caption.text = t
		message.text = "")
	create_btn = _button(header, "+ Создать", _edit.bind(true), UI.PINK, 22)
	create_btn.add_theme_stylebox_override("normal", UI.sticker(UI.PINK, 10))
	create_btn.add_theme_color_override("font_color", UI.INK)
	back_btn = _button(header, "Назад", back, UI.SKY, 22)
	var body := _row(column, 22)
	_build_stage(body)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 568
	body.add_child(right)
	_build_gallery(right)
	hidden.connect(_clear.bind(grid))
	_build_editor(right)
	message = UI.pen("", 17)
	message.theme_type_variation = "Warning"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(message)


func _row(parent: Control, gap := 10) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row


func _button(parent: Control, text: String, action: Callable, accent: Color, fs := 18) -> Button:
	var b := UI.button(Button.new(), accent, fs)
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _field(parent: Control, width: float, limit: int) -> LineEdit:
	var field := LineEdit.new()
	field.custom_minimum_size.x = width
	field.size_flags_vertical = SIZE_SHRINK_CENTER
	field.max_length = limit
	field.add_theme_font_size_override("font_size", 21)
	parent.add_child(field)
	return field


func _build_stage(parent: Control) -> void:
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 9)
	parent.add_child(left)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UI.sticker(UI.SKY.lerp(UI.PAPER, 0.18), 6, 8))
	left.add_child(frame)
	preview = Preview.new()
	frame.add_child(preview)
	caption = UI.pen("", 24)
	caption.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	caption.clip_text = true
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(caption)
	var controls := _row(left)
	_button(controls, "<", _turn.bind(-PI / 4), UI.SKY, 21).tooltip_text = "Повернуть влево"
	var run := _button(controls, "Бег", _toggle_run, UI.YELLOW, 20)
	run.size_flags_horizontal = SIZE_EXPAND_FILL
	run.toggle_mode = true
	run.add_theme_stylebox_override("pressed", UI.sticker(UI.YELLOW, 8))
	_button(controls, ">", _turn.bind(PI / 4), UI.SKY, 21).tooltip_text = "Повернуть вправо"


func _turn(angle: float) -> void:
	preview.yaw += angle


func _toggle_run() -> void:
	preview.running = not preview.running


func _build_gallery(parent: Control) -> void:
	gallery = VBoxContainer.new()
	gallery.add_theme_constant_override("separation", 12)
	gallery.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(gallery)
	gallery.add_child(UI.heading("Гардероб", 24, UI.YELLOW))
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	gallery.add_child(scroll)
	# Room for the tilted sticker and shadow at the edge of the scroller.
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	for edge: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 9)
	scroll.add_child(margin)
	grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	margin.add_child(grid)
	var actions := _row(gallery, 12)
	gallery_hint = UI.pen("Создай скин на основе выбранного", 17)
	gallery_hint.size_flags_vertical = SIZE_SHRINK_CENTER
	actions.add_child(gallery_hint)
	edit_btn = _button(actions, "Изменить", _edit.bind(false), UI.YELLOW, 19)
	delete_btn = _button(actions, "Удалить", _delete, UI.RED, 19)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(spacer)
	equip_btn = _button(actions, "Надеть", _equip, UI.GREEN, 20)
	equip_btn.custom_minimum_size.x = 136
	equip_btn.add_theme_stylebox_override("normal", UI.sticker(UI.GREEN, 8))
	equip_btn.add_theme_color_override("font_color", UI.INK)
	equip_btn.add_theme_stylebox_override("disabled", UI.box(UI.GREEN, UI.PEN, 3, 14, 0, 8))
	equip_btn.add_theme_color_override("font_disabled_color", UI.PEN)


func _build_editor(parent: Control) -> void:
	editor = VBoxContainer.new()
	editor.size_flags_vertical = SIZE_EXPAND_FILL
	editor.add_theme_constant_override("separation", 15)
	parent.add_child(editor)
	tabs = _row(editor, 8)
	for key: String in ["body"] + Outfits.SLOTS.keys():
		var title: String = Outfits.SLOTS.get(key, "Тело")
		var b := _button(tabs, title, _show_tab.bind(key), UI.SKY)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.set_meta("key", key)
	choices = _row(editor, 6)
	var colors := _row(editor)
	color_label = UI.heading("", 21, UI.YELLOW)
	color_label.size_flags_vertical = SIZE_SHRINK_CENTER
	colors.add_child(color_label)
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	colors.add_child(gap)
	hex_edit = _field(colors, 130, 7)
	hex_edit.tooltip_text = "Свой цвет: #RRGGBB"
	hex_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	hex_edit.text_changed.connect(_hex_changed)
	palette = GridContainer.new()
	palette.columns = 10
	palette.add_theme_constant_override("h_separation", 8)
	palette.add_theme_constant_override("v_separation", 8)
	editor.add_child(palette)
	for code: String in PALETTE:
		var c := Color(code)
		var b := _button(palette, "", _paint.bind(c), c)
		b.custom_minimum_size = Vector2(45, 44)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.tooltip_text = "#" + code.to_upper()
		b.add_theme_stylebox_override("disabled", UI.sticker(Color(c, 0.45), 5, 0))
		for state in ["hover", "focus", "pressed"]:
			b.add_theme_stylebox_override(state, UI.box(c, UI.INK, 3, 12, 4, 5))
	var spacer := Control.new()
	spacer.size_flags_vertical = SIZE_EXPAND_FILL
	editor.add_child(spacer)
	var actions := _row(editor, 16)
	reset_btn = _button(actions, "Сбросить", _reset, UI.ORANGE, 19)
	save_btn = _button(actions, "Сохранить и надеть", _save, UI.GREEN, 20)
	save_btn.size_flags_horizontal = SIZE_EXPAND_FILL
	save_btn.add_theme_stylebox_override("normal", UI.sticker(UI.GREEN, 8))
	save_btn.add_theme_color_override("font_color", UI.INK)


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _tile(parent: Control, label: String, height: int, action: Callable) -> Control:
	var b := _button(parent, "", action, UI.SKY)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size.y = height
	b.tooltip_text = label
	var picture := Control.new()
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.offset_top = 7
	picture.offset_bottom = -31
	picture.offset_left = 6
	picture.offset_right = -6
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(picture)
	var text := UI.label(label, 15 if parent == choices else 17, UI.PEN, false)
	text.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	text.offset_top = -32
	text.offset_bottom = -5
	text.offset_left = 7
	text.offset_right = -7
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.clip_text = true
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_child(text)
	return picture


func _highlight(b: Button, on: bool) -> void:
	b.add_theme_color_override("font_color", UI.INK)
	var style := UI.box(UI.YELLOW, UI.PEN, 3, 14, 3, 8) if on else UI.sticker(UI.PAPER, 8, 4)
	for state in ["normal", "focus", "hover"]:
		b.add_theme_stylebox_override(state, style if on or state == "normal" else UI.sticker(UI.SKY, 8))


func open() -> void:
	UI.panel(self, true, center)
	_gallery(outfits.active)


func back() -> void:
	if editor.visible:
		_gallery(selected)
	elif confirming:
		_select(selected)
	else:
		UI.panel(self, false, center)
		closed.emit()


func _gallery(index: int) -> void:
	if editor.visible:
		UI.fade_in(gallery)
	editor.hide()
	name_edit.hide()
	_clear(choices)
	gallery.show()
	create_btn.show()
	heading.text = "Скины"
	back_btn.text = "Назад"
	preview.yaw = Preview.FRONT
	_clear(grid)
	for i in outfits.items.size():
		var item := outfits.items[i]
		var pic := _tile(grid, item.name, 148, _select.bind(i))
		if i >= Outfits.PRESETS.size():
			# Player-entered names can coincide with a translation key.
			pic.get_parent().auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
		var actor := Preview.render(pic, Vector2i(264, 208))
		actor.dress(item)
		if i == outfits.active:
			pic.draw.connect(func() -> void:
				var p := Vector2(pic.size.x - 16, 15)
				pic.draw_circle(p, 13, UI.PEN)
				pic.draw_circle(p, 11, UI.GREEN)
				pic.draw_polyline(PackedVector2Array([p + Vector2(-6, 0), p + Vector2(-1, 5), p + Vector2(6, -5)]), UI.INK, 3, true))
	_select(index)
	grid.get_child(index).grab_focus()
	_scroll_to_selection.call_deferred()


func _scroll_to_selection() -> void:
	if grid.get_child_count() > selected:
		scroll.ensure_control_visible(grid.get_child(selected))


func _select(index: int) -> void:
	selected = index
	confirming = false
	var custom := index >= Outfits.PRESETS.size()
	message.text = ""
	edit_btn.visible = custom
	delete_btn.visible = custom
	edit_btn.text = "Изменить"
	delete_btn.text = "Удалить"
	gallery_hint.visible = not custom
	equip_btn.visible = true
	equip_btn.disabled = index == outfits.active
	equip_btn.text = "Надето" if equip_btn.disabled else "Надеть"
	for b: Button in grid.get_children():
		_highlight(b, b.get_index() == index)
	caption.text = outfits.items[index].name if custom else tr(outfits.items[index].name)
	preview.model.dress(outfits.items[index])


func _equip() -> void:
	_finish(outfits.equip(selected))


func _delete() -> void:
	if not confirming:
		confirming = true
		edit_btn.text = "Отмена"
		delete_btn.text = "Да, удалить"
		equip_btn.hide()
		message.text = "Удалить этот скин?"
		edit_btn.grab_focus()
		return
	_finish(outfits.remove(selected))


func _edit(create: bool) -> void:
	if confirming and not create:
		_select(selected)
		return
	confirming = false
	editing = -1 if create else selected
	_clear(grid)
	gallery.hide()
	create_btn.hide()
	editor.show()
	UI.fade_in(editor)
	name_edit.show()
	heading.text = "Новый скин" if create else "Редактор"
	back_btn.text = "Отмена"
	_reset()
	name_edit.grab_focus()
	name_edit.select_all()


func _reset() -> void:
	draft = outfits.items[selected].duplicate()
	if editing < 0:
		var n := 1
		var pattern := tr("Образ %d")
		while outfits.find_name(pattern % n) >= 0:
			n += 1
		draft.name = pattern % n
	name_edit.text = draft.name
	caption.text = draft.name
	preview.model.dress(draft)
	part = "head"
	_show_tab("body")


func _show_tab(key: String) -> void:
	tab = key
	preview.yaw = Preview.FRONT + (PI if key == "back" else 0.0)
	UI.fade_in(choices)
	for b: Button in tabs.get_children():
		_highlight(b, b.get_meta("key") == tab)
	_clear(choices)
	var options: Dictionary = Outfits.PARTS if tab == "body" else Outfits.GEAR[tab]
	for id: String in options:
		var pic := _tile(choices, options[id], 121, _choose.bind(id))
		pic.get_parent().set_meta("key", id)
		if id == "":
			pic.draw.connect(func() -> void:
				var p := pic.size * 0.5
				pic.draw_arc(p, 19, 0, TAU, 40, UI.RED, 5, true)
				pic.draw_line(p - Vector2(13, 13), p + Vector2(13, 13), UI.RED, 5, true))
		elif tab == "body":
			pic.draw.connect(_draw_body.bind(pic, id))
		else:
			var sample := Outfits.BASE.duplicate()
			sample.head = Color("ffc18d")
			sample.shirt = Color("737ba0")
			sample.eyes = UI.INK
			sample[tab] = id
			var actor := Preview.render(pic, Vector2i(162, 150), tab)
			actor.dress(sample)
	_sync_color()


func _draw_body(pic: Control, id: String) -> void:
	var parts := {"head": [Rect2(-9, -31, 18, 18)], "shirt": [Rect2(-14, -11, 28, 24)],
		"arms": [Rect2(-27, -11, 11, 24), Rect2(16, -11, 11, 24)],
		"pants": [Rect2(-13, 15, 12, 19), Rect2(1, 15, 12, 19)],
		"eyes": [Rect2(-5, -24, 3, 5), Rect2(2, -24, 3, 5)]}
	for key: String in parts:
		for rect: Rect2 in parts[key]:
			rect.position += pic.size * 0.5
			var ink: Color = draft[key] if key == id else Color("c2c5d2")
			pic.draw_style_box(UI.box(ink, UI.PEN, 1 if key == "eyes" else 2, 3, 0, 0), rect)
	var at := pic.size - Vector2(13, 11)
	pic.draw_circle(at, 11, UI.PEN)
	pic.draw_circle(at, 9, draft[id])


func _choose(id: String) -> void:
	if tab == "body":
		part = id
	else:
		draft[tab] = id
		preview.model.dress(draft)
	_sync_color()


func _color_key() -> String:
	return part if tab == "body" else tab + "_color"


func _sync_color() -> void:
	var key: String = part if tab == "body" else draft[tab]
	for b: Button in choices.get_children():
		_highlight(b, b.get_meta("key") == key)
	var c: Color = draft[_color_key()]
	hex_edit.text = "#" + c.to_html(false).to_upper()
	hex_edit.editable = key != ""
	hex_edit.visible = key != ""
	if key == "":
		color_label.text = "Выбери аксессуар"
	else:
		var target: String = Outfits.PARTS[key] if tab == "body" else Outfits.GEAR[tab][key]
		color_label.text = tr("Цвет: %s") % tr(target)
	for b: Button in palette.get_children():
		var swatch := Color(PALETTE[b.get_index()])
		var on := swatch.to_rgba32() == c.to_rgba32()
		b.disabled = key == ""
		b.add_theme_stylebox_override("normal", UI.box(swatch, UI.PEN if on else Color.WHITE, 5, 12, 3, 5))
		b.text = "+" if on else ""
		b.add_theme_color_override("font_color", Color.WHITE if c.get_luminance() < 0.38 else UI.INK)
	save_btn.disabled = false
	message.text = ""


func _paint(c: Color) -> void:
	draft[_color_key()] = c
	preview.model.dress(draft)
	if tab == "body":
		for b in choices.get_children():
			b.get_child(0).queue_redraw()
	_sync_color()


func _hex_changed(text: String) -> void:
	var code := text.trim_prefix("#")
	if code.length() != 6 or not Color.html_is_valid(code):
		save_btn.disabled = true
		message.text = "Цвет — 6 знаков, например #FFCE46"
		return
	_paint(Color.html(code))
	hex_edit.caret_column = hex_edit.text.length()


func _save() -> void:
	_finish(outfits.store(draft, editing))


func _finish(error: String) -> void:
	if not error.is_empty():
		message.text = error
		return
	main.apply_outfit()
	main.sfx.play("trick", -4.0, 1.25)
	_gallery(outfits.active)
