extends RefCounted

const Gear := preload("res://gear.gd")
const Look := preload("res://look.gd")
const NAMES := ["MEGA NOOB", "HOT ROD", "AFTERSHOCK", "PHANTOM", "PRISM", "OVERLORD"]
const COLORS := [Color("3672e6"), Color("ff4331"), Color("f49427"), Color("b153ff"), Color("13dfd8"), Color("ff367a")]
const COSTUMES := [
	[], ["cap", "shades", "scarf", "jet"], ["hat", "patch", "chain", "pack"],
	["ears", "mask", "scarf", "blade"], ["", "visor", "tie", "jet"], ["crown", "visor", "chain", "wings"]
]
const MOVES := [[], ["rush"], ["quake", "quake"], ["blink", "rush"], ["laser"], ["rush", "quake", "blink", "laser"]]
const WARNINGS := {"rush": "CHARGE · Sidestep!", "quake": "SHOCKWAVE · Jump!", "blink": "WARP · Leave the circle!", "laser": "LASER · Dodge!"}

var tier: int
var level: int
var body: CharacterBody3D
var horde: Node3D
var markers: Node3D
var state := {"move": "", "time": 2.0, "step": 0, "origin": Vector3.ZERO,
	"points": PackedVector3Array(), "hits": 0}


func _init(enemy: CharacterBody3D, wave: int) -> void:
	body = enemy
	horde = enemy.horde
	tier = mini(5, wave / 10) if wave % 10 == 0 else 0
	level = maxi(0, (wave - 50) / 10) if tier else wave / 10
	var info: Dictionary = body.info.duplicate()
	info.dmg += 2.0 * tier + 3.0 * level
	info.speed += minf(6.0, 0.6 * tier + 0.7 * level)
	if tier:
		info.shirt = COLORS[tier]
		info.skin = COLORS[tier].lightened(0.52)
		info.pants = COLORS[tier].darkened(0.72)
		info.scale = [0, 2.8, 3.7, 2.9, 3.1, 3.55][tier]
		info.hp += tier * 18.0
		info.score += tier * 1000
	body.info = info
	body.nick = NAMES[tier]


func dress() -> void:
	var parts: Array = COSTUMES[tier]
	var gold: Color = Color("ffce32") if tier == 5 else COLORS[tier]
	Gear.new().fit(body.avatar, {"hat": parts[0], "face": parts[1], "neck": parts[2], "back": parts[3],
		"hat_color": gold, "face_color": Color("1e163b"), "neck_color": gold.lightened(0.4), "back_color": gold})


func _ray(a: Vector3, b: Vector3) -> Vector3:
	var hit := body.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
	return hit.get("position", b)


func _warn() -> void:
	var pattern: Array = MOVES[tier]
	var move: String = pattern[state.step % pattern.size()]
	var pos := body.global_position
	var target: Vector3 = body.player.global_position
	var flat := (target - pos) * Vector3(1, 0, 1)
	var dir := flat.normalized() if flat.length() > 0.01 else -body.global_basis.z
	if move == "quake" and flat.length() > 22.0:
		return
	if move == "laser" and not body.sees:
		return
	var points := PackedVector3Array()
	var origin := pos + Vector3.UP * 0.15
	match move:
		"rush":
			origin = pos + Vector3.UP
			var end := _ray(origin, origin + dir * clampf(flat.length() + 6.0, 10.0, 37.0))
			# Stop at the last solid floor, even if the target jumps off the arena.
			for i in range(2, ceili(origin.distance_to(end)), 2):
				var step := origin + dir * i
				if _ray(step + Vector3.UP, step + Vector3.DOWN * 5).y < step.y - 4.9:
					end = step - dir * 2
					break
			points.append(end)
		"quake":
			points.append(origin)
		"blink":
			var dest := target + dir * 2.5
			var floor_at := _ray(dest + Vector3.UP * 3, dest + Vector3.DOWN * 14)
			if floor_at.y < dest.y - 13.9:
				return
			points.append(floor_at + Vector3.UP * 0.1)
		"laser":
			origin = pos + Vector3.UP * body.head_y
			var aim := (target + Vector3.UP - origin).normalized()
			var spread := 1 + mini(3, level)
			for i in range(-spread, spread + 1):
				var angle := i * minf(0.33, 5.0 / maxf(flat.length(), 1.0))
				points.append(_ray(origin, origin + aim.rotated(Vector3.UP, angle) * 145))
	state.step += 1
	state.origin = origin
	state.points = points
	state.time = maxf(0.78, (1.35 if move == "blink" else 1.1) - level * 0.045)
	state.hits = 0
	_phase(move)


