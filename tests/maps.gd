extends "res://game_main.gd"

var failed := false
var rings_hit := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ", label)


func settle(frames := 18, shot := "") -> void:
	for i in frames:
		await get_tree().process_frame
	var folder := OS.get_environment("UMG_SHOTS")
	if shot != "" and folder != "":
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		check(image.save_png(folder.path_join(shot + ".png")) == OK, "save " + shot)


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		get_viewport().push_input(e, true)


func click(b: Button) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = b.get_global_transform() * (b.size * 0.5)
		e.global_position = e.position
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		get_viewport().push_input(e, true)


func floor_samples() -> Array:
	var heights := []
	for x in range(-95, 96, 10):
		for z in range(-95, 96, 10):
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 6, z), Vector3(x, -2, z), 1)
			var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				heights.append(hit.position.y)
	return heights


func pinball() -> void:
	start("evil")
	await settle()
	key(KEY_ENTER)
	await settle()
	click(title.map_cards.get_child(3))
	await settle(18, "pinball")
	check(world is Pinball and gun.world == world and player.is_on_floor(), "Pinball selected from picker")
	check(props.bodies.size() == world.prop_spots.size() and coins.coins.size() == world.coin_spots.size(), "isolated Pinball objects")
	# Approach the gate while an enemy and a puck hit the two entrance bumpers.
	var foe := horde.spawn_at("noob", Vector3(11, 0.1, -13.9))
	var puck := props.bodies.filter(func(b): return b.kind == "puck")[0] as RigidBody3D
	puck.global_position = Vector3(-11, 0.5, -11)
	puck.force_update_transform()
	puck.linear_velocity = Vector3.FORWARD * 16
	player.respawn(Vector3(0, 0.1, -10), 0)
	Input.action_press("forward")
	await settle(24)
	Input.action_release("forward")
	check(player.velocity.z < -27, "gate accelerates on foot")
	check(foe.flying and foe.velocity.z > 15, "bumper flings enemy")
	check(puck.linear_velocity.z > 15, "bumper reflects puck")
	player.respawn(Vector3(12, 0.1, 0), 0)
	Input.action_press("right")
	await settle(34)
	Input.action_release("right")
	check(player.global_position.y > 5 and player.velocity.y > 12, "fan carries player upwards")


func sandbox_items() -> void:
	var before := props.bodies.size()
	umod.open()
	await settle(16, "sandbox_items")
	var spawned := umod.spawned
	for b: Button in umod.root.find_children("*", "Button", true, false):
		if b.text in ["bumper", "air turbine", "speed gate", "die", "puck"]:
			player.rotation.y += 0.8
			click(b)
	await settle(3)
	check(umod.spawned == spawned + 5 and props.extra.size() == 2 and umod.pads.size() == 3, "all five sandbox buttons")
	var placed := umod.pads.duplicate()
	for item in placed:
		check(item.global_position.distance_to(player.global_position) < 121, "gadget in sandbox coordinates")
	umod.clear()
	await settle(2)
	check(props.bodies.size() == before and not placed.any(is_instance_valid), "clear removes new props and triggers")
	umod.close()


func sky_surprise() -> void:
	var original := env.sky
	# These seeds roll the two different photos on the pinned Godot export.
	sky_rng.seed = 101
	sky_elapsed = 0.0
	_tick_sky(14.9, 14900)
	check(not sky_photo.visible, "no early sky change")
	_tick_sky(0.1, 15000)
	check(sky_photo.visible and sky_photo.texture == sky_photos[0] and env.background_mode == Environment.BG_CANVAS, "Tilkayo behind the arena")
	_tick_sky(0.499, 15499)
	check(sky_photo.visible, "photo before deadline")
	_tick_sky(0.001, 15500)
	check(not sky_photo.visible and env.background_mode == Environment.BG_SKY and env.sky == original, "arena sky restored at 500 ms")
	sky_rng.seed = 28
	_tick_sky(14.5, 30000)
	check(sky_photo.visible and sky_photo.texture == sky_photos[1], "latte on next roll")


