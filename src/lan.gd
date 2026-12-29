extends Node

const UI := preload("res://ui.gd")
const Player := preload("res://player.gd")
const Skins := preload("res://skins.gd")
const Outfits := preload("res://outfits.gd")
const Enemy := preload("res://enemy.gd")
const Horde := preload("res://horde.gd")
const Gun := preload("res://gun.gd")
const PORT := 24577
const STEP := 1.0 / 40.0
const STRIDE := 10

var main: Node
var panel: CenterContainer
var address: LineEdit
var status: Label
var host_btn: Button
var join_btn: Button
var mate_label: Label
var displayed_hp := -1
var peer: ENetMultiplayerPeer
var hosting := false
var other := 0
var remote: Player
var remote_gun: Node3D
var remote_skin: Dictionary
var remote_id := "blaster"
var other_outfit := {}
var recovery := {}
var remote_weapon := {}
var remote_pickups := PackedFloat32Array()
var inventory_timer := 0.0
var ping_timer := 0.0
var ping_label: Label
var guest_saved := false
var horde: Horde
var enemy_id := 0
var enemies := {}
var bricks := {}
var snapshot := PackedFloat32Array()
var snapshot_age := 0.0
var health_rev := 0
var revive_in := 0.0
var falling := false
var next_attack := {}
var clock := 0.0
var age := 0.0
var target := Vector3.ZERO
var aim := Vector2.ZERO
var life := 0
var other_life := 0
var pose := {"speed": 0.0, "vy": 0.0, "on_floor": true, "sliding": false,
	"crouched": false, "dashing": false, "slamming": false, "dead": false, "look_yaw": 0.0}


func _ready() -> void:
	set_process(false)
	horde = main.horde
	horde.wave_started.connect(_wave.bind(true))
	horde.wave_cleared.connect(_wave.bind(false))
	main.player.hurt_taken.connect(_damage.bind(main.player))
	main.coins.tossed.connect(func() -> void:
		if other:
			var coin: Dictionary = main.coins.coins.back()
			attack("toss", coin.pos, coin.vel))
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_lost)
	multiplayer.server_disconnected.connect(_lost)
	multiplayer.peer_disconnected.connect(func(id: int) -> void:
		if hosting and other == id:
			_lost())
	panel = CenterContainer.new()
	main.title.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.hide()
	var page := PanelContainer.new()
	UI.decorate(page, 0)
	panel.add_child(page)
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 530
	col.add_theme_constant_override("separation", 14)
	page.add_child(col)
	col.add_child(UI.pen("LAN co-op", 42))
	col.add_child(UI.heading("LAN or Tailscale · 2 players", 22))
	host_btn = _button(col, "Host", host, UI.GREEN)
	address = LineEdit.new()
	address.max_length = 15
	address.placeholder_text = "Host IPv4 address"
	address.add_theme_font_size_override("font_size", 22)
	address.text_submitted.connect(func(_text: String) -> void: join())
	col.add_child(address)
	join_btn = _button(col, "Join", join, UI.SKY)
	status = UI.pen("", 20)
	col.add_child(status)
	_button(col, "back", back, UI.ORANGE)
	mate_label = UI.label("", 18, UI.GREEN)
	mate_label.position = Vector2(18, 62)
	main.hud.add_child(mate_label)
	mate_label.hide()
	ping_label = UI.label("", 17, UI.SKY)
	ping_label.position = Vector2(18, 87)
	main.hud.add_child(ping_label)
	ping_label.hide()


func _button(parent: Control, text: String, action: Callable, accent: Color) -> Button:
	var button := UI.button(Button.new(), accent, 23)
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		displayed_hp = -1


func open(message := "") -> void:
	main.title.close()
	UI.panel(panel, true, panel)
	_busy(false, message)
	host_btn.grab_focus()


func _busy(on: bool, message: String) -> void:
	host_btn.disabled = on
	join_btn.disabled = on
	address.editable = not on
	status.text = message


func back() -> void:
	stop()
	UI.panel(panel, false, panel)
	main.title.open()


