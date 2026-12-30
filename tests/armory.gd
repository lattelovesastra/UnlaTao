extends "res://game_main.gd"

var failed := false
var folder := OS.get_environment("UMG_SHOTS")


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ", label)


func settle(label := "") -> void:
	for i in 20:
		await get_tree().process_frame
	if label != "" and folder != "":
		await RenderingServer.frame_post_draw
		check(get_viewport().get_texture().get_image().save_png(folder.path_join(label + ".png")) == OK, "capture " + label)


func click(button: Button) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		get_viewport().push_input(event, true)


func _ready() -> void:
	var profile := OS.get_environment("XDG_DATA_HOME")
	if not profile.ends_with("/umg-test-data") or not OS.get_user_data_dir().begins_with(profile + "/"):
		get_tree().quit(2)
		return
	super._ready()
	if "restart" in OS.get_cmdline_user_args():
		check(equipped == "unnamed" and gun.weapon_id == equipped and weapons.size() == 9, "persistent equipment")
		check(coins.bank == 600 and best_score == 8765, "bank and records")
		print("ARMORY RESTART TEST: ", "FAILED" if failed else "PASS")
		get_tree().quit(int(failed))
		return
	await shop()
	if not failed:
		await shooting()
	print("ARMORY TEST: ", "FAILED" if failed else "PASS")
	get_tree().quit(int(failed))


func shop() -> void:
	var a := title.armory
	coins.bank = 1999
	best_score = 8765
	set_setting("language", "ru")
	set_setting("theme", "dark")
	title._update_counts()
	await settle("menu-armory")
	var center := get_viewport().get_visible_rect().get_center()
	check(absf(title.armory_btn.get_global_rect().get_center().x - center.x) < 2, "centered menu")
	click(title.armory_btn)
	await settle("armory")
	check(UI.active(a) and a.cards.get_child_count() == 9, "open shop from title")
	if failed:
		return
	click(a.cards.get_node("unnamed"))
	await settle("unnamed")
	check(UI.active(a.modal) and a.sheet.get_global_rect().get_center().distance_to(center) < 3, "centered model window")
	if failed:
		return
	check(a.action.disabled and not choose_weapon("unnamed") and coins.bank == 1999 and weapons.size() == 1, "insufficient coins")
	var angle := a.pivot.rotation.y
	var motion := InputEventMouseMotion.new()
	motion.position = a.preview.get_global_rect().get_center()
	motion.relative = Vector2(32, 0)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(motion, true)
	check(a.pivot.rotation.y != angle, "drag rotates weapon")
	title.back()
	await settle()
	coins.bank = 10000
	var tmp := ProjectSettings.globalize_path(CFG_PATH + ".tmp")
	check(DirAccess.make_dir_absolute(tmp) == OK, "block profile writes")
	check(not choose_weapon("needle") and equipped == "blaster" and weapons.size() == 1 and coins.bank == 10000, "failed purchase rolls back")
	DirAccess.remove_absolute(tmp)
	var i := 0
	for id: String in Gun.Weapons.LIST:
		var price: int = [0, 350, 350, 800, 900, 1000, 2000, 2000, 2000][i]
		i += 1
		var before: int = coins.bank
		if not price:
			continue
		click(a.cards.get_node(id))
		await settle("buy-" + id)
		check(a.selected == id and not a.action.disabled, "inspect " + id)
		click(a.action)
		await settle()
		check(not UI.active(a.modal) and equipped == id and gun.weapon_id == id and coins.bank == before - price, "purchase " + id)
		check(choose_weapon("blaster") and choose_weapon(id) and coins.bank == before - price, "re-equip for free")
	check(weapons.size() == 9 and coins.bank == 600, "full set")
	title.back()
	set_setting("language", "en")
	set_setting("theme", "light")
	await settle("menu-light")
	click(title.armory_btn)
	await settle("armory-light")
	click(a.cards.get_node("rift"))
	await settle("rift-light")
	check(tr("Armory") == "Armory" and a.action.text == "equip", "English loadout")
	title.back()
	title.back()