func orbit() -> void:
	open_title()
	set_setting("language", "ru")
	set_setting("ps1", false)
	await settle()
	click(title.sandbox_btn)
	await settle(20, "sandbox_maps")
	check(UI.active(title.maps) and not title.map_cards.visible and title.sandbox_cards.get_child(0).has_focus(), "separate sandbox picker")
	key(KEY_ESCAPE)
	await settle()
	check(title.sandbox_btn.has_focus() and not UI.active(title.slots), "back to sandbox button without slots")
	click(title.sandbox_btn)
	await settle()
	key(KEY_RIGHT)
	key(KEY_ENTER)
	await settle(25, "orbit")
	check(mode == "umod" and world is Orbit and gun.world == world and not horde.waves and player.is_on_floor(), "Orbit from menu")
	if not world is Orbit:
		return
	check(not world_old.visible and props.bodies.size() == world.prop_spots.size() and coins.coins.size() == world.coin_spots.size(), "isolated sandbox contents")
	player.respawn(Vector3(18, 0.1, -14), 0)
	Input.action_press("forward")
	await settle(26)
	Input.action_release("forward")
	check(player.position.x > 530 and player.position.y > 35 and player.velocity.z < -10, "portal preserves forward momentum")
	Input.action_press("back")
	await settle(54)
	Input.action_release("back")
	check(player.position.distance_to(Vector3(18, 0, -12)) < 6, "paired portal returns without a loop")
	props.extra_prop("ball", Vector3(-18, 1.3, -13))
	props.extra[0].linear_velocity = Vector3.FORWARD * 20
	await settle(18)
	check(props.extra[0].position.x < -530 and props.extra[0].position.y > 36, "loose ball warps")
	umod.clear()
	respawn()
	Input.action_press("forward")
	await settle(117)
	Input.action_release("forward")
	check(player.position.y > 8 and player.velocity.z < -45, "catapult fires")
	await settle(63, "orbit_flight")
	check(player.position.y > 35, "catapult clears the overpass")
	await settle(112)
	check(player.is_on_floor() and absf(player.position.z + 180) < 18, "lands at next station")
	player.respawn(Vector3(56, 0.1, -55), 0)
	await settle(8)
	Input.action_press("jump")
	await settle(2)
	Input.action_release("jump")
	await settle(38, "orbit_field")
	check(player.field_gravity < 0.2 and player.position.y > 5, "high jump in gravity field: %s %s" % [player.field_gravity, player.position])
	umod._toggle("lowgrav")
	player.velocity = Vector3.RIGHT * 45
	await settle(55)
	check(player.field_gravity == 1.0 and player.grav == 0.35, "leaving field restores sandbox setting: %s %s" % [player.field_gravity, player.position])
	umod._toggle("lowgrav")
	respawn()
	await settle()
	await sandbox_items()
	sky_surprise()
	open_title()
	check(not sky_photo.visible and env.background_mode == Environment.BG_SKY and env.sky == classic_sky, "interrupt photo on map exit")
	await settle()
	click(title.sandbox_btn)
	await settle()
	click(title.sandbox_cards.get_child(0))
	await settle()
	check(mode == "umod" and gun.world == world_old and player.position.x > 3900 and player.is_on_floor() and env.sky == classic_sky, "Valley after Orbit")


