extends CenterContainer

const UI := preload("res://ui.gd")
const Weapons := preload("res://weapons.gd")

signal closed

var main: Node
var catalog := PanelContainer.new()
var cards := GridContainer.new()
var counter: Label
var wallet: Label
var modal := ColorRect.new()
var sheet := PanelContainer.new()
var selected := ""
var preview: Control
var pivot: Node3D
var action: Button
var message: Label
var tags := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = UI.palette
	hide()
	add_child(catalog)
	UI.decorate(catalog, 2)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	catalog.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	col.add_child(head)
	head.add_child(UI.pen("Armory", 40))
	counter = UI.pen("", 24, 0.75)
	counter.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(counter)
	wallet = UI.heading("", 23, UI.YELLOW)
	wallet.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(wallet)
	cards.columns = 3
	for axis in ["h", "v"]:
		cards.add_theme_constant_override(axis + "_separation", 15)
	col.add_child(cards)
	var foot := HBoxContainer.new()
	col.add_child(foot)
	var hint := UI.pen("Select a weapon to inspect it", 19, 0.85)
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	foot.add_child(hint)
	_button(foot, "back", UI.SKY, back)
	# Keep the preview centered independently of the size of the catalog.
	modal.color = Color("07081bc9")
	modal.set_anchors_preset(PRESET_FULL_RECT)
	modal.hide()
	modal.top_level = true
	add_child(modal)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	modal.add_child(center)
	center.add_child(sheet)
	UI.decorate(sheet, 1)


func _button(parent: Control, text: String, color: Color, callback: Callable, width := 150.0) -> Button:
	var button := UI.button(Button.new(), color, 21, width)
	button.text = text
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func open() -> void:
	_clear(cards)
	tags.clear()
	modal.hide()
	catalog.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	for id: String in Weapons.LIST:
		_card(id)
	_refresh()
	UI.panel(self, true, catalog)
	cards.get_node(main.equipped).grab_focus()


func _card(id: String) -> void:
	var spec: Dictionary = Weapons.LIST[id]
	var button := _button(cards, "", spec.color, inspect.bind(id))
	button.name = id
	button.custom_minimum_size = Vector2(260, 145)
	var paper: Color = spec.color.lerp(UI.PAPER, 0.69)
	button.add_theme_stylebox_override("normal", UI.box(paper, UI.INK, 3, 14, 4, 5))
	button.tooltip_text = spec.desc
	var index := UI.label("%02d" % cards.get_child_count(), 18, UI.PEN, false)
	index.position = Vector2(14, 9)
	index.self_modulate.a = 0.7
	button.add_child(index)
	var title := UI.label(spec.name, 24, UI.INK, false)
	title.position = Vector2(41, 5)
	button.add_child(title)
	var still := Control.new()
	still.mouse_filter = MOUSE_FILTER_IGNORE
	still.position = Vector2(9, 23)
	still.custom_minimum_size = Vector2(242, 109)
	button.add_child(still)
	render(still, id, main.gun.skin, Vector2i(484, 218))
	var tag := UI.heading("", 18)
	tag.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	tag.grow_horizontal = GROW_DIRECTION_BEGIN
	tag.grow_vertical = GROW_DIRECTION_BEGIN
	tag.offset_bottom = -7
	tag.offset_right = -13
	button.add_child(tag)
	tags[id] = tag


func _refresh() -> void:
	counter.text = "%d / %d" % [main.weapons.size(), Weapons.LIST.size()]
	wallet.text = tr("coins: %d") % main.coins.bank
	for id: String in tags:
		var tag: Label = tags[id]
		var owned: bool = id in main.weapons
		tag.text = ("equipped" if main.equipped == id else "Owned") if owned else tr("%d coins") % Weapons.LIST[id].price
		tag.get_theme_stylebox("normal").bg_color = UI.GREEN if owned else UI.YELLOW