func shooting() -> void:
	set_setting("language", "ru")
	start("evil", "classic")
	horde.set_physics_process(false)
	player.respawn(Vector3(0, 130, 0), 0)
	player.set_physics_process(false)
	player.set_process(false)
	player.cam.global_basis = Basis.IDENTITY
	var foes := []
	for pos: Vector3 in [Vector3(0, -1, -6), Vector3(0, -1, -9), Vector3(1.1, -1, -6), Vector3(0, -1, 3)]:
		var foe := horde.spawn_at("noob", gun._origin() + pos, true)
		foe.set_physics_process(false)
		foes.append(foe)
	await advance(0.05)
	player.reload_mul = 1.25
	for id: String in Gun.Weapons.LIST:
		gun.equip(id)
		check(gun.vm_muzzle.position == gun.tp_muzzle.position, "both views " + id)
		var light := 0.0
		for alt in [false, true]:
			gun.clear_shots()
			for target in foes:
				target.hp = 500.0
				target.velocity = Vector3.ZERO
				target.flying = false
				target.stun = 0
				target.last_attacker = null
			player.impulse = Vector3.ZERO
			player.velocity = Vector3.RIGHT * 80
			if id == "blaster" and not alt:
				player.blaster_round = 4
			if id == "bass" and alt:
				horde.orb(gun._origin() + Vector3.FORWARD * 4, player)
			if id == "rail":
				foes[2].global_position = gun._origin() + Vector3(1.1, -1, -7.5)
				await advance(0.03)
			gun.fire(alt)
			var delay: float = gun.alt_cd if alt else gun.cd
			var spec: Dictionary = Gun.Weapons.LIST[id]
			check(is_equal_approx(delay, (spec.alt if alt else spec.rate) / 1.25), "reload " + id)
			if alt:
				gun.alt_cd = delay * 0.5
				hud._readouts()
				check(hud.alt_meter.visible and is_equal_approx(hud.alt_fill.anchor_right, 0.5), "half cooldown with reload boost " + id)
				gun.alt_cd = delay
			if id in ["needle", "skip", "unnamed"]:
				check(foes[0].hp == 500.0 and gun.shots.size() == 1, "projectile in flight " + id)
				if alt and id == "unnamed":
					check(gun.alt_cd > 6, "long orb cooldown")
					await settle("orb-flight")
					check(foes[0].hp == 500.0 and gun.shots[0].pos.distance_to(gun._origin()) < 2, "slow sphere")
				await advance(1.25 if alt else 0.28)
			elif id == "arc" and alt:
				check(foes[0].hp == 498.0, "first coil discharge")
				await advance(2.05)
			elif id == "rift" and alt:
				check(foes[2].velocity.x < 0 and foes[0].hp == 500.0, "well traps before bursting")
				await advance(1.55)
			elif id == "rail" and alt:
				var beam := gun.beam_for(player)
				check(is_equal_approx(beam.mesh.mesh.size.x, 1.68), "3x laser mesh")
				await settle("laser-wide")
				check("×3" in hud.tool_label.text and hud.alt_meter.visible, "beam and cooldown timers together")
				await advance(3.58)
				check(gun.beam_for(player) == beam, "still firing at 3.9s")
				await advance(0.15)
				check(not gun.beam_for(player) and beam.ticks == 40, "four-second beam expires")
			var dmg: float = 500 - foes[0].hp
			check(dmg > 0 and foes[0].last_attacker == player, "attribution " + id)
			if not alt:
				light = dmg
			else:
				check(dmg > light, "stronger alternate " + id)
			match id:
				"blaster": check(player.impulse.length() > 0 if alt else foes[0].stun > 0.6, "buckshot jump / stagger")
				"needle": check(foes[0].velocity.z > 15 if alt else foes[1].hp < 500, "harpoon / pierce")
				"skip": check(is_equal_approx(dmg, 9.0 if alt else 2.8), "out and back hits only once per pass")
				"bass":
					check((foes[3].hp < 500) == alt, "cone / radial")
					if alt:
						check(horde.orbs[0].get("parried", false) and horde.orbs[0].vel.z < 0, "shockwave returns enemy projectile")
						horde.orbs.pop_back().mesh.queue_free()
				"rime": check(dmg == 8.0 and foes[0].chill == 0 and foes[2].chill > 0 if alt else foes[0].chill > 0, "prime / shatter")
				"arc": check(dmg == 8.0 if alt else foes[1].hp < 500 and foes[2].hp < 500 and foes[3].hp == 500, "coil / chain")
				"rift": check(foes[2].velocity.y > 15 if alt else foes[2].velocity.x < 0, "pull / launch")
				"rail":
					check(player.impulse == Vector3.ZERO and foes[0].velocity == Vector3.ZERO and gun.recoil == 0.0, "no recoil on either side")
					check(is_equal_approx(500 - foes[1].hp, dmg * (0.25 if alt else 0.5)), "penetration in distance order")
					check(is_equal_approx(500 - foes[2].hp, dmg * 0.5 if alt else 0.0), "wide beam hits middle foe")
					if alt:
						foes[2].global_position = gun._origin() + Vector3(1.1, -1, -6)
				"unnamed":
					if alt:
						check(foes[3].hp < 500 and dmg > 25 and dmg < 27 and gun.shots.is_empty(), "three barrels, extended radius")
					else:
						check(is_equal_approx(dmg, 2.0601), "homing round damage")
		print("WEAPON ", id, " primary=", light, " alternate=", 500 - foes[0].hp)
	gun.equip("rail")
	gun.cd = 0.0
	gun.touch_mode = true
	Input.action_press("shoot")
	await advance(0.08)
	var held := gun.beam_for(player)
	await advance(0.35)
	check(held and held == gun.beam_for(player) and held.ticks > 3, "held laser reuses mesh")
	Input.action_release("shoot")
	await advance(0.05)
	check(not gun.beam_for(player), "beam stops on release")
	gun.fire(true)
	gun.set_tool("hand")
	hud._readouts()
	check(not hud.alt_meter.visible, "no weapon cooldown on hand")
	check(not gun.beam_for(player), "beam stops on switching tools")
	gun.set_tool("gun")
	gun.alt_cd = 0.0
	hud._readouts()
	check(not hud.alt_meter.visible, "ready weapon")
	var origin := gun._origin()
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = BoxShape3D.new()
	collider.shape.size = Vector3(1, 8, 8)
	wall.add_child(collider)
	scene.add_child(wall)
	wall.global_position = origin + Vector3.RIGHT * 3
	foes[0].global_position = origin + Vector3(-3, -1, 0)
	foes[1].global_position = origin + Vector3(6, -1, 0)
	player.cam.look_at(origin + Vector3.RIGHT)
	await advance(0.05)
	var hp: float = foes[0].hp
	var covered: float = foes[1].hp
	gun.equip("skip")
	gun.fire(false)
	await advance(0.18)
	check(is_equal_approx(hp - foes[0].hp, 2.8), "wall bounce without multiplying damage")
	gun.equip("bass")
	gun.fire(true)
	check(foes[1].hp == covered, "solid wall blocks shockwave")
	gun.equip("rail")
	gun.fire(true)
	await advance(0.15)
	check(foes[1].hp == covered, "wall blocks beam")
	gun.equip("unnamed")
	player.cam.global_basis = Basis.IDENTITY
	foes[2].global_position = origin + Vector3(2, -1, -9)
	await advance(0.05)
	hp = foes[2].hp
	player.cam.global_basis = Basis(Vector3.RIGHT, deg_to_rad(-30))
	gun.fire(false)
	var stray := gun.shots.back() as Gun.Volley
	await advance(0.3)
	check(not stray.target and stray.dir.is_equal_approx(-player.cam.global_basis.z) and foes[2].hp == hp, "downward shot cannot acquire outside 25 degrees")
	gun.clear_shots()
	player.cam.global_basis = Basis.IDENTITY
	gun.fire(false)
	await advance(0.35)
	check(foes[2].hp < hp, "seeking missile curves into an off-axis enemy")
	player.cam.look_at(origin + Vector3.RIGHT)
	gun.fire(true)
	await advance(0.25)
	check(gun.shots.size() == 1, "sphere not yet at wall")
	get_tree().paused = true
	var location := gun.shots[0].pos
	await settle()
	check(gun.shots[0].pos == location, "pause stops flight")
	get_tree().paused = false
	await advance(0.29)
	check(gun.shots.is_empty() and foes[1].hp < covered, "sphere edge touches wall before center")
	gun.fire(true)
	await advance(0.1)
	foes[1].chill = 1.35
	var record := runs.capture()
	record.enemies[0].erase("chill")
	var cd: float = gun.alt_cd
	player.cam.global_basis = Basis.IDENTITY
	gun.fire(false)
	await advance(0.05)
	var turning := gun.shots.back() as Gun.Volley
	var spent := Vector3.FORWARD.angle_to(turning.dir)
	var midflight := runs.capture()
	start("evil", "classic")
	runs.restore(midflight)
	turning = gun.shots.back()
	check(spent > 0.0 and is_equal_approx(spent + turning.steering_left, deg_to_rad(25)), "save preserves remaining steering")
	horde.alive[2].global_position = origin + Vector3(28, -1, -18)
	await advance(0.4)
	check(absf(rad_to_deg(Vector3.FORWARD.angle_to(turning.dir)) - 25.0) < 0.01, "tracking a moving target stops at 25 degrees")
	start("evil", "classic")
	check(gun.shots.is_empty(), "scene change clears projectiles")
	runs.restore(record)
	check(gun.weapon_id == "unnamed" and is_equal_approx(gun.alt_cd, cd) and horde.alive[0].chill == 0.0, "v1 restore")
	check(horde.alive[1].chill == 1.35, "chill duration restored")
	check(gun.shots.size() == 1 and gun.shots[0].pos == record.shots[0].pos and gun.shots[0].shooter == player, "in-flight orb restored")
	record.erase("shots")
	start("evil", "classic")
	runs.restore(record)
	check(gun.shots.is_empty(), "old slot without shots")


func advance(seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame
