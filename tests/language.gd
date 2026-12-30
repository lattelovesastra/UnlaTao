extends "res://game_main.gd"

var failed := false
var shots := ""


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ", label)


func settle(shot := "", frames := 5) -> void:
	if shots != "" and shot != "" and frames == 5:
		frames = 17
	for i in frames:
		await get_tree().process_frame
	if shots != "" and shot != "":
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		check(image.save_png(shots.path_join(shot + ".png")) == OK, "save " + shot)


func click(button: Button) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = button.get_global_rect().get_center()
		e.global_position = e.position
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		get_viewport().push_input(e, true)


func press_tab() -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_TAB
		e.physical_keycode = KEY_TAB
		e.pressed = down
		get_viewport().push_input(e, true)


func _ready() -> void:
	var profile := OS.get_environment("XDG_DATA_HOME")
	if not profile.ends_with("/umg-test-data") or not OS.get_user_data_dir().begins_with(profile + "/"):
		get_tree().quit(2)
		return
	shots = OS.get_environment("UMG_SHOTS")
	super._ready()
	await settle("start")
	check(ProjectSettings.get_setting("application/config/name") == "UnlaTao", "project name")
	check(OS.get_user_data_dir() == profile + "/godot/app_userdata/untitled momentum game", "old profile path")
	if "restart" in OS.get_cmdline_user_args():
		check(settings.language == "en" and tr("Скины") == "Skins", "English persisted")
		check(settings.theme == "dark" and menu.themes.dark.button_pressed and UI.dark, "dark menu persisted")
		check(coins.bank == 107 and best_score == 12345, "records persisted")
		check(outfits.items[outfits.active].name == "settings", "skin retained its name")
		print("RESTART TEST: ", "FAILED" if failed else "PASS")
		get_tree().quit(1 if failed else 0)
		return
	coins.bank = 107
	best_score = 12345
	var custom := Outfits.BASE.duplicate()
	custom.name = "settings"
	check(outfits.store(custom, -1) == "", "save custom name")
	menu.open()
	await settle()
	click(menu.languages.ru)
	await settle("settings_ru")
	check(settings.theme == "light" and menu.themes.light.button_pressed, "light default")
	check(tr("Dark") == "Тёмная" and tr("Light") == "Светлая", "Russian themes")
	var day := title.first.get_theme_stylebox("normal") as StyleBoxFlat
	click(menu.themes.dark)
	if shots != "":
		await settle("ink", 14)
		check(menu.overlay.visible, "theme wave runs while paused")
	await settle("settings_dark", 21)
	check(not menu.overlay.visible and not menu.overlay.texture, "theme frame released")
	var night := title.first.get_theme_stylebox("normal") as StyleBoxFlat
	check(night.bg_color.get_luminance() < day.bg_color.get_luminance() and settings.theme == "dark", "live title theme")
	check(menu.page_settings.visible and get_tree().paused and menu.languages.ru.button_pressed, "settings stay open")
	check(tr("settings") == "Настройки" and title.ach_btn.text.begins_with("Достижения"), "Russian title")
	check(tr("Скины") == "Скины", "wardrobe language fallback")
	for step: Array in Tutorial.STEPS:
		for msg: String in [step[1], step[2], step[3], Tutorial.VR[step[0]]]:
			check(tr(msg) != msg, "untranslated tutorial: " + msg)
	for entry: Dictionary in Perks.POOL + Skins.LIST:
		check(tr(entry.name) != entry.name and tr(entry.desc) != entry.desc, "untranslated card: " + entry.name)
	for entry: Array in Ach.LIST:
		check(tr(entry[1]) != entry[1] and tr(entry[2]) != entry[2], "untranslated achievement: " + entry[1])
	click(menu.settings_back)
	await settle("menu_ru")
	click(title.skins_btn)
	await settle("guns_ru")
	check(title.skins_coins.text == "Монеты: 107", "bank rendered")
	title.back()
	click(title.ach_btn)
	await settle("ach_ru")
	title.back()
	click(title.outfit_btn)
	await settle("names_ru")
	var w := title.wardrobe
	check(w.caption.text == "settings", "custom name untranslated")
	title.back()
	menu.open()
	await settle()
	click(menu.languages.en)
	await settle("settings_en")
	check(title.skins_btn.text.begins_with("weapon skins") and tr("Скины") == "Skins", "English counter and wardrobe")
	click(menu.settings_back)
	await settle("menu_en")
	click(title.outfit_btn)
	await settle("wardrobe_en")
	click(w.create_btn)
	await settle("edit_en")
	check(w.name_edit.text == "Outfit 1" and w.color_label.text == "Color: Head", "English editor")
	title.back()
	title.back()
	start("tutorial")
	await settle("training_en")
	menu.open()
	await settle()
	click(menu.settings_btn)
	await settle()
	click(menu.themes.light)
	await settle("light_pause", 34)
	check(not UI.dark and settings.theme == "light" and menu.themes.light.button_pressed, "light from pause")
	click(menu.themes.dark)
	click(menu.languages.ru)
	await settle()
	check(hud.tut_step.text == "Обучение  1 / 14" and tutorial.step == 0, "change during training")
	click(menu.settings_back)
	await settle("pause_ru")
	click(menu.controls_btn)
	await settle("keys_ru")
	click(menu.tab_pad)
	await settle("pad_ru")
	menu.close()
	await settle("training_ru")
	start("umod")
	umod._toggle("slowmo")
	press_tab()
	await settle()
	check(umod.root.modulate.a > 0 and umod.root.modulate.a < 1, "sandbox fades in")
	umod.tool_btn.grab_focus()
	press_tab()
	check(player.input_enabled and not UI.active(umod.root), "control returns before fade ends")
	await settle("", 2)
	press_tab()
	umod._toggle("freeze")
	await settle("sandbox_ru", 18)
	check(umod.root.visible and umod.center.scale == Vector2.ONE and not player.input_enabled, "reopen during slow motion")
	umod.close()
	umod._toggle("slowmo")
	start("evil", "classic")
	horde.wave_started.emit(7)
	await settle("game_ru", 15)
	check(hud.banner.text == "Волна 7" and hud.tool_label.text == "Бластер [1]", "combat captions")
	gun.alt_cd = 0.5
	await settle("cooldown_ru", 3)
	check(hud.alt_meter.visible and hud.alt_label.text.begins_with("кд  "), "Russian cooldown")
	perks.tokens = 2
	perks.show_shop()
	perks.buy("damage", 0)
	check(perks._description(perks._entry("damage"), 1) == "Урон оружия\n+10% → +15%", "upgrade preview")
	await settle("perks_ru", 27)
	perks.close()
	menu.open("settings")
	await settle()
	click(menu.languages.en)
	await settle()
	check(hud.banner.text == "wave 7" and hud.tool_label.text == "blaster [1]", "paused combat captions")
	check(hud.alt_label.text.begins_with("CD  "), "paused cooldown translation")
	click(menu.settings_back)
	await settle("pause_en")
	check(menu.subtitle.text.begins_with("evil dudes"), "pause subtitle")
	await get_tree().process_frame
	menu.close()
	await settle("", 36)
	check(not hud.alt_meter.visible, "cooldown finishes after unpausing")
	check(coins.bank == 107 and best_score == 12345, "records retained")
	print("LANGUAGE TEST: ", "FAILED" if failed else "PASS")
	get_tree().quit(1 if failed else 0)
