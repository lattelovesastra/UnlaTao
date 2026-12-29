extends CanvasLayer

const UI := preload("res://ui.gd")
const Controls := preload("res://controls.gd")
const CHOICES := {
	"language": {"ru": "Русский", "en": "English"},
	"theme": {"light": "Light", "dark": "Dark"},
}

var main: Node
var box: Control
var opened: bool:
	get: return UI.active(box)
var shade: TextureRect
var overlay := TextureRect.new()
var ink := ShaderMaterial.new()
var page_main: Control
var page_settings: Control
var page_controls: Control
var page_exit: VBoxContainer
var exit_text: Label
var exit_save: Button
var exit_cancel: Button
var exit_game := false
var saving := false
var subtitle: Label
var heading: Label
var resume: Button
var respawn_btn: Button
var title_btn: Button
var touch_btn: Button
var quit_btn: Button
var controls_btn: Button
var settings_btn: Button
var settings_back: Button
var controls_back: Button
var tab_keys: Button
var tab_pad: Button
var view: Controls
var fullscreen: CheckButton
var checks: Array[CheckButton] = []
var sliders := {}
var languages := {}
var themes := {}


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	box = Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	var dim := ColorRect.new()
	dim.color = Color(UI.NIGHT.r, UI.NIGHT.g, UI.NIGHT.b, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(dim)
	shade = UI.backdrop(box)
	_build_main()
	_build_settings()
	_build_controls()
	for c in [box, shade, page_main, page_settings, page_controls, page_exit]:
		c.hide()
	ink.shader = preload("res://ink.gdshader")
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.hide()
	add_child(overlay)
	get_viewport().size_changed.connect(_clear_overlay)


func _capture() -> bool:
	if main.vr_on or DisplayServer.get_name() == "headless" or Engine.get_frames_drawn() == 0:
		return false
	# Snapshot only at a theme or camera cut. The new screen underneath is already interactive.
	var image := get_viewport().get_texture().get_image()
	if not image or image.is_empty():
		return false
	overlay.texture = ImageTexture.create_from_image(image)
	overlay.modulate.a = 1.0
	overlay.show()
	return true


func fade_scene() -> void:
	if not _capture():
		return
	overlay.material = null
	var tw := UI.motion(overlay)
	tw.tween_property(overlay, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_clear_overlay)


func theme_wave(code: String) -> void:
	if not opened or not UI.active(page_settings) or not _capture():
		return
	overlay.material = ink
	var button: Button = themes[code]
	var center := button.get_global_transform() * (button.size * 0.5)
	ink.set_shader_parameter("origin", center / get_viewport().get_visible_rect().size)
	ink.set_shader_parameter("ink", UI.SKY if code == "dark" else UI.YELLOW)
	ink.set_shader_parameter("progress", 0.0)
	var tw := UI.motion(overlay)
	tw.tween_property(ink, "shader_parameter/progress", 1.0, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(_clear_overlay)


func _clear_overlay() -> void:
	overlay.hide()
	overlay.texture = null


func _button(parent: Control, text: String, cb: Callable, accent := Color.WHITE, size := 26) -> Button:
	var b := UI.button(Button.new(), accent if accent != Color.WHITE else UI.SKY, size, 320.0)
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _column() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.anchor_bottom = 1.0
	col.offset_left = 70.0
	col.offset_right = 560.0
	col.offset_top = 30.0
	col.offset_bottom = -30.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	return col


func _build_main() -> void:
	page_main = _column()
	box.add_child(page_main)
	heading = UI.label("paused", 64, Color.WHITE)
	page_main.add_child(heading)
	subtitle = UI.label("", 20, UI.YELLOW)
	page_main.add_child(subtitle)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	page_main.add_child(gap)
	resume = _button(page_main, "resume", close, Color(0.5, 1.0, 0.6))
	respawn_btn = _button(page_main, "respawn", func() -> void:
		main.respawn()
		close(), Color(1, 1, 1))
	settings_btn = _button(page_main, "settings", _show.bind("settings"), Color(0.5, 0.9, 1.0))
	controls_btn = _button(page_main, "controls", _show.bind("controls"), Color(1.0, 0.85, 0.3))
	touch_btn = _button(page_main, "edit touch buttons", func() -> void:
		close()
		if main.touch:
			main.touch.start_edit(), Color(1, 1, 1))
	title_btn = _button(page_main, "main menu", request_exit.bind(false), Color(1.0, 0.55, 0.45))
	quit_btn = _button(page_main, "quit", request_exit.bind(true), Color(1, 1, 1, 0.6))
	page_exit = _column()
	box.add_child(page_exit)
	page_exit.add_child(UI.label("Leave run?", 44, Color.WHITE))
	exit_text = UI.label("", 20, UI.YELLOW)
	page_exit.add_child(exit_text)
	exit_save = _button(page_exit, "Save and exit", _save_exit, UI.GREEN)
	_button(page_exit, "Exit without saving", finish_exit, UI.RED)
	exit_cancel = _button(page_exit, "Отмена", _show.bind("main"), UI.SKY)


func request_exit(game: bool) -> void:
	if saving:
		return
	exit_game = game
	if main.mode not in ["evil", "lan"]:
		finish_exit()
		return
	if not opened:
		open()
	exit_text.text = tr("Save on host · Slot %d" if main.mode == "lan" else "Slot %d") % main.runs.slot
	_show("exit")


func _save_exit() -> void:
	if main.horde.replica:
		saving = true
		exit_text.text = "Saving…"
		page_exit.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		page_exit.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		main.lan.request_save.rpc_id(1, main.runs.pickups())
	else:
		saved(main.runs.save())


func saved(ok: bool) -> void:
	saving = false
	page_exit.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	page_exit.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if ok:
		finish_exit()
	else:
		exit_text.text = "Save failed · Run still active"
		exit_cancel.grab_focus()


func finish_exit() -> void:
	if opened:
		close()
	if exit_game:
		main.quit()
	else:
		main.open_title()


func _section(parent: Control, text: String) -> void:
	var l := UI.heading(text, 22, UI.YELLOW)
	parent.add_child(l)


func _choices(row: HBoxContainer, key: String) -> Dictionary:
	var caption := UI.heading(key, 20)
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(caption)
	var group := ButtonGroup.new()
	var buttons := {}
	for code: String in CHOICES[key]:
		var b := UI.button(Button.new(), UI.SKY, 19, 105.0)
		b.text = CHOICES[key][code]
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = main.settings[key] == code
		var active := UI.box(UI.YELLOW, UI.PEN, 3, 14, 4, 8)
		b.add_theme_stylebox_override("pressed", active)
		b.add_theme_stylebox_override("hover_pressed", active)
		b.add_theme_stylebox_override("focus", UI.box(Color.TRANSPARENT, UI.BLUE, 3, 14, 0, 8))
		b.remove_theme_color_override("font_focus_color")
		b.pressed.connect(main.set_setting.bind(key, code))
		buttons[code] = b
		row.add_child(b)
	return buttons


func _build_settings() -> void:
	page_settings = CenterContainer.new()
	page_settings.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(page_settings)
	var panel := PanelContainer.new()
	UI.decorate(panel, 0)
	page_settings.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(664, 0)
	v.add_theme_constant_override("separation", 7)
	panel.add_child(v)
	v.add_child(UI.pen("settings", 44))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	v.add_child(row)
	languages = _choices(row, "language")
	row.add_spacer(false)
	themes = _choices(row, "theme")
	_section(v, "aim")
	if main.touch:
		_slider(v, "look speed", 0.1, 4.0, 0.05, "sens")
		_section(v, "touch")
		checks.append(_check(v, "slide by pushing the stick out", "stick_slide"))
		_slider(v, "stick size", 0.6, 2.0, 0.05, "stick_scale")
	else:
		_slider(v, "mouse sensitivity", 0.1, 4.0, 0.05, "sens")
		_slider(v, "stick sensitivity", 0.2, 3.0, 0.05, "pad")
	_section(v, "video")
	_slider(v, "field of view", 70.0, 120.0, 1.0, "fov")
	fullscreen = _check(v, "fullscreen", "fullscreen")
	fullscreen.visible = not OS.has_feature("mobile")
	checks.append(_check(v, "ps1 graphics", "ps1"))
	var third_chk := _check(v, "third person", "third")
	third_chk.visible = not main.vr_on
	checks.append(third_chk)
	checks.append(_check(v, "Show ping in multiplayer", "ping"))
	if main.settings.has("gorilla"):
		var gor_chk := _check(v, "gorilla locomotion", "gorilla")
		gor_chk.visible = main.vr_on
		checks.append(gor_chk)
	_section(v, "audio")
	_slider(v, "volume", 0.0, 1.0, 0.01, "volume")
	_slider(v, "music", 0.0, 1.0, 0.01, "music")
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	v.add_child(gap)
	settings_back = _button(v, "back", _back, Color(1, 1, 1), 22)


func _build_controls() -> void:
	page_controls = CenterContainer.new()
	page_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(page_controls)
	var panel := PanelContainer.new()
	UI.decorate(panel, 2)
	page_controls.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)
	top.add_child(UI.pen("controls", 44))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	tab_keys = _button(top, "keyboard + mouse", _tab.bind(false), Color(0.5, 0.9, 1.0), 20)
	tab_pad = _button(top, "gamepad", _tab.bind(true), Color(1.0, 0.85, 0.3), 20)
	tab_keys.custom_minimum_size = Vector2(0, 0)
	tab_pad.custom_minimum_size = Vector2(0, 0)
	view = Controls.new()
	v.add_child(view)
	controls_back = _button(v, "back", _back, Color(1, 1, 1), 22)


func _tab(p: bool) -> void:
	if p != view.pad:
		UI.fade_in(view)
	view.pad = p
	view.queue_redraw()
	tab_keys.modulate.a = 1.0 if not p else 0.55
	tab_pad.modulate.a = 1.0 if p else 0.55


func _slider(parent: Control, text: String, lo: float, hi: float, step: float, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := UI.pen(text, 19)
	l.custom_minimum_size = Vector2(242, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(main.settings[key])
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var val := UI.pen(_fmt(s.value, step), 19, 0.75)
	UI.slider(s, UI.BLUE)
	val.custom_minimum_size = Vector2(52, 0)
	row.add_child(val)
	s.value_changed.connect(func(x: float) -> void:
		val.text = _fmt(x, step)
		main.set_setting(key, x))
	sliders[key] = s
	parent.add_child(row)


func _check(parent: Control, text: String, key: String) -> CheckButton:
	var c := CheckButton.new()
	UI.toggle(c, UI.GREEN)
	c.text = text
	c.set_meta("key", key)
	c.add_theme_font_size_override("font_size", 18)
	c.toggled.connect(func(on: bool) -> void: main.set_setting(key, on))
	parent.add_child(c)
	return c


func _fmt(x: float, step: float) -> String:
	return str(roundi(x)) if step >= 1.0 else "%.2f" % x


func _show(page: String) -> void:
	_clear_overlay()
	UI.panel(shade, page in ["main", "exit"])
	UI.panel(page_main, page == "main", page_main)
	UI.panel(page_settings, page == "settings", page_settings)
	UI.panel(page_controls, page == "controls", page_controls)
	UI.panel(page_exit, page == "exit", page_exit)
	match page:
		"exit":
			exit_cancel.grab_focus()
		"main":
			subtitle.text = _subtitle()
			resume.grab_focus()
		"settings":
			settings_back.grab_focus()
		"controls":
			_tab(view.pad)
			controls_back.grab_focus()


func _back() -> void:
	if main.mode == "title":
		close()
	else:
		_show("main")


func _subtitle() -> String:
	match String(main.mode):
		"lan":
			return "LAN · match continues"
		"evil":
			return tr("evil dudes  ·  wave %d  ·  %d points") % [main.horde.wave, main.horde.score]
		"umod":
			return "umod"
		"tutorial":
			return "tutorial"
	return ""


func open(page := "") -> void:
	if opened:
		return
	var on_title: bool = main.mode == "title"
	layer = 14 if main.perks.open else 10
	UI.panel(box, true)
	heading.text = "LAN" if main.mode == "lan" else "paused"
	touch_btn.visible = main.touch != null and main.mode != "lan"
	respawn_btn.visible = main.mode != "lan"
	quit_btn.visible = not OS.has_feature("mobile")
	controls_btn.visible = main.touch == null
	fullscreen.set_pressed_no_signal(bool(main.settings.fullscreen))
	for c in checks:
		c.set_pressed_no_signal(bool(main.settings.get(c.get_meta("key"), false)))
	for k: String in sliders:
		(sliders[k] as HSlider).set_value_no_signal(float(main.settings[k]))
	if main.touch:
		main.touch.reset()
	if main.mode == "lan":
		main.player.input_enabled = false
		main.player.unhook()
	else:
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show(page if page != "" else ("settings" if on_title else "main"))


func close() -> void:
	if saving:
		saving = false
		page_exit.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		page_exit.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_show("")
	UI.panel(box, false)
	if main.mode == "lan":
		main.player.input_enabled = not main.player.dead and main.rescue_at == 0
	get_tree().paused = main.perks.open
	main.save()
	if main.mode == "title":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		main.title.first.grab_focus()
	elif main.perks.open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if not main.perks.ready_local:
			main.perks.skip_btn.grab_focus()
	elif main.umod.opened or main.touch or main.vr_on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if not opened and main.perks.open and e.is_action_pressed("pause"):
		open()
		get_viewport().set_input_as_handled()
	elif opened and not saving and e.is_action_pressed("pause"):
		if UI.active(page_main) or main.mode == "title":
			close()
		else:
			_show("main")
		get_viewport().set_input_as_handled()
