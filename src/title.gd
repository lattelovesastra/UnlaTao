extends CanvasLayer

const UI := preload("res://ui.gd")

const Ach := preload("res://ach.gd")
const Skins := preload("res://skins.gd")
const Wardrobe := preload("res://wardrobe.gd")
const Armory := preload("res://armory.gd")

var main: Node
var wave_mat := ShaderMaterial.new()
var menu_time := 0.0
var root: Control
var col := VBoxContainer.new()
var first: Button
var slots := CenterContainer.new()
var rows := VBoxContainer.new()
var run_mode := "evil"
var confirming := false
var map_mode: Label
var maps := ColorRect.new()
var maps_center := CenterContainer.new()
var map_cards := HBoxContainer.new()
var sandbox_btn: Button
var sandbox_cards := HBoxContainer.new()
var sandbox_hint: Label
var wardrobe: Wardrobe
var armory := Armory.new()
var armory_btn: Button
var outfit_btn: Button
var skins_btn: Button
var skins_panel: Control
var skins_center := CenterContainer.new()
var skins_rows: VBoxContainer
var skins_back: Button
var skins_coins: Label
var skins_roll: Button
var skins_msg: Label
var ach_btn: Button
var ach_panel: Control
var ach_center := CenterContainer.new()
var ach_rows: VBoxContainer
var ach_back: Button


func _ready() -> void:
	layer = 8
	var waves := ColorRect.new()
	wave_mat.shader = preload("res://waves.gdshader")
	wave_mat.set_shader_parameter("tilkayo", UI.png("tilkayo_sticker"))
	wave_mat.set_shader_parameter("latte", UI.png("latte_sticker"))
	waves.material = wave_mat
	waves.mouse_filter = Control.MOUSE_FILTER_IGNORE
	waves.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(waves)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.hide()
	root.theme = UI.palette
	add_child(root)
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 0
	col.anchor_bottom = 1
	col.offset_left = -290
	col.offset_right = 290
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	root.add_child(col)
	var logo := UI.label(ProjectSettings.get_setting("application/config/name"), 100, Color.WHITE)
	logo.add_theme_color_override("font_shadow_color", UI.YELLOW)
	logo.add_theme_constant_override("shadow_outline_size", 16)
	logo.add_theme_constant_override("shadow_offset_x", 0)
	logo.add_theme_constant_override("shadow_offset_y", 8)
	logo.add_theme_constant_override("outline_size", 16)
	var wordmark := Control.new()
	wordmark.custom_minimum_size.y = 114
	wordmark.draw.connect(func() -> void:
		for side: int in [-1, 1]:
			var p := wordmark.size * 0.5 + Vector2(214 * side, 6 - 20 * side)
			UI.burst(wordmark, p, 23, 4, UI.YELLOW, 0.1)
			UI.burst(wordmark, p + Vector2(27 * side, -21), 9, 4, UI.PAPER, 0.2))
	col.add_child(wordmark)
	wordmark.add_child(logo)
	logo.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	logo.pivot_offset_ratio = Vector2(0.5, 0.5)
	logo.rotation_degrees = -3
	var credit := HBoxContainer.new()
	credit.alignment = BoxContainer.ALIGNMENT_CENTER
	credit.add_theme_constant_override("separation", 20)
	credit.add_child(UI.label("fork of UMG by latte", 23, UI.PAPER))
	var version := UI.label(ProjectSettings.get_setting("application/config/version"), 16, UI.YELLOW)
	version.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	credit.add_child(version)
	col.add_child(credit)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	col.add_child(gap)
	var play := _pair()
	first = _button(play, "evil dudes", func() -> void: main.start("evil"), UI.RED)
	_button(play, "LAN co-op", func() -> void: main.lan.open(), UI.YELLOW)
	var modes := _pair()
	_button(modes, "tutorial", func() -> void: main.start("tutorial"), UI.SKY)
	sandbox_btn = _button(modes, "umod", show_maps.bind(true), UI.GREEN)
	armory.main = main
	armory_btn = _button(col, "", func() -> void:
		close()
		armory.open(), UI.ORANGE)
	armory_btn.size_flags_horizontal = Control.SIZE_FILL
	armory_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	armory_btn.add_theme_stylebox_override("normal", UI.box(UI.YELLOW, UI.PAPER, 4, 16, 5, 10))
	armory_btn.add_theme_color_override("font_color", UI.INK)
	armory.closed.connect(func() -> void:
		_update_counts()
		UI.panel(root, true, col)
		armory_btn.grab_focus())
	add_child(armory)
	var style := _pair()
	outfit_btn = _button(style, "Гардероб", _show_wardrobe, UI.PINK)
	skins_btn = _button(style, "weapon skins", _show_skins, Color(0.55, 0.82, 0.69))
	var options := _pair()
	ach_btn = _button(options, "achievements", _show_ach, UI.YELLOW)
	_button(options, "settings", func() -> void: main.menu.open(), Color.WHITE)
	var exit := _pair()
	if not OS.has_feature("mobile") and not OS.has_feature("editor") and not main.vr_on:
		_button(exit, "play in vr", func() -> void:
			if OS.get_environment("XR_RUNTIME_JSON") == "":
				OS.set_environment("XR_RUNTIME_JSON", main.xr_runtime())
			OS.create_process(OS.get_executable_path(), ["--xr-mode", "on"])
			main.quit(), Color(0.8, 0.6, 1.0))
	_button(exit, "quit", func() -> void: main.quit(), UI.RED)
	_build_links()
	_build_ach()
	_build_skins()
	_build_maps()
	add_child(slots)
	slots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	slots.hide()
	var sheet := PanelContainer.new()
	UI.decorate(sheet, 1)
	slots.add_child(sheet)
	rows.add_theme_constant_override("separation", 16)
	sheet.add_child(rows)
	wardrobe = Wardrobe.new()
	wardrobe.theme = Theme.new()
	wardrobe.theme.default_font = main.I18n.pangolin
	wardrobe.main = main
	wardrobe.closed.connect(func() -> void:
		UI.panel(root, true, col)
		outfit_btn.grab_focus())
	add_child(wardrobe)


