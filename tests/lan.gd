extends "res://game_main.gd"

var server := false
var failed := false
var hits := 0
var shots := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ", label)


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func screenshot(label: String) -> void:
	var folder := OS.get_environment("UMG_SHOTS")
	if not folder.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join(label + ".png"))


func _ready() -> void:
	var profile := OS.get_environment("XDG_DATA_HOME")
	if not profile.ends_with("/umg-test-data") or not OS.get_user_data_dir().begins_with(profile + "/"):
		get_tree().quit(2)
		return
	var args := OS.get_cmdline_user_args()
	server = args[0] == "host"
	super._ready()
	if "arms" in args:
		coins.bank = 2000
		check(choose_weapon("unnamed" if "bench" in args else ("needle" if server else "rime")), "equip LAN weapon")
	if "channels" in args:
		coins.bank = 2000
		check(choose_weapon("unnamed" if server else "rail"), "equip orb and beam")
	if "saves" in args and server:
		coins.bank = 2000
		check(choose_weapon("unnamed"), "equip long cooldown for save")
	if args[0] == "solo":
		start("evil", "pinball" if "pinball" in args else "classic")
		await benchmark()
		return
	outfits.active = 1 if server else 3
	apply_outfit()
	if not "bench" in args:
		await screenshot("menu")
	lan.open()
	if server:
		lan.host_btn.pressed.emit()
	else:
		lan.address.text = args[1]
		lan.join_btn.pressed.emit()
	if not "bench" in args:
		await screenshot("lan")
	var start_ms := Time.get_ticks_msec()
	while mode != "lan" and Time.get_ticks_msec() - start_ms < 12000:
		if server and UI.active(title.slots):
			choose("saves" in args or "pinball" in args)
		await get_tree().process_frame
	if mode != "lan":
		printerr("FAIL connect: ", lan.status.text)
		get_tree().quit(1)
		return
	check(player.cam.current and not lan.remote.cam.current, "local camera")
	if "arms" in args and not "bench" in args:
		check(lan.remote_id == ("rime" if server else "needle"), "independent peer loadouts")
	var tint: Color = lan.remote.avatar.torso.get_child(0).get_meta("tint")
	check(tint.is_equal_approx(outfits.items[3 if server else 1].shirt) and lan.remote.avatar.meshes.size() > 8, "remote outfit")
	if "bench" in args:
		await benchmark()
		return
	if "channels" in args:
		await channels()
		print("LAN CHANNELS TEST: ", "FAILED" if failed else "PASS")
		get_tree().quit(int(failed))
		return
	if "saves" in args:
		await save_test(args[1])
		print("LAN SAVES TEST: ", "FAILED" if failed else "PASS")
		get_tree().quit(1 if failed else 0)
		return
	player.set_third_person(false)
	await wait(0.25)
	check(player.cam.is_position_in_frustum(lan.remote.position + Vector3.UP) and lan.remote.avatar.is_visible_in_tree(), "teammate in view")
	await screenshot("teammate")
	gun.hit.connect(func(_kill: bool, _head: bool) -> void: hits += 1)
	var origin := player.position
	Input.action_press("forward")
	await wait(0.55)
	Input.action_release("forward")
	check(player.position.distance_to(origin) > 1.0, "local movement")
	check(lan.remote.position.z < -1.0 and lan.remote.velocity.length() > 1.0, "remote movement")
	menu.open()
	hitstop(1000)
	slowmo(1000)
	await wait(0.15)
	check(not get_tree().paused and Engine.time_scale == 1.0 and not player.input_enabled, "LAN menu")
	menu.close()
	print("MOTION ", player.position, " other ", lan.remote.position, " physics ", Engine.physics_ticks_per_second)
	await combat()
	if server:
		await wait(1.0)
		check(mode == "title" and lan.panel.visible and not lan.peer, "disconnect cleanup")
	else:
		await wait(0.25)
		open_title()
	check(not lan.remote and player.input_enabled == false, "local cleanup")
	check(horde.is_physics_processing() and not horde.replica and not player.client_hp, "solo restored")
	await reconnect(args[1])
	lan.back()
	start("evil", "classic")
	horde.break_t = 0.01
	await wait(0.2)
	check(not horde.alive.is_empty() and horde.wave == 1, "solo waves after LAN")
	menu.open()
	check(get_tree().paused, "solo pause")
	menu.close()
	print("LAN TEST: ", "FAILED" if failed else "PASS")
	get_tree().quit(1 if failed else 0)


