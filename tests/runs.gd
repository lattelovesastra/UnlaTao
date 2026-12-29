extends "res://game_main.gd"

var failed := false


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ", label)


func shot(label: String) -> void:
	var folder := OS.get_environment("UMG_SHOTS")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	for i in 20:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(label + ".png"))


func _ready() -> void:
	var profile := OS.get_environment("XDG_DATA_HOME")
	if not profile.ends_with("/umg-test-data") or not OS.get_user_data_dir().begins_with(profile + "/"):
		get_tree().quit(2)
		return
	super._ready()
	set_setting("language", "ru")
	set_setting("theme", "dark")
	set_setting("ping", true)
	await get_tree().process_frame
	check(ProjectSettings.get_setting("application/config/version") == "1.0a(alpha)", "project version")
	await attacks()
	await waves()
	upgrades()
	await saves()
	print("RUNS TEST: ", "FAILED" if failed else "PASS")
	get_tree().quit(1 if failed else 0)


func attacks() -> void:
	start("evil", "classic")
	for n in [10, 20, 30, 40]:
		for dodge in [false, true]:
			horde.reset()
			respawn()
			horde.wave = n
			horde.fighting = true
			var b := horde.spawn_at("boss", Vector3(0, 0.5, -12))
			b.boss_ai.state.time = 0.15
			for i in 18:
				await get_tree().process_frame
			check(b.boss_ai.markers != null and player.hp == 100, "warning before damage %d" % n)
			if dodge:
				player.position += Vector3.UP * 4 if n == 20 else Vector3.RIGHT * 10
			b.boss_ai.state.time = 0.01
			for i in 24:
				await get_tree().process_frame
			check(player.hp == (100.0 if dodge else 100.0 - b.info.dmg), "attack %d dodge=%s hp=%s" % [n, dodge, player.hp])
	open_title()


func waves() -> void:
	start("evil", "classic")
	player.god = true
	var last := {}
	var expected := 0
	for n in range(1, 61):
		horde.break_t = 0
		horde._physics_process(0.01)
		check(horde.wave == n and horde.fighting, "wave %d" % n)
		horde.to_spawn = 0
		var b := horde.boss
		if n % 5 == 0:
			var tier := mini(n / 10, 5) if n % 10 == 0 else 0
			check(b and b.boss_ai.tier == tier and horde.alive.size() == 1, "single scheduled boss %d" % n)
			if not b:
				return
			if last.has(tier):
				check(b.hp > last[tier].hp and b.info.dmg > last[tier].dmg, "boss scales")
			last[tier] = {"hp": b.hp, "dmg": b.info.dmg}
			print("BOSS ", n, " ", b.nick, " HP ", roundi(b.hp), " damage ", b.info.dmg)
			if tier:
				expected += 2
				b.global_position = Vector3(0, 0.1, -12)
				if DisplayServer.get_name() != "headless":
					horde.frozen = true
					stop_until = 0
					slow_until = 0
					for i in 72:
						await get_tree().process_frame
					horde.frozen = false
				b.boss_ai._warn()
				check(b.boss_ai.markers != null, "visible telegraph %d" % n)
				await shot("boss%d" % n)
				if tier == 5:
					for i in 3:
						b.boss_ai._warn()
					check(b.boss_ai.state.points.size() == (3 if n == 50 else 5), "escalating combo laser")
				b.boss_ai._release()
			b.hit(b.hp + 1, Vector3.ZERO)
			b.hit(1, Vector3.ZERO)
			check(perks.tokens == expected, "boss reward only once")
			expected += 1
		else:
			check(not b, "no boss %d" % n)
		horde._physics_process(0.01)
		check(not horde.fighting and perks.tokens == expected, "wave clearance tokens %d" % n)
		perks.pending = 0
		await get_tree().process_frame
	check(expected == 24 and last.size() == 6, "all bosses and 24 tokens")
	open_title()


func upgrades() -> void:
	start("evil", "classic")
	perks.tokens = 100
	perks.show_shop()
	for level in 5:
		check(perks.buy("damage", level) and is_equal_approx(player.damage_mul, [1.10, 1.15, 1.20, 1.25, 1.30][level]), "damage level %d" % (level + 1))
		if level < 3:
			check(perks.buy("vampire", level) and player.vampire == [3, 5, 7][level], "healing level %d" % (level + 1))
	check(not perks.buy("damage", 5) and not perks.buy("vampire", 3), "level caps")
	for id in ["tank", "trigger", "boots", "rope", "pyro", "midas", "shells"]:
		check(perks.buy(id, 0) and perks.buy(id, 1), "second level " + id)
	perks.close()
	var old := runs.capture()
	old.players[0].hp = 160.0
	start("evil", "classic")
	check(player.damage_mul == 1 and player.vampire == 0 and player.HP_MAX == 100, "fresh run resets upgrades")
	runs.restore(old)
	check(player.hp == 125 and player.HP_MAX == 125 and player.vampire == 7, "old health capped at new maximum")
	check(is_equal_approx(gun.RATE, perks.base.rate / 1.15) and gun.PELLETS == gun.BASE_PELLETS + 4, "restored gun bonuses")
	check(is_equal_approx(gun.KICK_POWER, 37.5) and is_equal_approx(gun.HOOK_RANGE, 117) and horde.boom_mul == 1.25 and coins.dmg_mul == 1.5, "restored solo bonuses")


