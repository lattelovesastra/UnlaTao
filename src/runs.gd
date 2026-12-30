extends RefCounted

const Volley := preload("res://volley.gd")
const VERSION := 1
const SLOTS := 3
const MAPS := {"classic": "Classic arena", "day": "Surf · Day", "night": "Surf · Night", "pinball": "Pinball"}
const WAVE := ["wave", "fighting", "to_spawn", "spawn_t", "break_t", "score", "combo", "combo_t",
	"rank_shown", "streak_n", "streak_t", "hurt_wave", "taunt_t", "crumb_base", "crumb_t"]
const ACTOR := ["global_position", "rotation", "velocity", "hp", "dead", "hurt_t", "impulse", "air_jumps",
	"stamina", "dash_t", "dash_dir", "dash_entry", "sliding", "slide_t", "slide_cd", "crouched",
	"wallrunning", "wall_n", "wall_t", "last_wall_n", "air_t", "ground_t", "pad_cd", "hook_on", "hook_point", "hook_len"]
const WEAPON := ["tool", "cd", "alt_cd", "kick_cd", "punch_cd", "hook_cd", "hook_r_cd"]
const ITEMS := ["ammo", "ammo_left", "item", "item_uses", "shield", "paid_wave", "paid_boss", "pending"]
const ENEMY := ["kind", "global_position", "rotation", "velocity", "nick", "hp", "max_hp", "punch_cd",
	"shoot_cd", "ram_cd", "stun", "flying", "fly_t", "fly_from", "spin", "kicked", "down_t", "bubble",
	"bubble_t", "talk_t", "pad_cd", "wind", "wind_max", "think_t", "sees", "crumb", "stuck_t",
	"lunge_cd", "fuse", "beep_t", "blink_cd", "aiming", "aim_cd", "aim_pt", "dive_t", "dive_dir",
	"dive_cd", "orbit", "stomp_cd", "stomping", "throw_cd", "throwing", "bowl_n"]
const PROP := ["global_transform", "linear_velocity", "angular_velocity", "gone", "thrown", "parried", "visible",
	"collision_layer", "collision_mask", "freeze", "sleeping"]

var main: Node
var slot := 1


func path(mode: String, index: int) -> String:
	return "user://run-%s-%d.sav" % ["lan" if mode == "lan" else "solo", index]


func _hash(data: PackedByteArray) -> PackedByteArray:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(data)
	return digest.finish()


func read_slot(mode: String, index: int) -> Dictionary:
	var file := FileAccess.open(path(mode, index), FileAccess.READ)
	if not file or file.get_length() <= 32 or file.get_length() > 4194304:
		return {}
	var digest := file.get_buffer(32)
	var data := file.get_buffer(file.get_length() - 32)
	if _hash(data) != digest:
		return {}
	var run: Variant = bytes_to_var(data)
	if not run is Dictionary or run.get("version") != VERSION or run.get("mode") != mode or not run.get("arena") in MAPS:
		return {}
	if not run.has_all(["date", "wave", "players", "enemies", "items", "props", "orbs", "rings", "crumbs", "rng"]):
		return {}
	if run.players.size() != (2 if mode == "lan" else 1) or not run.wave.has_all(WAVE):
		return {}
	return run


func save() -> bool:
	if not main.horde.waves or main.horde.replica:
		return false
	var dest := path(main.mode, slot)
	var temp := dest + ".tmp"
	var data := var_to_bytes(capture())
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	file.store_buffer(_hash(data))
	file.store_buffer(data)
	file.flush()
	var ok := file.get_error() == OK and file.get_length() == data.size() + 32
	file.close()
	if not ok or DirAccess.rename_absolute(temp, dest) != OK:
		DirAccess.remove_absolute(temp)
		return false
	main.save()
	return true


func _take(node: Object, fields: Array) -> Dictionary:
	var data := {}
	for key in fields:
		data[key] = node.get(key)
	return data


func _put(node: Object, fields: Array, data: Dictionary) -> void:
	for key in fields:
		node.set(key, data[key])