func choose(pinball: bool) -> void:
	check(lan.other > 0 and not lan.remote, "host chooses after handshake")
	title._new_run(2, false)
	check(UI.active(title.maps) and title.map_cards.get_child_count() == 4, "LAN map picker")
	title.map_cards.get_child(3 if pinball else 0).pressed.emit()


func reconnect(ip: String) -> void:
	lan.open()
	if server:
		lan.host()
	else:
		lan.address.text = ip
		lan.join()
	for i in 60:
		if server and UI.active(title.slots):
			check(not lan.recovery.is_empty() and lan.recovery.wave.score > 0, "disconnected game recoverable")
			choose(false)
		if mode == "lan":
			break
		await wait(0.1)
	check(mode == "lan", "same-process reconnect")
	if mode != "lan":
		return
	if server:
		for i in Horde.MAX_ALIVE:
			horde.spawn_at("sniper" if i == 0 else "noob", Vector3(i - 13, 0.5, -12.0))
	await wait(0.65)
	check(horde.alive.size() == Horde.MAX_ALIVE and horde.alive[0].velocity.length() > 0.1, "full enemy snapshot")
	var sniper: Horde.Enemy = horde.alive[0] if not horde.alive.is_empty() else null
	check(sniper and sniper.player == (player if server else lan.remote), "sniper starts on host")
	if not server:
		player.position = Vector3(-11, 0.5, -8)
	await wait(0.55)
	check(sniper and sniper.player == (lan.remote if server else player), "sniper switches to closer living guest")
	print("RECONNECT ", horde.alive.size(), " enemies, sniper target switched")
	if server:
		await wait(0.3)
		open_title()
	else:
		await wait(0.85)
		check(mode == "title" and not lan.peer and not lan.remote, "host left")