func host() -> void:
	if peer:
		return
	var server := ENetMultiplayerPeer.new()
	if server.create_server(PORT, 1) != OK:
		status.text = "Could not open UDP port"
		return
	hosting = true
	peer = server
	multiplayer.multiplayer_peer = peer
	var ips := PackedStringArray()
	for ip: String in IP.get_local_addresses():
		if ip.contains(":") or ip.begins_with("127."):
			continue
		if ip.begins_with("100."):
			ips.insert(0, ip)
		elif ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			ips.append(ip)
	_busy(true, tr("Waiting for player 2…") + "\n" + "  ·  ".join(ips.slice(0, 3)) + "   UDP %d" % PORT)


func join() -> void:
	if peer:
		return
	var ip := address.text.strip_edges()
	if not ip.is_valid_ip_address() or ip.contains(":"):
		status.text = "Enter a valid IPv4 address"
		return
	var client := ENetMultiplayerPeer.new()
	if client.create_client(ip, PORT) != OK:
		status.text = "Connection failed"
		return
	hosting = false
	peer = client
	multiplayer.multiplayer_peer = peer
	_busy(true, "Connecting…")
	clock = 0.0
	set_process(true)


func _lost() -> void:
	if peer:
		set_process(false)
		# On server loss Godot clears the RPC cache as soon as the signal returns.
		if not hosting and get_parent():
			main.remove_child(self)
		_disconnect.call_deferred(peer)


func _disconnect(connection: ENetMultiplayerPeer) -> void:
	if not peer or connection != peer:
		return
	var playing := other != 0
	if playing:
		if hosting and remote and not guest_saved:
			recovery = main.runs.capture()
		if not hosting:
			main.save()
		if main.menu.opened:
			main.menu.close()
		main.open_title()
	else:
		stop()
	open("Player disconnected" if playing else "Connection failed")


func stop() -> void:
	set_process(false)
	if peer:
		var old := peer
		peer = null
		other = 0
		# Let Godot drop the bound RPC cache entry before resetting the peer.
		if get_parent():
			main.remove_child(self)
		main.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		old.close()
		main.add_child(self)
	if remote:
		horde.mate = null
		horde.lan = null
		horde.replica = false
		horde.set_physics_process(true)
		main.player.client_hp = false
		enemies.clear()
		for id in bricks:
			bricks[id].mesh.queue_free()
		bricks.clear()
		remote.queue_free()
		remote = null
	mate_label.hide()
	ping_label.hide()
	other_outfit = {}
	displayed_hp = -1
	hosting = false


func _appearance() -> Dictionary:
	var data: Dictionary = main.outfits.items[main.outfits.active].duplicate()
	data.erase("name")
	data.weapon = main.skins.equipped
	data.arm = main.gun.weapon_id
	return data


func _connected() -> void:
	if peer and not hosting:
		_hello.rpc_id(1, _appearance())


@rpc("any_peer", "call_remote", "reliable")
func _hello(outfit: Dictionary) -> void:
	if not hosting or other != 0:
		return
	other = multiplayer.get_remote_sender_id()
	peer.refuse_new_connections = true
	other_outfit = outfit
	_welcome.rpc_id(other, _appearance())
	UI.panel(panel, false, panel)
	main.title.show_runs("lan")


@rpc("authority", "call_remote", "reliable")
func _welcome(outfit: Dictionary) -> void:
	if peer and not hosting and other == 0:
		other = 1
		other_outfit = outfit
		set_process(false)
		_busy(true, "Host is choosing a run…")


func launch(arena: String, run: Dictionary) -> void:
	if not hosting or not other or remote:
		return
	recovery = {}
	_begin(arena, run)
	_start_match.rpc_id(other, arena, main.runs.slot, run)


@rpc("authority", "call_remote", "reliable")
func _start_match(arena: String, slot: int, run: Dictionary) -> void:
	if other != 1 or remote or not arena in main.Runs.MAPS:
		return
	main.runs.slot = slot
	_begin(arena, run)


func spawn(guest: bool) -> Vector3:
	return Vector3(1.6 if guest else -1.6, 0.5, 0.0)


func yaw(guest: bool) -> float:
	return 1.0 if guest else -1.0