func _process(delta: float) -> void:
	if not visible:
		return
	menu_time += delta
	wave_mat.set_shader_parameter("menu_time", menu_time)


func _show_wardrobe() -> void:
	close()
	wardrobe.open()


func back() -> bool:
	if UI.active(main.lan.panel):
		main.lan.back()
	elif UI.active(maps):
		if run_mode == "umod":
			open()
			sandbox_btn.grab_focus()
		else:
			show_runs(run_mode)
	elif UI.active(slots):
		if confirming:
			show_runs(run_mode)
		elif run_mode == "lan":
			main.lan.back()
		else:
			open()
	elif UI.active(wardrobe):
		wardrobe.back()
	elif UI.active(armory):
		armory.back()
	elif UI.active(ach_panel):
		UI.panel(ach_panel, false, ach_center)
		ach_btn.grab_focus()
	elif UI.active(skins_panel):
		UI.panel(skins_panel, false, skins_center)
		skins_btn.grab_focus()
	else:
		return false
	return true


func _pair() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	col.add_child(row)
	return row


func _button(parent: Control, text: String, cb: Callable, accent: Color) -> Button:
	var b := UI.button(Button.new(), accent, 24, 340.0)
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if parent.get_parent() == col:
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size.x = 0
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _clear_rows() -> void:
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()


func _slot_btn(row: Control, text: String, action: Callable, color: Color) -> Button:
	var button := UI.button(Button.new(), color, 21, 160)
	button.text = text
	button.pressed.connect(action)
	row.add_child(button)
	return button


func show_runs(mode: String, error := "") -> void:
	run_mode = mode
	confirming = false
	_clear_rows()
	rows.add_child(UI.pen("LAN co-op" if mode == "lan" else "Solo runs", 40))
	var focus: Button
	if mode == "lan" and not main.lan.recovery.is_empty():
		focus = _slot_btn(rows, "Resume disconnected match", _continue.bind(main.lan.recovery), UI.YELLOW)
	for slot in range(1, main.Runs.SLOTS + 1):
		var record: Dictionary = main.runs.read_slot(mode, slot)
		var taken := FileAccess.file_exists(main.runs.path(mode, slot))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		rows.add_child(row)
		var text := tr("Unreadable save") if taken else tr("Empty slot")
		if not record.is_empty():
			text = "%s  ·  %s\n%s" % [tr(main.Runs.MAPS[record.arena]), record.date,
				tr("Wave %d  ·  Score %d") % [record.wave.wave, record.wave.score]]
		var summary := UI.pen("%d   %s" % [slot, text], 19)
		summary.custom_minimum_size = Vector2(415, 64)
		summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(summary)
		var resume := _slot_btn(row, "continue", _continue.bind(record), UI.GREEN)
		resume.disabled = record.is_empty()
		var fresh := _slot_btn(row, "New run", _new_run.bind(slot, taken), UI.SKY)
		var remove := _slot_btn(row, "Удалить", _confirm.bind(slot, true), UI.RED)
		remove.disabled = not taken
		if not focus:
			focus = fresh if resume.disabled else resume
	if error != "":
		rows.add_child(UI.pen(error, 20))
	_button(rows, "back", back, UI.ORANGE).custom_minimum_size.x = 180
	UI.panel(root, false, col)
	UI.panel(maps, false, maps_center)
	UI.panel(slots, true, slots)
	focus.grab_focus()