# The coin bank belongs to the profile. Save unavailable pickups and loose coins per player.
func pickups() -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var index := 0
	for c in main.coins.coins:
		if c.kind == "map":
			if not c.alive and c.home.x < 1000:
				result.append_array(PackedFloat32Array([index, c.t]))
			index += 1
		else:
			result.append_array(PackedFloat32Array([-1 if c.kind == "drop" else -2, c.t,
				c.pos.x, c.pos.y, c.pos.z, c.vel.x, c.vel.y, c.vel.z, int(c.air), c.get("punches", 0)]))
	return result


func _pickups(data: PackedFloat32Array) -> void:
	var i := 0
	var count: int = main.coins.coins.size()
	while i + 1 < data.size():
		var id := int(data[i])
		if id >= 0:
			if id < count:
				var c: Dictionary = main.coins.coins[id]
				c.alive = false
				c.t = data[i + 1]
				c.mi.hide()
			i += 2
		elif i + 9 < data.size():
			var pos := Vector3(data[i + 2], data[i + 3], data[i + 4])
			var vel := Vector3(data[i + 5], data[i + 6], data[i + 7])
			if pos.is_finite() and vel.is_finite():
				var c: Dictionary = main.coins._add(pos, "drop" if id == -1 else "toss", vel)
				c.t = data[i + 1]
				c.air = bool(data[i + 8])
				c.punches = int(data[i + 9])
			i += 10
		else:
			break


func _player(p: CharacterBody3D) -> Dictionary:
	var data := _take(p, ACTOR)
	if p.proxy:
		# Save the most recent network pose, not the interpolated avatar on screen.
		data.global_position = main.lan.target
		data.rotation = Vector3(0, main.lan.aim.x, 0)
	data.pitch = main.lan.aim.y if p.proxy else p.head.rotation.x
	data.hooks = p.hooks.duplicate(true)
	data.revive_in = main.lan.revive_in if p.proxy else main.death_t
	data.balance = main.perks.guest.duplicate(true) if p.proxy else main.perks.balance()
	data.gun = main.lan.remote_weapon.duplicate() if p.proxy else _take(main.gun, WEAPON)
	data.gun.blaster_round = p.blaster_round
	data.pickups = main.lan.remote_pickups if p.proxy else pickups()
	return data


func capture() -> Dictionary:
	var h: Node = main.horde
	var run := {"version": VERSION, "mode": main.mode, "arena": main.arena_id, "slot": slot,
		"date": Time.get_datetime_string_from_system(false, true).left(16), "wave": _take(h, WAVE),
		"players": [_player(main.player)], "items": _take(main.perks, ITEMS), "rng": h.rng.state,
		"crumbs": h.crumbs.duplicate(), "enemies": [], "orbs": [], "shots": [], "props": [], "rings": []}
	if main.perks.open:
		run.items.pending = 0.1
	if h.mate:
		run.players.append(_player(h.mate))
	var living := []
	for e in h.alive:
		if not is_instance_valid(e) or e.dead:
			continue
		living.append(e)
		var info := _take(e, ENEMY)
		info.chill = e.chill
		info.target_guest = e.player == h.mate
		info.attacker = -1 if not e.last_attacker else int(e.last_attacker == h.mate)
		if e.boss_ai:
			info.ai = e.boss_ai.state.duplicate(true)
		run.enemies.append(info)
	for s: Volley in main.gun.shots:
		if s.id == "rail" and not s.heavy:
			continue
		var data := _take(s, Volley.STATE)
		if s.id == "unnamed" and not s.heavy:
			data.steering_left = s.steering_left
		data.owner = int(s.shooter == h.mate)
		data.lock_on = living.find(s.target) if is_instance_valid(s.target) else -1
		data.pierced = []
		for i in living.size():
			if living[i].get_rid() in s.pierced:
				data.pierced.append(i)
		run.shots.append(data)
	for o in h.orbs:
		run.orbs.append({"pos": o.mesh.global_position, "vel": o.vel, "life": o.life,
			"owner": living.find(o.get("owner")), "parried": o.get("parried", false)})
	for i in main.props.bodies.size():
		var p: RigidBody3D = main.props.bodies[i]
		var crate: bool = p in main.props.thrown
		if p.home.origin.x > 1000 or (not crate and p.sleeping and p.global_transform == p.home and not p.gone):
			continue
		var data := _take(p, PROP)
		data.index = -1 if crate else i
		run.props.append(data)
	for r in main.world.rings:
		run.rings.append(Vector2(r.side, r.cd))
	return run