func saves() -> void:
	start("evil", "night")
	runs.slot = 3
	await get_tree().process_frame
	perks.tokens = 60
	perks.show_shop()
	for id in Perks.CORE:
		check(perks.buy(id, 0), "buy %s" % id)
	check(perks.buy("damage", 1) and perks.tokens == 49, "rising prices")
	check(not perks.buy("tank", 0) and not perks.buy("invalid", 0), "reject stale and unknown upgrades")
	check(perks.buy("boom", 0) and perks.buy("drone", 0), "legacy shop")
	perks.close()
	player.hurt(1000, Vector3.ZERO)
	check(not player.dead and player.hp == 115 and perks.lives == 0, "life consumed")
	horde.wave = 40
	horde.fighting = true
	horde.to_spawn = 9
	horde.spawn_t = 2.0
	horde.score = 123456
	horde.combo = 2.5
	horde.combo_t = 2.0
	var b := horde.spawn_at("boss", Vector3(2, 0.5, -12))
	b.hit(33.0, Vector3.ZERO)
	b.boss_ai._warn()
	var boss_hp := b.hp
	var e := horde.spawn_at("bomber", Vector3(11, 0.5, 6))
	e.fuse = 0.55
	horde.orb(Vector3(-10, 3, 0), player, e)
	perks.ammo_for(false)
	gun.set_tool("hand")
	gun.alt_cd = 0.48
	player.hp = 59.0
	player.stamina = 1.5
	player.global_position = Vector3(3, 4, 5)
	player.head.rotation.x = 0.37
	coins.coins[0].alive = false
	coins.coins[0].t = 6.0
	coins.drop(Vector3(0, 2, 4), 2)
	var coin_count := coins.coins.size()
	props.throw(Vector3(0, 4, -15), player.position)
	props.thrown[0].thrown = false
	var objects := props.bodies.size()
	var profile_bank := coins.bank
	menu.open()
	menu.title_btn.pressed.emit()
	check(UI.active(menu.page_exit), "exit prompt")
	menu.exit_cancel.pressed.emit()
	check(UI.active(menu.page_main) and get_tree().paused and horde.boss == b, "cancel")
	menu.title_btn.pressed.emit()
	await shot("exit")
	menu.exit_save.pressed.emit()
	var record := runs.read_slot("evil", 3)
	check(mode == "title" and not record.is_empty(), "slot committed")
	if record.is_empty():
		return
	check(record.date.length() == 16 and record.arena == "night" and record.wave.score == 123456, "slot metadata")
	check(runs.read_slot("lan", 3).is_empty() and not FileAccess.file_exists(runs.path("evil", 3) + ".tmp"), "separate and atomic")
	for i in 2:
		await get_tree().process_frame
		title.first.pressed.emit()
		if i == 0:
			await shot("slots")
		title.rows.get_child(3).get_child(1).pressed.emit()
		check(mode == "evil" and arena_id == "night" and world is Surf, "restored map")
		check(horde.alive.size() == 2 and horde.boss.hp == boss_hp and horde.boss.boss_ai.state.move == "laser", "boss health and warning")
		check(horde.orbs.size() == 1 and horde.orbs[0].owner == horde.alive[1] and horde.alive[1].fuse == 0.55, "projectile and enemy timers")
		check(horde.wave == 40 and horde.to_spawn == 9 and horde.score == 123456 and horde.combo == 2.5, "mid-wave continuation")
		check(player.position == Vector3(3, 4, 5) and is_equal_approx(player.head.rotation.x, 0.37) and player.stamina == 1.5, "player pose")
		check(gun.tool == "hand" and is_equal_approx(gun.alt_cd, 0.48) and perks.ammo_left == 39, "weapon, cooldown and ammo")
		check(player.hp == 59 and player.HP_MAX == 115 and perks.lives == 0 and perks.tokens == 46 and perks.drones.size() == 1, "effects not stacked")
		check(is_equal_approx(player.damage_mul, 1.15) and is_equal_approx(player.jump_mul ** 2, 1.1) and is_equal_approx(player.RUN_SPEED, 14.7), "damage, jump height and speed")
		check(is_equal_approx(1.0 / player.dash_regen, 0.95) and is_equal_approx(player.reload_mul, 1.08), "dash cooldown and reload")
		check(not coins.coins[0].alive and coins.coins.size() == coin_count and coins.bank == profile_bank, "coin state and bank")
		check(props.bodies.size() == objects and props.thrown.size() == 1 and not props.thrown[0].thrown, "no duplicate props or crate damage")
		horde.boss.hit(20000, Vector3.ZERO)
		check(player.hp == 62 and perks.tokens == 48, "vampire and additional reward")
		if i == 0:
			menu.open()
			menu.request_exit(false)
			var temp := runs.path("evil", 3) + ".tmp"
			DirAccess.make_dir_absolute(temp)
			menu.exit_save.pressed.emit()
			check(mode == "evil" and UI.active(menu.page_exit) and runs.read_slot("evil", 3).wave.score == 123456, "write failure keeps game and previous slot")
			DirAccess.remove_absolute(temp)
			menu.page_exit.get_child(3).pressed.emit()
			check(runs.read_slot("evil", 3).wave.score == 123456, "discard session")
		else:
			check(runs.save(), "atomic replacement")
			open_title()
	await get_tree().process_frame
	title._continue(runs.read_slot("evil", 3))
	check(not horde.boss and horde.alive.size() == 1 and perks.tokens == 48, "no boss respawn or duplicate tokens")
	open_title()
	title.show_runs("evil")
	title._confirm(3, true)
	title.back()
	check(not runs.read_slot("evil", 3).is_empty(), "delete cancelled")
	title._confirm(3, true)
	title.rows.get_child(1).pressed.emit()
	check(not FileAccess.file_exists(runs.path("evil", 3)), "delete confirmed")
	var bad := FileAccess.open(runs.path("evil", 1), FileAccess.WRITE)
	bad.store_buffer(PackedByteArray([0, 1, 2]))
	bad.close()
	check(runs.read_slot("evil", 1).is_empty(), "truncated slot ignored")