func _continue(record: Dictionary) -> void:
	main.runs.slot = record.slot
	main.play(record.arena, record)


func _new_run(slot: int, taken: bool) -> void:
	if taken:
		_confirm(slot, false)
		return
	main.runs.slot = slot
	show_maps()


func _confirm(slot: int, deleting: bool) -> void:
	_clear_rows()
	confirming = true
	rows.add_child(UI.pen(tr("Delete slot %d?") % slot if deleting else tr("Replace slot %d on save?") % slot, 30))
	if deleting:
		_slot_btn(rows, "Да, удалить", func() -> void:
			var err := DirAccess.remove_absolute(main.runs.path(run_mode, slot))
			show_runs(run_mode, "" if err == OK else "Could not delete save"), UI.RED)
	else:
		_slot_btn(rows, "New run", _new_run.bind(slot, false), UI.SKY)
	_slot_btn(rows, "Отмена", back, UI.ORANGE).grab_focus()


func _build_maps() -> void:
	maps.color = Color(0.02, 0.03, 0.1, 0.65)
	maps.set_anchors_preset(Control.PRESET_FULL_RECT)
	maps.hide()
	add_child(maps)
	maps_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	maps.add_child(maps_center)
	var panel := PanelContainer.new()
	UI.decorate(panel, 1)
	maps_center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 26)
	panel.add_child(v)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 24)
	header.add_child(UI.pen("Choose a map", 44))
	var mode := UI.heading("evil dudes", 22, UI.RED)
	map_mode = mode
	mode.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(mode)
	v.add_child(header)
	map_cards.add_theme_constant_override("separation", 18)
	v.add_child(map_cards)
	_map_card("classic", "Classic arena", UI.SKY)
	_map_card("day", "Surf · Day", UI.YELLOW)
	_map_card("night", "Surf · Night", UI.PURPLE)
	_map_card("pinball", "Pinball", UI.PINK)
	sandbox_cards.add_theme_constant_override("separation", 20)
	sandbox_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(sandbox_cards)
	_map_card("valley", "Valley", UI.GREEN, true)
	_map_card("orbit", "Orbit", UI.SKY, true)
	sandbox_hint = UI.pen("Orbit: blue portals · orange catapults · purple low-gravity fields", 19, 0.9)
	sandbox_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sandbox_hint)
	_button(v, "back", back, UI.SKY).custom_minimum_size.x = 180


func _map_card(id: String, label: String, accent: Color, sandbox := false) -> void:
	var b := UI.button(Button.new(), accent, 23, 352 if sandbox else 254)
	b.text = label
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("icon_max_width", 320 if sandbox else 222)
	b.add_theme_constant_override("v_separation", 8)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_color_override("icon_%s_color" % state, Color.WHITE)
	b.icon = UI.png(id)
	if sandbox:
		b.pressed.connect(main.start.bind("umod", id))
		sandbox_cards.add_child(b)
	else:
		b.pressed.connect(main.play.bind(id, {}))
		map_cards.add_child(b)


func show_maps(sandbox := false) -> void:
	if sandbox:
		run_mode = "umod"
	map_mode.text = "sandbox" if sandbox else ("LAN co-op" if run_mode == "lan" else "evil dudes")
	map_cards.visible = not sandbox
	sandbox_cards.visible = sandbox
	sandbox_hint.visible = sandbox
	UI.panel(slots, false, slots)
	UI.panel(root, false, col)
	UI.panel(maps, true, maps_center)
	(sandbox_cards if sandbox else map_cards).get_child(0).grab_focus()


