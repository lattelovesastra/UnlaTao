extends "res://game_main.gd"

var failed := false
var shots := ""


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ", label)


func settle(shot := "") -> void:
	for i in (21 if shot == "gallery" or (shots != "" and shot != "") else 4):
		await get_tree().process_frame
	if shots != "" and shot != "":
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		check(image.save_png(shots.path_join(shot + ".png")) == OK, "save " + shot)


func click(button: Button) -> void:
	var pos := button.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = pos
		e.global_position = pos
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		get_viewport().push_input(e, true)


func _ready() -> void:
	var profile := OS.get_environment("XDG_DATA_HOME")
	if not profile.ends_with("/umg-test-data") or not OS.get_user_data_dir().begins_with(profile + "/"):
		printerr("Use a temporary XDG_DATA_HOME ending in /umg-test-data")
		get_tree().quit(2)
		return
	shots = OS.get_environment("UMG_SHOTS")
	super._ready()
	await settle("menu")
	var w := title.wardrobe
	var base := Outfits.PRESETS.size()
	var bank_before := coins.bank
	var weapon_before := skins.equipped
	var original_count := player.avatar.meshes.size()
	check(outfits.items.size() == base, "test profile should start clean")
	check(title.outfit_btn.get_theme_font("font").has_char("ы".unicode_at(0)), "Cyrillic font")
	click(title.outfit_btn)
	await settle("gallery")
	check(w.visible and w.grid.get_child_count() == base, "open main menu button")
	check(w.size.is_equal_approx(w.get_viewport_rect().size), "wardrobe covers the viewport")
	var sheet := w.gallery.get_parent().get_parent().get_parent().get_parent() as PanelContainer
	check(sheet.get_global_rect().get_center().distance_to(w.size / 2.0) < 2.0, "sheet centered")
	var turn := InputEventMouseMotion.new()
	turn.relative = Vector2(30, 0)
	turn.button_mask = MOUSE_BUTTON_MASK_LEFT
	var angle := w.preview.model.rotation.y
	w.preview._gui_input(turn)
	check(w.preview.model.rotation.y != angle, "drag rotates preview")
	click(w.grid.get_child(1))
	click(w.equip_btn)
	await settle()
	check(outfits.active == 1 and player.avatar.meshes.size() > original_count, "preset changes player")
	click(w.create_btn)
	await settle("body")
	check(w.editor.visible, "create editor")
	w.name_edit.text = "Космокот"
	w.name_edit.text_changed.emit(w.name_edit.text)
	click(w.choices.get_child(1))
	click(w.palette.get_child(13))
	var arm_color := Color("40bd82")
	check(w.draft.arms == arm_color, "paint arms")
	for i in range(1, 5):
		click(w.tabs.get_child(i))
		await settle()
		for j in range(1, w.choices.get_child_count()):
			click(w.choices.get_child(j))
			check(w.draft[w.tab] == w.choices.get_child(j).get_meta("key") and w.preview.model.meshes.size() > original_count, "accessory model")
		click(w.choices.get_child(0))
		check(w.draft[w.tab] == "", "unequip accessory")
		click(w.choices.get_child(2))
		click(w.palette.get_child(14 if i == 2 else 18))
		await settle("slot_" + str(i))
	check(w.draft.hat == "ears" and w.draft.face == "visor" and w.draft.neck == "bow" and w.draft.back == "wings", "combined gear")
	var actor := w.preview.model
	var rest := actor.wings[0].basis
	w.preview.running = true
	await settle()
	check(not actor.wings[0].basis.is_equal_approx(rest), "wings follow the running pose")
	w.preview.running = false
	w.hex_edit.text = "wat"
	w.hex_edit.text_changed.emit(w.hex_edit.text)
	check(w.save_btn.disabled, "reject malformed hex color")
	w.hex_edit.text = "#FAFEFF"
	w.hex_edit.text_changed.emit(w.hex_edit.text)
	check(w.draft.back_color == Color("fafeff") and not w.save_btn.disabled, "custom tint")
	click(w.tabs.get_child(1))
	await settle("editor")
	var expected_count := w.preview.model.meshes.size()
	click(w.save_btn)
	await settle("saved")
	check(outfits.active == base and outfits.items.size() == base + 1, "save and equip")
	var saved := Outfits.new()
	check(saved.active == base and saved.items[base].name == "Космокот" and saved.items[base].back_color == Color("fafeff"), "reload from disk")
	check(player.avatar.meshes.size() == expected_count, "preview matches actor")
	check(gun.hand_l.get_child(0).material_override.get_shader_parameter("tint") == arm_color, "first person tint")
	click(w.edit_btn)
	await settle()
	click(w.tabs.get_child(4))
	await settle()
	click(w.choices.get_child(0))
	check(actor.wings.is_empty() and not actor.exhaust, "removing back gear clears moving parts")
	check(title.back() and outfits.items[base].back == "wings", "cancel restores saved gear")
	await settle()
	click(w.edit_btn)
	await settle()
	w.name_edit.text = "Классика"
	w.name_edit.text_changed.emit(w.name_edit.text)
	click(w.save_btn)
	check(w.editor.visible and not w.message.text.is_empty(), "prevent duplicate names")
	w.name_edit.text = "Пилот"
	w.name_edit.text_changed.emit(w.name_edit.text)
	click(w.save_btn)
	await settle()
	check(Outfits.new().items[base].name == "Пилот" and outfits.items.size() == base + 1, "edit in place")
	check(title.back() and title.root.visible, "close")
	click(title.skins_btn)
	await settle()
	check(title.skins_panel.visible and skins.equipped == weapon_before and coins.bank == bank_before, "weapon skins separate")
	title.back()
	start("evil", "classic")
	player.set_third_person(true)
	player.cam_dist = 3.4
	await settle("play")
	check(player.avatar.visible and gun.tp_gun.is_inside_tree(), "third person rig and weapon")
	for side in [-1, 1]:
		player.velocity = player.global_basis * Vector3(side * 9, 0, -13)
		for i in 30:
			player._animate_avatar(1.0 / 60.0)
		check(player.avatar.head.global_basis.y.is_equal_approx(Vector3.UP), "level head while strafing")
		player.face_yaw = side * TAU
		player.velocity = Vector3.ZERO
		player.avatar.aim = 1.0
		player.head.rotation.x = 0.4
		for i in 60:
			player._animate_avatar(1.0 / 60.0)
		var expected := player.global_basis * Basis(Vector3.RIGHT, 0.28)
		check(player.avatar.head.global_basis.is_equal_approx(expected), "aim straight after a full turn")
		player.head.rotation.x = 0.0
	respawn()
	check(player.avatar.meshes.size() == expected_count, "respawn keeps accessories")
	open_title()
	await settle()
	click(title.outfit_btn)
	await settle()
	click(w.delete_btn)
	check(outfits.active == base and w.confirming, "delete confirmation")
	await settle()
	click(w.delete_btn)
	await settle()
	check(Outfits.new().items.size() == base and outfits.active == 0, "delete equipped and restore default")
	check(player.avatar.meshes.size() == original_count, "no leftover gear")
	print("WARDROBE TEST: ", "FAILED" if failed else "PASS")
	get_tree().quit(1 if failed else 0)