func save_test(ip: String) -> void:
	set_setting("ping", true)
	await wait(0.3)
	check(world is Pinball and runs.slot == 2 and lan.ping_label.visible and not lan.ping_label.text.is_empty(), "selected map, slot and ping")
	set_setting("ping", false)
	gun.set_tool("gun" if server else "hand")
	if server:
		horde.wave = 9
		horde.break_t = 0.01
		await horde.boss_joined
		horde.to_spawn = 0
		horde.boss.hit(2000.0, Vector3.ZERO)
	for i in 80:
		if perks.open:
			break
		await wait(0.05)
	print("SHOP ", perks.open, " balances ", perks.tokens, "/", perks.guest.tokens, " wave ", horde.wave, " left ", horde.left())
	check(not lan.ping_label.visible and perks.open and perks.tokens == 3, "one clearance plus two boss tokens")
	if not perks.open:
		return
	if server:
		check(perks.buy("damage", 0) and not perks.buy("damage", 0), "host purchase, stale level rejected")
		perks.done()
	else:
		lan.purchase.rpc_id(1, "nuke", 0)
		lan.purchase.rpc_id(1, "tank", 0)
		lan.purchase.rpc_id(1, "tank", 0)
		lan.purchase.rpc_id(1, "life", 0)
		lan.purchase.rpc_id(1, "damage", 0)
		await wait(0.35)
		check(perks.tokens == 0 and perks.owned.size() == 2 and perks.lives == 1, "validated guest purchases")
		perks.done()
	for i in 60:
		if not perks.open:
			break
		await wait(0.05)
	check(not perks.open and not get_tree().paused, "both ready")
	if server:
		check(perks.tokens == 2 and perks.guest.tokens == 0 and perks.guest.lives == 1, "balances on host")
		lan.remote.hurt(999.0, Vector3.ZERO)
		lan.remote.hurt(44.0, Vector3.ZERO)
		player.hurt(36.0, Vector3.ZERO)
		horde.wave = 19
		horde.break_t = 0.01
		await horde.boss_joined
		horde.to_spawn = 2
		horde.spawn_t = 4.0
		horde.boss.hit(38, Vector3.ZERO)
		horde.boss.global_position = Vector3(5, 0.5, -5)
		horde.boss.boss_ai._warn()
		horde.orb(Vector3(0, 15, -28), player, horde.boss)
	else:
		for i in 50:
			if horde.boss:
				break
			await wait(0.02)
	await wait(0.25 if server else 0.1)
	check(horde.boss and horde.boss.boss_ai.state.move == "quake" and is_equal_approx(horde.boss.hp, horde.boss.max_hp - 38), "boss warning and health")
	print("BEFORE: ", [mode, horde.wave, horde.score, player.position, horde.to_spawn, horde.boss.hp if horde.boss else 0])
	var score := horde.score
	var mine := player.position
	if server:
		player.head.rotation.x = 1.48
		gun.fire(true)
		await wait(0.15)
		menu.open()
		menu.title_btn.pressed.emit()
		menu.exit_save.pressed.emit()
		check(mode == "title" and not runs.read_slot("lan", 2).is_empty() and runs.read_slot("evil", 2).is_empty(), "LAN saved to separate host slot")
		lan.open()
		lan.host()
	else:
		await wait(1.0)
		check(mode == "title" and runs.read_slot("lan", 2).is_empty(), "no guest disk slot")
		lan.open()
		lan.address.text = ip
		lan.join()
	for i in 100:
		if server and UI.active(title.slots):
			title._continue(runs.read_slot("lan", 2))
		if mode == "lan":
			break
		await wait(0.04)
	if mode != "lan":
		check(false, "load LAN after reconnect")
		return
	print("AFTER: ", [mode, horde.wave, horde.score, player.position, horde.to_spawn, horde.boss.hp if horde.boss else 0])
	check(arena_id == "pinball" and player.position.distance_to(mine) < 0.5 and horde.score == score and score > 0, "restored arena, position, score")
	check(horde.wave == 20 and horde.alive.size() == 1 and horde.to_spawn == 2 and is_equal_approx(horde.boss.hp, horde.boss.max_hp - 38), "single restored boss, pending spawns")
	check(horde.boss.boss_ai.state.move == "quake" and (horde.orbs.size() if server else lan.bricks.size()) == 1, "restored telegraph and projectile")
	await wait(0.06)
	check(gun.shots.size() == 1 and gun.shots[0].shooter == (player if server else lan.remote), "shared white orb survives restore")
	check((gun.alt_cd if server else lan.remote_weapon.alt_cd) > 7.0, "long cooldown restored")
	check(player.hp == (64 if server else 71) and not player.dead and perks.lives == 0, "health and spent extra life")
	check(gun.tool == ("gun" if server else "hand") and is_equal_approx(player.damage_mul, 1.1 if server else 1.0) and player.HP_MAX == (100 if server else 115), "separate weapons and effects")
	check(hud.alt_meter.visible == server, "only show local weapon cooldown after restore")
	check(perks.tokens == (2 if server else 0), "separate restored tokens")
	if server:
		horde.wave_cleared.emit(10)
		horde.boss_defeated.emit(10)
		await wait(0.2)
		horde.boss.hit(99999, Vector3.ZERO)
		await wait(0.18)
	else:
		await wait(0.4)
	check(not horde.boss and perks.tokens == (4 if server else 2), "no repeated rewards and shared kill after load")
	if server:
		await wait(0.45)
		check(mode == "title" and not lan.recovery.is_empty(), "host kept the interrupted session")
		lan.host()
	else:
		open_title()
		await wait(0.95)
		lan.open()
		lan.address.text = ip
		lan.join()
	for i in 100:
		if server and UI.active(title.slots):
			title.rows.get_child(1).pressed.emit()
		if mode == "lan":
			break
		await wait(0.04)
	if mode != "lan":
		check(false, "resume from interrupted session")
		return
	check(not horde.boss and perks.tokens == (4 if server else 2) and player.HP_MAX == (100 if server else 115), "live reconnect restores purchases and tokens")
	if not server:
		menu.open()
		menu.request_exit(false)
		menu.exit_save.pressed.emit()
	await wait(0.6)
	check(mode == "title" and not lan.peer, "guest save exit")
	if server:
		var saved := runs.read_slot("lan", 2)
		check(saved.enemies.is_empty() and saved.players[1].balance.tokens == 2, "guest save committed on host")