func _build_ach() -> void:
	ach_panel = Control.new()
	ach_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ach_panel.visible = false
	root.add_child(ach_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ach_panel.add_child(dim)
	ach_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ach_panel.add_child(ach_center)
	var panel := PanelContainer.new()
	UI.decorate(panel, 0)
	ach_center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(UI.pen("achievements", 44))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	ach_rows = VBoxContainer.new()
	ach_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(ach_rows)
	ach_back = _button(v, "back", back, Color.WHITE)


func _show_ach() -> void:
	for c in ach_rows.get_children():
		c.queue_free()
	for a: Array in Ach.LIST:
		var got: bool = main.ach.got.has(a[0])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var medal := Control.new()
		medal.custom_minimum_size = Vector2(48, 48)
		medal.draw.connect(func() -> void:
			var c := Vector2(24, 24)
			if got:
				UI.burst(medal, c, 22.0, 10, UI.YELLOW, 0.3)
				medal.draw_circle(c, 11.0, UI.INK)
				medal.draw_circle(c, 8.0, UI.ORANGE)
			else:
				medal.draw_circle(c, 20.0, UI.INK)
				medal.draw_circle(c, 16.0, Color(0.32, 0.3, 0.4))
				medal.draw_string(medal.get_theme_default_font(), c + Vector2(-6, 8), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.5)))
		row.add_child(medal)
		var t := VBoxContainer.new()
		t.add_theme_constant_override("separation", -4)
		t.add_child(UI.pen(a[1], 22, 1.0 if got else 0.65))
		t.add_child(UI.pen(a[2], 15, 0.8 if got else 0.58))
		row.add_child(t)
		ach_rows.add_child(row)
	UI.panel(ach_panel, true, ach_center)
	ach_back.grab_focus()


func _build_skins() -> void:
	skins_panel = Control.new()
	skins_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	skins_panel.visible = false
	root.add_child(skins_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	skins_panel.add_child(dim)
	skins_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	skins_panel.add_child(skins_center)
	var panel := PanelContainer.new()
	UI.decorate(panel, 1)
	skins_center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	v.add_child(head)
	var hl := UI.pen("weapon skins", 40)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hl)
	skins_coins = UI.heading("coins: 0", 24, UI.YELLOW)
	head.add_child(skins_coins)
	var roll_row := HBoxContainer.new()
	roll_row.add_theme_constant_override("separation", 14)
	v.add_child(roll_row)
	skins_roll = _button(roll_row, "roll random skin  (20 coins)", _roll_skin, Color(1.0, 0.85, 0.3))
	skins_roll.custom_minimum_size = Vector2(360, 0)
	skins_msg = UI.pen("", 18, 0.8)
	skins_msg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	roll_row.add_child(skins_msg)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(660, 410)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	skins_rows = VBoxContainer.new()
	skins_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skins_rows.add_theme_constant_override("separation", 8)
	scroll.add_child(skins_rows)
	skins_back = _button(v, "back", back, Color.WHITE)


func _roll_skin() -> void:
	if main.skins.all_owned():
		skins_msg.text = "all skins unlocked!"
		skins_msg.add_theme_color_override("font_color", UI.GREEN if UI.dark else Color("246437"))
		return
	if main.coins.bank < Skins.COST:
		skins_msg.text = tr("need %d coins!") % Skins.COST
		skins_msg.add_theme_color_override("font_color", UI.RED if UI.dark else Color("ae2440"))
		main.sfx.play("hurt", -4.0, 1.4)
		return
	var pick: Dictionary = main.skins.roll(main.coins)
	if not pick.is_empty():
		skins_msg.text = tr("unlocked: %s!") % tr(pick.name)
		skins_msg.add_theme_color_override("font_color", UI.YELLOW if UI.dark else Color("78491a"))
		main.sfx.play("ach")
	_refresh_skins()


func _refresh_skins() -> void:
	_update_counts()
	skins_coins.text = tr("coins: %d") % main.coins.bank
	if main.skins.all_owned():
		skins_roll.text = "all skins unlocked!"
		skins_roll.disabled = true
	else:
		skins_roll.text = tr("roll random skin  (%d coins)") % Skins.COST
		skins_roll.disabled = false
	for c in skins_rows.get_children():
		c.queue_free()
	for s: Dictionary in Skins.LIST:
		var id: String = s.id
		var own: bool = main.skins.has(id)
		var eq: bool = main.skins.equipped == id
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_child(_skin_preview(s, own))
		var t := VBoxContainer.new()
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_constant_override("separation", -4)
		t.add_child(UI.pen(s.name, 22, 1.0 if own else 0.65))
		t.add_child(UI.pen(s.desc, 15, 0.8 if own else 0.58))
		row.add_child(t)
		var act := UI.button(Button.new(), UI.GREEN, 17, 130.0)
		if eq:
			act.text = "equipped"
			act.disabled = true
			act.add_theme_stylebox_override("disabled", UI.box(UI.GREEN, UI.INK, 4, 10, 0, 8.0))
			act.add_theme_color_override("font_disabled_color", UI.INK)
		elif own:
			act.text = "equip"
			act.pressed.connect(func() -> void:
				main.skins.equip(id)
				main.sfx.play("trick", -4.0, 1.25)
				_refresh_skins())
		else:
			act.text = "locked"
			act.disabled = true
		row.add_child(act)
		skins_rows.add_child(row)