func _restore_player(p: CharacterBody3D, data: Dictionary) -> void:
	_put(p, ACTOR, data)
	# Older runs could have a larger health bonus at the same level.
	p.hp = minf(p.hp, p.HP_MAX)
	p.blaster_round = data.gun.get("blaster_round", 0)
	p.head.rotation.x = data.pitch
	p.hooks = data.hooks.duplicate(true)
	if p.proxy:
		main.lan.revive_in = data.revive_in
		main.lan.target = p.global_position
		main.lan.aim = Vector2(p.rotation.y, data.pitch)
		main.lan.remote_weapon = data.gun.duplicate()
		main.lan.remote_gun.visible = data.gun.tool == "gun"
		main.lan.remote_pickups = data.pickups
	else:
		main.death_t = data.revive_in
		p.input_enabled = not p.dead
		main.gun.set_tool(data.gun.tool)
		_put(main.gun, WEAPON, data.gun)
		_pickups(data.pickups)
		if p.dead:
			main.hud.show_death(main.horde.score, main.horde.wave)


# Called after start() has reset the arena. Never replay a spawn, kill or wave signal.
func restore(run: Dictionary) -> void:
	var h: Node = main.horde
	var shop: Node = main.perks
	var actors := [main.player, main.lan.remote]
	if h.replica:
		actors.reverse()
	_put(h, WAVE, run.wave)
	h.rng.state = run.rng
	h.crumbs.assign(run.crumbs)
	main.hud.shown_score = h.score
	var host: Dictionary = run.players[0].balance
	if main.mode == "lan":
		shop.set_balances(run.players[int(h.replica)].balance, run.players[int(not h.replica)].balance)
	else:
		for id in host.owned:
			for n in host.owned[id]:
				shop.apply(id, true)
		shop.tokens = host.tokens
		shop.lives = host.lives
	_put(shop, ITEMS, run.items)
	if h.replica:
		shop.pending = 0.0
	for i in run.players.size():
		_restore_player(actors[i], run.players[i])
	for info in run.enemies:
		var e: CharacterBody3D = h.spawn_at(info.kind, info.global_position, true)
		_put(e, ENEMY, info)
		e.chill = info.get("chill", 0.0)
		e.player = actors[int(info.target_guest)]
		if info.attacker >= 0:
			e.last_attacker = actors[info.attacker]
		if e.flying:
			e.floor_snap_length = 0.0
			h.add_flyer(e)
		if e.boss_ai:
			e.boss_ai.show_phase(info.ai.duplicate(true))
		if h.lan:
			h.lan.enemy_id += 1
			e.net_id = h.lan.enemy_id
			e.net_pos = e.global_position
			e.net_yaw = e.rotation.y
			if h.replica:
				h.lan.enemies[e.net_id] = e
	for data in run.get("shots", []):
		var owner: CharacterBody3D = actors[data.owner]
		if data.id == "rail" and (main.lan.remote_id if owner.proxy else main.gun.weapon_id) != "rail":
			continue
		var shot := Volley.new(main.gun, owner, data.id, data.heavy, data.tint)
		_put(shot, Volley.STATE, data)
		shot.steering_left = data.get("steering_left", 0.0)
		if data.lock_on >= 0:
			shot.target = h.alive[data.lock_on]
		for index in data.pierced:
			shot.pierced.append(h.alive[index].get_rid())
		shot.show()
		main.gun.shots.append(shot)
	for data in run.orbs:
		if h.replica:
			main.lan.brick(data.id, data.pos, data.vel)
		else:
			var mesh: MeshInstance3D = h.fx.brick_mesh()
			mesh.global_position = data.pos
			data.id = mesh.get_instance_id()
			h.orbs.append({"mesh": mesh, "vel": data.vel, "life": data.life, "parried": data.parried,
				"owner": h.alive[data.owner] if data.owner >= 0 else null})
	for data in run.props:
		if data.index < 0:
			main.props.throw(data.global_transform.origin, data.global_transform.origin)
		var p: RigidBody3D = main.props.bodies[data.index]
		_put(p, PROP, data)
		p.force_update_transform()
	for i in mini(main.world.rings.size(), run.rings.size()):
		main.world.rings[i].side = run.rings[i].x
		main.world.rings[i].cd = run.rings[i].y