func inspect(id: String) -> void:
	selected = id
	var spec: Dictionary = Weapons.LIST[id]
	_clear(sheet)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	sheet.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var nameplate := UI.pen(spec.name, 38)
	nameplate.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(nameplate)
	var price := UI.heading(tr("%d coins") % spec.price if spec.price else tr("Free"), 23)
	price.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(price)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UI.box(spec.color.lerp(UI.PAPER, 0.56), UI.INK, 3, 18, 3, 4))
	col.add_child(frame)
	preview = Control.new()
	preview.custom_minimum_size = Vector2(604, 244)
	preview.mouse_default_cursor_shape = CURSOR_DRAG
	preview.gui_input.connect(_spin)
	frame.add_child(preview)
	pivot = render(preview, id, main.gun.skin, Vector2i(1088, 488), true)
	var hint := UI.label("Drag or scroll to rotate", 16, UI.PEN, false)
	hint.set_anchors_preset(PRESET_BOTTOM_WIDE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.offset_top = -27
	preview.add_child(hint)
	var desc := UI.pen(spec.desc, 21)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(desc)
	for alt in [false, true]:
		var attack: Array = spec.heavy if alt else spec.light
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		col.add_child(row)
		row.add_child(UI.heading("RMB" if alt else "LMB", 20, UI.RED if alt else UI.SKY))
		var effect := UI.pen(attack[0], 19)
		effect.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(effect)
		var radius := UI.heading(attack[1], 16, UI.YELLOW)
		radius.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(radius)
	message = UI.pen(tr("coins: %d") % main.coins.bank, 19, 0.9)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(message)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	col.add_child(buttons)
	var cancel := _button(buttons, "back", UI.SKY, back)
	var owned: bool = id in main.weapons
	action = _button(buttons, "equip" if owned else "Buy and equip", UI.GREEN, _choose)
	action.size_flags_horizontal = SIZE_EXPAND_FILL
	if id == main.equipped:
		action.text = "equipped"
		action.disabled = true
	elif not owned and main.coins.bank < spec.price:
		action.text = tr("Short by %d coins") % (spec.price - main.coins.bank)
		action.disabled = true
	else:
		action.add_theme_stylebox_override("normal", UI.sticker(UI.GREEN, 8))
		action.add_theme_color_override("font_color", UI.INK)
	catalog.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	UI.panel(modal, true, sheet)
	(cancel if action.disabled else action).grab_focus()


func _spin(event: InputEvent) -> void:
	if event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		pivot.rotation.y += event.relative.x * 0.015
		pivot.rotation.z = clampf(pivot.rotation.z - event.relative.y * 0.008, -0.75, 0.75)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		pivot.rotation.y += 0.25 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.25


func _choose() -> void:
	if action.disabled or not UI.active(modal):
		return
	var purchase: bool = selected not in main.weapons
	if not main.choose_weapon(selected):
		message.text = "Could not save your weapon"
		main.sfx.play("hurt")
		return
	main.sfx.play("ach" if purchase else "trick")
	_refresh()
	back()


func back() -> void:
	if UI.active(modal):
		UI.panel(modal, false, sheet)
		catalog.focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
		cards.get_node(selected).grab_focus()
	else:
		UI.panel(self, false, catalog)
		closed.emit()


# Static catalog cards render once. Only the inspected model needs a live viewport.
static func render(container: Control, id: String, skin: Dictionary, pixels: Vector2i, live := false) -> Node3D:
	var vp := SubViewport.new()
	vp.size = pixels
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.gui_disable_input = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if live else SubViewport.UPDATE_ONCE
	container.add_child(vp)
	var image := TextureRect.new()
	image.set_anchors_preset(PRESET_FULL_RECT)
	image.mouse_filter = MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture = vp.get_texture()
	container.add_child(image)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.7
	env.ambient_light_color = Color.WHITE
	var cam := Camera3D.new()
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(1, 0.28, 0), Vector3.ZERO, Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	vp.add_child(sun)
	var swivel := Node3D.new()
	vp.add_child(swivel)
	var model := Weapons.model(id, skin, 1)
	var length: float = -model.get_node("muzzle").position.z + 0.18
	cam.size = maxf(0.54, length * 0.69)
	model.position = Vector3(0, 0.03, length * 0.5 - 0.18)
	swivel.add_child(model)
	swivel.rotation.y = -0.43
	return swivel