func _skin_preview(s: Dictionary, own: bool) -> Control:
	var frame := PanelContainer.new()
	var st := UI.sticker(UI.SKY.lerp(UI.PAPER, 0.4) if own else Color(0.8, 0.79, 0.76), 4.0, 4)
	frame.add_theme_stylebox_override("panel", st)
	var box := Control.new()
	box.custom_minimum_size = Vector2(150, 84)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(box)
	var pivot := Armory.render(box, main.gun.weapon_id, s, Vector2i(300, 168), true)
	var tw := pivot.create_tween().set_loops()
	tw.tween_property(pivot, "rotation:y", TAU, 7.0).from(0.0)
	if not own:
		box.modulate = Color(0.12, 0.11, 0.16)
	return frame


func _show_skins() -> void:
	skins_msg.text = ""
	_refresh_skins()
	UI.panel(skins_panel, true, skins_center)
	skins_roll.grab_focus() if not skins_roll.disabled else skins_back.grab_focus()


func _build_links() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	var tg := UI.button(Button.new(), UI.SKY, 17)
	tg.text = "telegram"
	_link_icon(tg, "telegram")
	tg.pressed.connect(func() -> void: OS.shell_open("https://t.me/umggame"))
	row.add_child(tg)
	var dc := UI.button(Button.new(), UI.PURPLE, 17)
	dc.text = "discord"
	_link_icon(dc, "discord")
	dc.pressed.connect(func() -> void: _toast(dc, "no discord yet sorry :p"))
	row.add_child(dc)
	var gh := UI.button(Button.new(), UI.GREEN, 17)
	gh.text = "github"
	_link_icon(gh, "github")
	gh.pressed.connect(func() -> void: OS.shell_open("https://github.com/lattelovesastra/UnlaTao"))
	row.add_child(gh)


func _link_icon(b: Button, name: String) -> void:
	# The export has ink baked into each icon. Keep its alpha as a tintable mask.
	var image := (load("res://icons/links/%s.png" % name) as Texture2D).get_image()
	if image:
		for y in image.get_height():
			for x in image.get_width():
				image.set_pixel(x, y, Color(Color.WHITE, image.get_pixel(x, y).a))
		b.icon = ImageTexture.create_from_image(image)
	b.add_theme_constant_override("icon_max_width", 21)
	b.add_theme_constant_override("h_separation", 8)
	for k: String in ["icon_hover_color", "icon_focus_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(k, UI.INK)


func _toast(near: Control, text: String) -> void:
	var note := PanelContainer.new()
	note.add_theme_stylebox_override("panel", UI.sticker(UI.YELLOW, 10.0, 8))
	note.add_child(UI.label(text, 20, UI.PEN, false))
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(note)
	note.reset_size()
	note.global_position = near.global_position + Vector2(near.size.x * 0.5 - note.size.x * 0.5, -note.size.y - 12.0)
	note.pivot_offset = note.size * 0.5
	note.rotation_degrees = randf_range(-4.0, 4.0)
	UI.pop_in(note)
	var tw := note.create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(note, "modulate:a", 0.0, 0.3)
	tw.tween_callback(note.queue_free)


func _update_counts() -> void:
	armory_btn.text = "%s  %d/%d    ·    %s    ·    %s" % [tr("Armory"), main.weapons.size(),
		Armory.Weapons.LIST.size(), tr(Armory.Weapons.LIST[main.equipped].name), tr("coins: %d") % main.coins.bank]
	skins_btn.text = tr("weapon skins  %d/%d") % [main.skins.owned_count(), Skins.LIST.size()]
	ach_btn.text = tr("achievements  %d/%d") % [main.ach.total(), Ach.LIST.size()]


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_update_counts()


func open() -> void:
	menu_time = 0.0
	UI.panel(slots, false, slots)
	UI.panel(maps, false, maps_center)
	UI.panel(root, true, col)
	wardrobe.hide()
	ach_panel.visible = false
	skins_panel.visible = false
	_update_counts()
	first.grab_focus()


func close() -> void:
	UI.panel(slots, false, slots)
	UI.panel(maps, false, maps_center)
	UI.panel(root, false, col)