func _phase(move: String) -> void:
	state.move = move
	show_phase(state)
	if horde.mate:
		horde.lan.boss_phase.rpc_id(horde.lan.other, body.net_id, state)


func show_phase(data: Dictionary) -> void:
	if horde.replica and data.move == "":
		if state.move == "laser":
			for point: Vector3 in state.points:
				horde.fx.tracer(state.origin, point, true, COLORS[tier], 0.32)
			horde.sniped.emit()
		elif state.move == "blink":
			horde.fx.smoke(body.global_position + Vector3.UP, 8, 0.6)
			horde.fx.shockwave(state.points[0], 7.0)
			horde.blinked.emit()
	state = data
	if markers:
		markers.queue_free()
		markers = null
	var move: String = state.move
	if not WARNINGS.has(move):
		return
	markers = Node3D.new()
	body.add_child(markers)
	markers.top_level = true
	var color := Color("ff3955")
	if move in ["quake", "blink"]:
		var radius := 18.0 if move == "quake" else 7.0
		var ring := MeshInstance3D.new()
		var mesh := TorusMesh.new()
		mesh.inner_radius = radius - 0.22
		mesh.outer_radius = radius
		mesh.ring_segments = 5
		ring.mesh = mesh
		ring.material_override = Look.flat()
		Look.paint(ring, color, 2.5)
		markers.add_child(ring)
		ring.global_position = state.points[0]
		if move == "blink":
			horde.fx.lightning(ring.global_position, COLORS[tier])
	else:
		for end: Vector3 in state.points:
			var line: MeshInstance3D = horde.fx.beam(color, 0.12 if move == "laser" else 0.38)
			line.reparent(markers, false)
			horde.fx.stretch(line, state.origin, end)
	horde.beeped.emit()


func _release() -> void:
	var end: Vector3 = state.points[0]
	match state.move:
		"rush":
			state.time = 0.55
			_phase("charging")
			return
		"quake":
			horde.boss_stomp(body, state.origin)
		"blink":
			horde.fx.smoke(body.global_position + Vector3.UP, 8, 0.6)
			body.global_position = end
			horde.blinked.emit()
			horde.fx.shockwave(end, 7.0)
			for p in [horde.player, horde.mate]:
				if p and not p.dead and p.global_position.distance_to(end) < 7.0:
					p.hurt(body.info.dmg, end.direction_to(p.global_position) * 14.0 + Vector3.UP * 8.0)
		"laser":
			for point: Vector3 in state.points:
				horde.fx.tracer(state.origin, point, true, COLORS[tier], 0.32)
			horde.sniped.emit()
			for p in [horde.player, horde.mate]:
				if not p or p.dead:
					continue
				for point: Vector3 in state.points:
					if horde._seg_dist(state.origin, point, p.global_position + Vector3.UP) < 1.05:
						p.hurt(body.info.dmg, state.origin.direction_to(point) * 10)
						break
	_cooldown()


func _cooldown() -> void:
	var combo: bool = state.step % MOVES[tier].size() != 0
	state.time = maxf(0.25, 0.65 - level * 0.08) if combo else maxf(1.0, 2.8 - level * 0.24)
	_phase("")


func tick(delta: float) -> bool:
	state.time -= delta
	if state.move == "":
		if state.time <= 0.0 and body.is_on_floor() and body.wind <= 0.0 and not body.player.dead:
			state.time = 0.25
			_warn()
		return state.move != ""
	if state.move == "charging":
		var toward: Vector3 = state.points[0] - (body.global_position + Vector3.UP)
		toward.y = 0
		var dir := toward.normalized()
		body.velocity = dir * minf(72.0, toward.length() / delta) + Vector3.DOWN
		body.move_and_slide()
		for i in 2:
			var p: CharacterBody3D = horde.mate if i else horde.player
			if p and not p.dead and (state.hits & (1 << i)) == 0 and p.global_position.distance_to(body.global_position) < 2.5:
				state.hits |= 1 << i
				p.hurt(body.info.dmg, dir * 23 + Vector3.UP * 8)
		if toward.length() < 0.6 or body.is_on_wall() or state.time <= 0:
			body.velocity = Vector3.ZERO
			_cooldown()
	else:
		body.velocity = Vector3.ZERO
		if state.time <= 0:
			_release()
	return true