func _begin(arena: String, run: Dictionary) -> void:
	UI.panel(panel, false, panel)
	clock = 0.0
	age = 0.0
	life = 0
	other_life = 0
	enemy_id = 0
	health_rev = 0
	guest_saved = false
	ping_timer = 0.0
	inventory_timer = 0.0
	remote_pickups = PackedFloat32Array()
	remote_weapon = {"tool": "gun", "cd": 0.0, "alt_cd": 0.0, "kick_cd": 0.0, "punch_cd": 0.0, "hook_cd": 0.0, "hook_r_cd": 0.0}
	revive_in = 0.0
	falling = false
	next_attack.clear()
	target = spawn(hosting)
	aim = Vector2(yaw(hosting), 0.0)
	remote = Player.new()
	remote.proxy = true
	main.scene.add_child(remote)
	main.fx.blob(remote, 1.3)
	remote.respawn(target, aim.x)
	remote.avatar.dress(Outfits.appearance(other_outfit))
	remote_skin = Skins.LIST[0]
	for s: Dictionary in Skins.LIST:
		if s.id == other_outfit.get("weapon"):
			remote_skin = s
	var id: Variant = other_outfit.get("arm")
	remote_id = id if id is String and Gun.Weapons.LIST.has(id) else "blaster"
	remote_gun = Gun.Weapons.model(remote_id, remote_skin, 4)
	remote.avatar.attach_gun(remote_gun)
	main.start("lan", arena)
	horde.lan = self
	horde.replica = not hosting
	horde.set_physics_process(hosting)
	main.player.client_hp = not hosting
	remote.client_hp = not hosting
	if hosting:
		horde.mate = remote
		remote.perks = main.perks
		remote.hurt_taken.connect(_damage.bind(remote))
	if not run.is_empty():
		main.runs.restore(run)
		if hosting:
			var now := Time.get_ticks_msec()
			next_attack.shot = now + roundi(remote_weapon.cd * 1000)
			next_attack.shotgun = now + roundi(remote_weapon.alt_cd * 1000)
	mate_label.show()
	set_process(true)