func channels() -> void:
	player.set_physics_process(false)
	player.set_process(false)
	player.respawn(Vector3(-7 if server else 7, 130, 0), 0)
	player.cam.global_basis = Basis.IDENTITY
	horde.set_physics_process(false)
	if server:
		for x in [-7, 7, 14]:
			var e := horde.spawn_at("big", Vector3(x, gun._origin().y - 1.0, -8.0))
			e.set_physics_process(false)
			e.hp = 100.0
	await wait(0.45)
	check(horde.alive.size() == 3, "targets replicated")
	if failed:
		return
	if server:
		gun.fire(false)
	else:
		gun.touch_mode = true
		Input.action_press("shoot")
	await wait(0.4)
	Input.action_release("shoot")
	await wait(0.15)
	check(not gun.beam_for(player if not server else lan.remote), "beam stops on both screens")
	check(is_equal_approx(horde.alive[0].hp, 97.9399), "one homing shot")
	var hp := horde.alive[1].hp
	check(hp < 100 and hp >= 94, "only host applies continuous damage")
	await wait(0.1)
	gun.fire(true)
	await wait(0.35)
	check(gun.shots.size() == 2 and lan.remote_weapon.alt_cd > 6, "two active attacks and remote cooldown")
	if server:
		var run := runs.capture()
		check(run.shots.size() == 2 and run.shots[0].owner != run.shots[1].owner, "both attacks saved")
	else:
		player.cam.look_at(horde.alive[2].global_position + Vector3.UP)
	await wait(4.0)
	check(gun.shots.is_empty(), "both attacks expire")
	check(horde.alive[0].hp < 75 and horde.alive[0].hp >= 70.9399, "one triple barrel explosion")
	var damage := hp - horde.alive[1].hp + 100.0 - horde.alive[2].hp
	check(is_equal_approx(damage, 58.0) and horde.alive[2].hp < 55, "remote steering and fixed damage")
	print("CHANNELS orb hp ", horde.alive[0].hp, " laser damage ", damage)
	if server:
		check(horde.alive[0].last_attacker == player and horde.alive[2].last_attacker == lan.remote, "damage attribution")
		await wait(0.3)
	else:
		await wait(0.15)