func _ready() -> void:
	var profile := OS.get_environment("XDG_DATA_HOME")
	if not profile.ends_with("/umg-test-data") or not OS.get_user_data_dir().begins_with(profile + "/"):
		get_tree().quit(2)
		return
	super._ready()
	set_setting("language", "ru")
	set_setting("theme", "dark")
	set_setting("ps1", false)
	await settle()
	var classic := world.hook_spots.duplicate()
	var initial_bank := coins.bank
	key(KEY_ENTER)
	await settle()
	check(UI.active(title.slots), "slots before maps")
	key(KEY_ENTER)
	await settle(18, "maps")
	check(mode == "title" and UI.active(title.maps) and not horde.waves, "picker before combat")
	check(title.map_cards.get_child(0).has_focus() and tr("Surf · Night") == "Прибой · Ночь", "Russian cards")
	check(title.map_cards.get_child_count() == 4 and tr("Pinball") == "Пинбол", "Pinball card")
	key(KEY_ESCAPE)
	await settle()
	check(UI.active(title.slots), "cancel to slots")
	key(KEY_ESCAPE)
	await settle()
	check(title.first.has_focus() and not UI.active(title.maps), "cancel to title")
	click(title.first)
	await settle()
	key(KEY_ENTER)
	await settle()
	click(title.map_cards.get_child(1))
	await settle(20, "day")
	check(mode == "evil" and horde.waves and world is Surf and player.is_on_floor(), "day spawn")
	if not world is Surf:
		get_tree().quit(1)
		return
	check(not env.sky.sky_material.get_shader_parameter("night"), "day sky")
	var ground := floor_samples()
	check(ground.size() > 380 and ground.max() - ground.min() > 3, "rolling collision mesh")
	var hooks := world.hook_spots.duplicate()
	var pickups := world.coin_spots.duplicate()
	var objects := world.prop_spots.duplicate(true)
	var aim := Vector3(11, 14, -22)
	player.cam.look_at(aim)
	gun._hook_fire()
	check(player.hook_on and player.hook_point.distance_to(aim) < 4, "grapple a floating cube")
	player.cam.rotation = Vector3.ZERO
	respawn()
	world.ring_passed.connect(func(_p: Vector3) -> void: rings_hit += 1)
	Input.action_press("forward")
	await settle(96, "launch")
	check(player.global_position.y > 5 and not player.is_on_floor(), "launch from starting ramp")
	await settle(95, "wave")
	Input.action_release("forward")
	check(rings_hit == 1 and coins.bank > initial_bank, "ring and coins reachable on launch line")
	check(horde.wave == 1 and not horde.alive.is_empty(), "first wave spawned")
	var bank_after := coins.bank
	open_title()
	await settle()
	check(world.hook_spots == classic and env.sky == classic_sky and coins.bank == bank_after, "return with rewards")
	set_setting("language", "en")
	set_setting("theme", "light")
	set_setting("ps1", true)
	start("tutorial")
	tutorial.step = Tutorial.STEPS.size() - 1
	tutorial.done_t = 0.0
	await settle()
	key(KEY_ENTER)
	await settle(20, "maps_en")
	check(UI.active(title.maps) and tr("Surf · Day") == "Surf · Day", "picker after tutorial")
	key(KEY_RIGHT)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	await settle(20, "night")
	check(world is Surf and env.sky.sky_material.get_shader_parameter("night"), "keyboard selection and night sky")
	check(hud.banner.modulate.a == 0, "previous wave banner cleared")
	check(floor_samples() == ground and world.hook_spots == hooks, "identical terrain and hooks")
	check(world.coin_spots == pickups and world.prop_spots == objects, "identical pickup and prop locations")
	menu.open()
	menu.respawn_btn.pressed.emit()
	await settle()
	check(player.is_on_floor() and gun.world == world and world is Surf, "respawn on selected map")
	open_title()
	await settle()
	click(title.first)
	await settle()
	key(KEY_ENTER)
	await settle()
	click(title.map_cards.get_child(0))
	await settle()
	check(mode == "evil" and world.hook_spots == classic and env.sky == classic_sky, "classic arena restored")
	check(coins.coins.size() == world.coin_spots.size() and coins.bank == bank_after, "no duplicate or lost coins")
	start("umod")
	var sandbox_props := props.bodies.size()
	var sandbox_coins := coins.coins.size()
	open_title()
	start("evil", "night")
	check(props.bodies.size() == objects.size() and coins.coins.size() == pickups.size(), "isolated surf map")
	open_title()
	await pinball()
	open_title()
	start("umod")
	await settle()
	check(gun.world == world_old and player.is_on_floor(), "sandbox after surf")
	check(props.bodies.size() == sandbox_props and coins.coins.size() == sandbox_coins, "sandbox contents restored")
	await sandbox_items()
	await orbit()
	print("MAPS TEST: ", "FAILED" if failed else "PASS")
	get_tree().quit(1 if failed else 0)