func _process(delta: float) -> void:
	clock += delta
	if other == 0:
		if clock >= 10.0:
			_disconnect(peer)
		return
	ping_label.visible = main.settings.ping
	ping_timer -= delta
	if ping_label.visible and ping_timer <= 0.0:
		ping_timer = 0.5
		var connection := peer.get_peer(other)
		if connection:
			ping_label.text = tr("Ping: %d ms") % roundi(connection.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
	if hosting:
		_server_tick(delta)
	else:
		inventory_timer -= delta
		if inventory_timer <= 0:
			inventory_timer = 0.5
			_inventory.rpc_id(1, main.runs.pickups())
		snapshot_age = minf(snapshot_age + delta, 0.05)
		for id in bricks:
			var b: Dictionary = bricks[id]
			b.mesh.global_position += b.vel * delta
			b.mesh.rotate_x(delta * 14.0)
	if clock >= STEP:
		clock = fmod(clock, STEP)
		var p: Player = main.player
		var flags := int(p.is_on_floor()) | int(p.sliding) << 1 | int(p.crouched) << 2 | int(p.dash_t > 0) << 3 | int(main.gun.tool == "gun") << 4
		var g: Gun = main.gun
		var gear := PackedFloat32Array([p.stamina, p.air_jumps, g.cd, g.alt_cd, g.kick_cd, g.punch_cd, g.hook_cd, g.hook_r_cd,
			p.dash_t, p.dash_dir.x, p.dash_dir.y, p.dash_dir.z, p.dash_entry])
		if g.weapon_id == "rail" and g.beam_for(p):
			var origin := g._origin()
			var dir := g._fwd()
			gear.append_array(PackedFloat32Array([origin.x, origin.y, origin.z, dir.x, dir.y, dir.z]))
		_motion.rpc_id(other, life, p.global_position, p.velocity, Vector2(p.rotation.y, p.head.rotation.x), flags, gear)
		if hosting:
			_send_snapshot()
		var hp := ceili(remote.hp)
		if hp != displayed_hp:
			displayed_hp = hp
			mate_label.text = "Teammate respawning…" if remote.dead else tr("Teammate: %d HP") % hp
	age = minf(age + delta, 0.05)
	var k := 1.0 - exp(-32.0 * delta)
	remote.global_position = remote.global_position.lerp(target + remote.velocity * age, k)
	remote.rotation.y = lerp_angle(remote.rotation.y, aim.x, k)
	remote.head.rotation.x = lerpf(remote.head.rotation.x, aim.y, k)
	remote.avatar.look = remote.head.rotation.x
	remote.avatar.aim = 1.0 if remote_gun.visible and not remote.dead else 0.0
	pose.speed = remote.horizontal_speed()
	pose.vy = remote.velocity.y
	pose.dead = remote.dead
	remote.avatar.animate(delta, pose)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _motion(epoch: int, pos: Vector3, vel: Vector3, angles: Vector2, flags: int, gear: PackedFloat32Array) -> void:
	if not remote or multiplayer.get_remote_sender_id() != other or epoch != other_life or remote.dead or not gear.size() in [13, 19]:
		return
	if not pos.is_finite() or not vel.is_finite() or not angles.is_finite() or pos.length_squared() > 4000000.0:
		return
	for value in gear:
		if not is_finite(value):
			return
	age = 0.0
	target = pos
	aim = angles
	remote.velocity = vel.limit_length(250.0)
	if remote.global_position.distance_squared_to(pos) > 144.0:
		remote.global_position = pos
	pose.on_floor = bool(flags & 1)
	pose.sliding = bool(flags & 2)
	pose.crouched = bool(flags & 4)
	remote.sliding = pose.sliding
	remote.crouched = pose.crouched
	remote.stamina = clampf(gear[0], 0, remote.STAMINA_MAX)
	remote.air_jumps = clampi(int(gear[1]), 0, remote.MAX_AIR_JUMPS)
	remote.dash_t = clampf(gear[8], 0.0, remote.DASH_TIME)
	remote.dash_dir = Vector3(gear[9], gear[10], gear[11]).limit_length()
	remote.dash_entry = clampf(gear[12], 0.0, 150.0)
	pose.dashing = bool(flags & 8)
	remote_gun.visible = bool(flags & 16)
	if remote_id == "rail" and gear.size() == 19:
		var beam: Gun.Volley = main.gun.beam_for(remote)
		var origin := Vector3(gear[13], gear[14], gear[15])
		var dir := Vector3(gear[16], gear[17], gear[18])
		if beam and origin.distance_squared_to(pos) <= 25.0 and dir.is_normalized():
			beam.pos = origin
			beam.dir = dir
	remote_weapon.tool = "gun" if remote_gun.visible else "hand"
	remote_weapon.cd = clampf(gear[2], 0, 1)
	remote_weapon.alt_cd = clampf(gear[3], 0, main.gun.delay(remote_id, true, remote))
	remote_weapon.kick_cd = clampf(gear[4], 0, 1)
	remote_weapon.punch_cd = clampf(gear[5], 0, 1)
	remote_weapon.hook_cd = clampf(gear[6], 0, 1)
	remote_weapon.hook_r_cd = clampf(gear[7], 0, 1)
	if hosting:
		if pos.y < -16.0 and not falling:
			remote.hurt(15.0, Vector3.ZERO)
		falling = pos.y < -16.0


@rpc("any_peer", "call_remote", "unreliable_ordered", 3)
func _inventory(data: PackedFloat32Array) -> void:
	if hosting and remote and multiplayer.get_remote_sender_id() == other and data.size() <= 8192:
		for value in data:
			if not is_finite(value):
				return
		remote_pickups = data


@rpc("any_peer", "call_remote", "reliable")
func request_save(data: PackedFloat32Array) -> void:
	if hosting and remote and multiplayer.get_remote_sender_id() == other and not guest_saved:
		_inventory(data)
		guest_saved = main.runs.save()
		_saved.rpc_id(other, guest_saved)


@rpc("authority", "call_remote", "reliable")
func _saved(ok: bool) -> void:
	if main.menu.saving:
		main.menu.saved.call_deferred(ok)


func _server_tick(delta: float) -> void:
	remote.regenerate(delta)
	if remote.impulse != Vector3.ZERO:
		_push.rpc_id(other, remote.impulse)
		remote.impulse = Vector3.ZERO
	if main.player.dead:
		main.death_t -= delta
		if main.death_t <= 0.0:
			_revive.rpc(false)
	if remote.dead:
		revive_in -= delta
		if revive_in <= 0.0:
			_revive.rpc(true)


func attack(kind: String, origin: Vector3, dir: Vector3) -> void:
	_attack.rpc_id(other, life, kind, origin, dir)


# Only send the action and aim. The server repeats the game's ray/area queries.
@rpc("any_peer", "call_remote", "reliable")
func _attack(epoch: int, kind: String, origin: Vector3, dir: Vector3) -> void:
	if not remote or multiplayer.get_remote_sender_id() != other or epoch != other_life or remote.dead or main.perks.open:
		return
	if not origin.is_finite() or not dir.is_finite() or dir.is_zero_approx():
		return
	var gun: Gun = main.gun
	if kind == "beam_off":
		gun.stop_beam(remote)
		return
	if hosting:
		var tolerance := minf(16.0, 5.0 + 0.16 * remote.velocity.length())
		if origin.distance_to(remote.global_position) > tolerance:
			return
		var delay: float
		match kind:
			"shot", "shotgun": delay = gun.delay(remote_id, kind == "shotgun", remote)
			"kick": delay = gun.KICK_CD
			"punch": delay = 0.22
			"hook", "toss": delay = 0.1
			_: return
		var now := Time.get_ticks_msec()
		var earliest: int = next_attack.get(kind, 0)
		if now + 60 < earliest:
			return
		next_attack[kind] = maxi(now, earliest) + roundi(delay * 1000)
		if kind == "shotgun" and remote_id == "blaster":
			next_attack.shot = now + roundi(delay * Gun.PUMP * 1000)
		if kind == "shotgun":
			remote_weapon.alt_cd = delay
	if kind == "toss":
		main.coins._add(origin, "toss", dir.limit_length(180.0))
		return
	dir = dir.normalized()
	match kind:
		"shot", "shotgun":
			gun.fire(kind == "shotgun", origin, dir)
		"kick":
			remote.avatar.kick = 1.0
			gun._melee_hit(origin, dir, 3.4, 2.2, gun.KICK_POWER, kind, false, remote)
		"punch":
			remote.avatar.punch = 1.0
			gun._melee_hit(origin, dir, 3.3, 2.1, gun.KICK_POWER * 1.05, kind, false, remote)
		"hook":
			var ray := PhysicsRayQueryParameters3D.create(origin, origin + dir * gun.HOOK_RANGE, 1 | 2 | 16)
			var hit := remote.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				main.fx.tracer(remote.head.global_position, hit.position, false, UI.SKY)
				if hosting and hit.collider is Enemy:
					hit.collider.yank(remote.global_position + Vector3(dir.x, 0.0, dir.z).normalized() * 3.0 + Vector3.UP * 1.2)


@rpc("authority", "call_remote", "reliable")
func confirm_hit(kill: bool, headshot: bool) -> void:
	main.gun.hit.emit(kill, headshot)


@rpc("authority", "call_remote", "reliable")
func parry(what: String) -> void:
	main.gun.parried.emit(what)


func _damage(amount: float, victim: Player) -> void:
	if not hosting or not other:
		return
	horde.hurt_wave = true
	var guest := victim == remote
	var push := Vector3.ZERO
	if guest:
		push = victim.impulse
		victim.impulse = Vector3.ZERO
		if victim.hp <= 0.0:
			revive_in = 3.0
			victim.velocity = Vector3.ZERO
	health_rev += 1
	_wound.rpc_id(other, guest, victim.hp, amount, push)


@rpc("authority", "call_remote", "reliable")
func _wound(guest: bool, hp: float, amount: float, push: Vector3) -> void:
	health_rev += 1
	var victim: Player = main.player if guest else remote
	victim.apply_hit(hp, amount, push)
	if victim.dead:
		victim.velocity = Vector3.ZERO


@rpc("authority", "call_remote", "reliable")
func _push(push: Vector3) -> void:
	main.player.impulse += push


@rpc("authority", "call_local", "reliable")
func _revive(guest: bool) -> void:
	health_rev += 1
	if guest == hosting:
		other_life += 1
		target = spawn(guest)
		aim = Vector2(yaw(guest), 0.0)
		falling = false
		remote.respawn(target, aim.x)
	else:
		life += 1
		main.rescue_at = 0
		main.hud.hide_death()
		main.respawn()
		main.player.input_enabled = not main.menu.opened


func _wave(n: int, started: bool) -> void:
	if hosting and other and horde.wave == n:
		_wave_event.rpc_id(other, n, started, horde.to_spawn)


func sync_shop() -> void:
	health_rev += 1
	_balances.rpc_id(other, main.perks.balance(), main.perks.guest, main.player.hp, remote.hp)


@rpc("authority", "call_remote", "reliable")
func _balances(host_stats: Dictionary, guest_stats: Dictionary, host_hp: float, guest_hp: float) -> void:
	health_rev += 1
	main.perks.set_balances(guest_stats, host_stats)
	main.player.hp = guest_hp
	remote.hp = host_hp


@rpc("any_peer", "call_remote", "reliable")
func purchase(id: String, level: int) -> void:
	if hosting and remote and multiplayer.get_remote_sender_id() == other:
		main.perks.buy(id, level, true)


@rpc("authority", "call_local", "reliable")
func shop_phase(open: bool) -> void:
	if open:
		if main.menu.opened:
			main.menu.layer = 14
		main.perks.show_shop()
	else:
		main.perks.close()


@rpc("any_peer", "call_remote", "reliable")
func shop_done() -> void:
	if hosting and remote and multiplayer.get_remote_sender_id() == other and main.perks.open:
		main.perks.ready_guest = true
		if main.perks.ready_local:
			shop_phase.rpc(false)


@rpc("authority", "call_remote", "reliable")
func boss_phase(id: int, state: Dictionary) -> void:
	var e: Enemy = enemies.get(id)
	if e and e.boss_ai:
		e.boss_ai.show_phase(state)


@rpc("authority", "call_remote", "reliable")
func _wave_event(n: int, started: bool, remaining: int) -> void:
	horde.wave = n
	horde.fighting = started
	horde.to_spawn = remaining
	if started:
		horde.wave_started.emit(n)
	else:
		horde.wave_cleared.emit(n)


func spawn_enemy(e: Enemy) -> void:
	enemy_id += 1
	e.net_id = enemy_id
	_spawn_enemy.rpc_id(other, enemy_id, e.kind, e.global_position, e.nick, e.hp)


@rpc("authority", "call_remote", "reliable")
func _spawn_enemy(id: int, kind: String, pos: Vector3, nick: String, hp: float) -> void:
	var e := horde.spawn_at(kind, pos)
	e.net_id = id
	e.net_pos = pos
	e.nick = nick
	e.hp = hp
	e.max_hp = hp
	enemies[id] = e


@rpc("authority", "call_remote", "reliable")
func enemy_killed(id: int, push: Vector3, verb: String, points: int, score: int) -> void:
	var e: Enemy = enemies.get(id)
	if not e:
		return
	enemies.erase(id)
	horde.alive.erase(e)
	if e == horde.boss:
		horde.boss = null
	horde.score = score
	horde.killed.emit(tr(verb) + " " + (tr(e.nick) if e.boss_ai else e.nick), points)
	main.coins.drop(e.global_position + Vector3.UP * float(e.info.scale), 13 if e.kind == "boss" else 1)
	e.collision_layer = 0
	e.pop(push)


@rpc("authority", "call_remote", "unreliable")
func speech(id: int, text: String, time: float) -> void:
	if enemies.has(id):
		enemies[id].say(text, time)


# 26 enemies x 40 bytes fits in one datagram, even over Tailscale.
func _send_snapshot() -> void:
	snapshot.resize(horde.alive.size() * STRIDE)
	var i := 0
	for e in horde.alive:
		if not is_instance_valid(e) or e.dead:
			continue
		var pos := e.global_position
		var v := e.velocity
		snapshot[i] = e.net_id
		snapshot[i + 1] = pos.x
		snapshot[i + 2] = pos.y
		snapshot[i + 3] = pos.z
		snapshot[i + 4] = v.x
		snapshot[i + 5] = v.y
		snapshot[i + 6] = v.z
		snapshot[i + 7] = e.rotation.y
		snapshot[i + 8] = e.hp
		snapshot[i + 9] = (int(e.is_on_floor()) | int(e.flying) << 1 | int(e.down_t > 0) << 2 | int(e.wind > 0) << 3
			| int(e.player == remote) << 4 | int(e.aiming > 0) << 5 | int(e.fuse > 0) << 6 | int(e.chill > 0) << 7)
		i += STRIDE
	snapshot.resize(i)
	_state.rpc_id(other, snapshot, horde.to_spawn, horde.score, horde.combo, health_rev, main.player.hp, remote.hp)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _state(data: PackedFloat32Array, remaining: int, score: int, combo: float, rev: int, hp: float, guest_hp: float) -> void:
	if not remote or data.size() % STRIDE != 0:
		return
	snapshot_age = 0.0
	horde.to_spawn = remaining
	horde.score = maxi(score, horde.score)
	horde.combo = combo
	# Don't let a late snapshot undo a reliable death or respawn.
	if rev == health_rev:
		main.player.hp = guest_hp
		remote.hp = hp
	for i in range(0, data.size(), STRIDE):
		var e: Enemy = enemies.get(int(data[i]))
		if not e:
			continue
		e.net_pos = Vector3(data[i + 1], data[i + 2], data[i + 3])
		e.velocity = Vector3(data[i + 4], data[i + 5], data[i + 6])
		e.net_yaw = data[i + 7]
		if e.global_position.distance_squared_to(e.net_pos) > 64.0:
			e.global_position = e.net_pos
		if e.hp > data[i + 8]:
			e.flash = 1.0
		e.hp = data[i + 8]
		var flags := int(data[i + 9])
		e.net_floor = bool(flags & 1)
		e.flying = bool(flags & 2)
		e.down_t = float(bool(flags & 4))
		e.wind = float(bool(flags & 8))
		e.avatar.windup = e.wind
		e.player = main.player if flags & 16 else remote
		e.aiming = float(bool(flags & 32))
		if e.beam and not e.aiming:
			e.beam.hide()
		e.fuse = float(bool(flags & 64))
		e.chill = float(bool(flags & 128))


@rpc("authority", "call_remote", "reliable")
func brick(id: int, pos: Vector3, vel: Vector3) -> void:
	if not bricks.has(id):
		bricks[id] = {"mesh": main.fx.brick_mesh()}
	bricks[id].mesh.global_position = pos
	bricks[id].vel = vel


@rpc("authority", "call_remote", "reliable")
func end_brick(id: int) -> void:
	if bricks.has(id):
		bricks[id].mesh.queue_free()
		bricks.erase(id)


@rpc("authority", "call_remote", "reliable")
func prop_hit(index: int, pos: Vector3, push: Vector3) -> void:
	if index >= 0 and index < main.props.bodies.size():
		main.props.bodies[index].poke(push, pos, 1.0)


@rpc("authority", "call_remote", "reliable")
func blast(pos: Vector3, radius: float, power: float, orb_owner: int) -> void:
	if orb_owner >= 0:
		var shooter: Player = main.player if orb_owner == 1 else remote
		for s in main.gun.shots:
			if s.id == "unnamed" and s.heavy and s.shooter == shooter and s.pos.distance_to(pos) < 3.0:
				s.dispose()
				main.gun.shots.erase(s)
				break
		Horde.ShotFX.white_blast(main.fx, pos, radius)
	else:
		main.fx.explosion(pos, radius)
	main.props.blast(pos, radius * 1.4, power)
	horde.boomed.emit()


@rpc("authority", "call_remote", "reliable")
func stomp(pos: Vector3) -> void:
	main.fx.shockwave(pos, 18.0)
	main.fx.dust(pos, 10.0)
	horde.boomed.emit()


@rpc("authority", "call_remote", "reliable")
func crate(pos: Vector3, point: Vector3) -> void:
	main.props.throw(pos, point)
