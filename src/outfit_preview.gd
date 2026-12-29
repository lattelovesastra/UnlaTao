extends Control

const Avatar := preload("res://avatar.gd")
const UI := preload("res://ui.gd")
const FRONT := 0.35
const POSE := {"speed": 0.0, "vy": 0.0, "dashing": false, "sliding": false,
	"slamming": false, "crouched": false, "on_floor": true}

var model: Avatar
var yaw := FRONT
var running := false
var pose := POSE.duplicate()


func _ready() -> void:
	custom_minimum_size = Vector2(340, 376)
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	tooltip_text = "Потяни мышью, чтобы повернуть"
	model = render(self, Vector2i(680, 752), "", true)


# The live model and the stills use the same rig, materials and accessories as the player.
static func render(container: Control, pixels: Vector2i, slot := "", live := false) -> Avatar:
	var view := SubViewport.new()
	view.size = pixels
	view.own_world_3d = true
	view.transparent_bg = true
	view.gui_disable_input = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if live else SubViewport.UPDATE_ONCE
	container.add_child(view)
	var image := TextureRect.new()
	image.set_anchors_preset(Control.PRESET_FULL_RECT)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture = view.get_texture()
	container.add_child(image)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.65
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 145, 0)
	sun.light_energy = 0.8
	view.add_child(sun)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.82
	var y := 1.04
	match slot:
		"hat":
			camera.size = 1.27
			y = 1.84
		"face":
			camera.size = 0.82
			y = 1.65
		"neck":
			camera.size = 1.19
			y = 1.07
		"back":
			camera.size = 2.5
			y = 1.14
	camera.look_at_from_position(Vector3(0, y + 0.75, -6), Vector3(0, y, 0), Vector3.UP)
	var actor := Avatar.new()
	view.add_child(actor)
	actor.rotation.y = FRONT + (PI if slot == "back" else 0.0)
	return actor


func _draw() -> void:
	var center := size * Vector2(0.5, 0.46)
	for i in 16:
		var a := i * TAU / 16.0
		var pts := PackedVector2Array([center])
		for angle: float in [a, a + 0.16]:
			var d := Vector2.from_angle(angle)
			var r := minf(0.49 * size.x / maxf(absf(d.x), 0.001), 0.45 * size.y / maxf(absf(d.y), 0.001))
			pts.append(center + d * r)
		draw_colored_polygon(pts, Color(1, 1, 1, 0.2))
	for p: Vector2 in [Vector2(45, 54), Vector2(286, 104), Vector2(65, 271)]:
		UI.burst(self, p, 12, 4, UI.YELLOW, 0.16)
	draw_set_transform(Vector2(size.x * 0.5, size.y * 0.87), 0, Vector2(1, 0.2))
	draw_circle(Vector2.ZERO, 92, Color(UI.PEN, 0.19))
	draw_set_transform(Vector2.ZERO)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		model.rotation.y += event.relative.x * 0.015
		yaw = model.rotation.y
		accept_event()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		model.rotation.y = lerp_angle(model.rotation.y, yaw, 1.0 - exp(-13.0 * delta))
		pose.speed = 12.0 if running else 0.0
		model.animate(delta, pose)