func combat() -> void:
	player.respawn(Vector3(-1.6 if server else 1.6, 0.5, 3.0), 0.0)
	player.head.rotation.x = -0.14
	if server:
		horde.break_t = 0.25
		await horde.wave_started
		horde.to_spawn = 0
		horde.frozen = true
		for x in [-1.6, 1.6]:
			horde.spawn_at("noob", Vector3(x, 0.5, -1.0))
	else:
		await horde.wave_started
	await wait(0.35)
	check(horde.alive.size() == 2 and horde.left() == 2, "shared wave")
	if horde.alive.size() != 2:
		return
	var mine := horde.alive[0 if server else 1]
	var guest_target := horde.alive[1]
	check(mine.player == player and mine.is_physics_processing() == server, "nearest target and server AI")
	if not server:
		mine.hit(999.0, Vector3.ZERO)
		player.hurt(999.0, Vector3.ZERO)
		check(not mine.dead and not player.dead, "replica cannot deal damage")
	await screenshot("fight")
	gun.fire(false)
	await wait(0.25)
	check(hits == 1 and mine.hp < mine.max_hp and not mine.dead, "primary hit confirmed")
	if "arms" in OS.get_cmdline_user_args():
		check(is_equal_approx(mine.max_hp - mine.hp, 2.45 if server else 1.4), "server resolves each weapon")
		check(guest_target.chill > 0, "guest frost replicated")
		# Let the harpoon arrive before the ice blast reaches the host's target.
		await wait(0.1 if server else 0.3)
	print("HIT target ", mine.net_id, " HP ", mine.hp, " hits ", hits)
	gun.fire(true)
	await wait(0.55)
	check(hits == 2 and horde.alive.is_empty() and horde.score > 0 and not horde.fighting, "shotgun and wave clear")
	print("WAVE ", horde.wave, " score ", horde.score, " left ", horde.left())
	if server:
		await wait(0.25)
		horde.frozen = false
		horde.orb(player.position + Vector3.UP + Vector3.FORWARD * 2.0, player)
		lan.remote.hurt(90.0, Vector3.ZERO)
		var foe := horde.spawn_at("noob", lan.remote.position + Vector3.FORWARD * 1.0)
		foe.wind = 0.35
		foe.punch_cd = 5.0
		foe.say("bye")
	else:
		await player.died
	await wait(0.9 if server else 0.15)
	var host: Player = player if server else lan.remote
	var guest: Player = lan.remote if server else player
	check(guest.dead and host.hp == 90.0 and not host.dead, "independent damage and guest death")
	check(horde.alive.size() == 1 and horde.alive.front().player == host, "retarget surviving host")
	print("DEATH host ", host.hp, " guest ", guest.hp, " dead ", guest.dead)
	if server:
		player.hurt(120.0, Vector3.ZERO)
	else:
		menu.open()
		await lan.remote.died
	await wait(0.3)
	check(host.dead and guest.dead and Engine.time_scale == 1.0, "both deaths synchronized")
	await wait(3.1)
	check(not host.dead and not guest.dead and lan.life == 1 and lan.other_life == 1, "both respawns")
	check(horde.wave >= 1 and horde.score > 0 and not horde.alive.is_empty(), "death kept the wave")
	if not server:
		check(not player.input_enabled and not get_tree().paused, "menu remains local through respawn")
		menu.close()
	check(player.input_enabled, "control after respawn")
	for i in 35:
		if horde.wave == 2:
			break
		await wait(0.1)
	await wait(0.2)
	check(horde.wave == 2 and horde.left() > 1, "next wave spawned by host")
	print("RESPAWN host ", host.hp, " guest ", guest.hp, " wave ", horde.wave, " left ", horde.left())


func benchmark() -> void:
	horde.rng.seed = 987654
	player.rotation.y = 0.0
	if "crowd" in OS.get_cmdline_user_args() and not horde.replica:
		horde.wave = 49
		horde.break_t = 0.1
		horde.wave_started.connect(func(_n: int) -> void:
			horde.to_spawn = 0
			for i in Horde.MAX_ALIVE - 1:
				horde.spawn_at("noob", Vector3(3.0 * (i % 9 - 4), 0.1, -48.0 - 4.0 * (i / 9))), CONNECT_ONE_SHOT)
	await wait(3.5)
	var graphics := DisplayServer.get_name() != "headless"
	if graphics:
		await screenshot("bench")
	else:
		gun.touch_mode = true
	gun.shot.connect(func(_alt: bool) -> void: shots += 1)
	Input.action_press("shoot")
	if "arms" in OS.get_cmdline_user_args():
		gun.fire(true)
	var frames := PackedFloat32Array()
	var rendered := Engine.get_frames_drawn()
	var start_us := Time.get_ticks_usec()
	var prev := start_us
	var peak := 0
	while prev - start_us < 8000000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - prev) / 1000.0)
		prev = now
		peak = maxi(peak, horde.alive.size())
	Input.action_release("shoot")
	frames.sort()
	check(peak > 0 and shots > 0 and Engine.physics_ticks_per_second == 240, "benchmark wave, shooting and physics")
	if graphics:
		var count := Engine.get_frames_drawn() - rendered
		var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		print("RENDER frames=", count, " samples=", frames.size(), " draw calls=", calls)
		check(absi(count - frames.size()) <= 1 and calls > 100, "rendered game frames")
	print("BENCH ", DisplayServer.get_name(), " ", view.size, " ps1=", settings.ps1, " fov=", settings.fov,
		" third=", settings.third, " enemies=", peak, " shots=", shots, " fps=", frames.size() * 1000000.0 / (prev - start_us),
		" p99_ms=", frames[int(frames.size() * 0.99)])
	print("LAN TEST: ", "FAILED" if failed else "PASS")
	await wait(0.45 if server else 0.2)
	get_tree().quit(1 if failed else 0)
