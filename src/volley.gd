extends RefCounted

const FX := preload("res://shot_fx.gd")
const SOLID := 1 | 16
const TARGETS := SOLID | 2
const BEAM_TIME := 4.0
const TURN_RATE := deg_to_rad(100.0)
const STATE := ["id", "heavy", "tint", "pos", "dir", "age", "ticks", "returning", "special", "left_shooter"]

var gun: Node3D
var shooter: CharacterBody3D
var horde: Node3D
var fx: Node3D
var space: PhysicsDirectSpaceState3D
var ray := PhysicsRayQueryParameters3D.new()
var sphere: PhysicsShapeQueryParameters3D
var mesh: Node3D
var id: String
var heavy: bool
var tint: Color
var pos: Vector3
var dir: Vector3
var age := 0.0
var ticks := 0
var returning := false
var left_shooter := false
var special := ""
var target: CharacterBody3D
var steering_left := deg_to_rad(25.0)
var pierced: Array[RID] = []
var victims := []


func _init(owner: Node3D, actor: CharacterBody3D, weapon: String, alt: bool, color: Color) -> void:
	gun = owner
	shooter = actor
	horde = gun.horde
	fx = gun.fx
	space = shooter.get_world_3d().direct_space_state
	id = weapon
	heavy = alt
	tint = color


func show() -> void:
	mesh = FX.build(fx, id, heavy, tint)
	mesh.global_position = pos
	if heavy and id in ["skip", "unnamed"]:
		sphere = PhysicsShapeQueryParameters3D.new()
		sphere.shape = SphereShape3D.new()
		sphere.shape.radius = 0.44
		sphere.collision_mask = TARGETS
	if id == "needle":
		mesh.global_basis = fx._look_basis(dir)
	if id == "unnamed" and heavy:
		mesh.scale = Vector3.ONE * clampf(age / 0.35, 0.01, 1.0)


func dispose() -> void:
	if is_instance_valid(mesh):
		mesh.queue_free()


func _ray(a: Vector3, b: Vector3, mask: int) -> Dictionary:
	ray.from = a
	ray.to = b
	ray.collision_mask = mask
	ray.hit_from_inside = true
	return space.intersect_ray(ray)


func _clear(a: Vector3, b: Vector3) -> bool:
	return a.distance_squared_to(b) < 0.001 or _ray(a, b, SOLID).is_empty()


func _center(enemy: CharacterBody3D) -> Vector3:
	return enemy.global_position + Vector3.UP * float(enemy.info.scale)


func _near(center: Vector3, radius: float, cone := false) -> Dictionary:
	var targets := {}
	for enemy in horde.alive:
		if not is_instance_valid(enemy) or enemy.dead:
			continue
		var point := _center(enemy)
		var delta := point - center
		if delta.length_squared() > radius * radius or (cone and dir.dot(delta.normalized()) < 0.78):
			continue
		if _clear(center, point):
			targets[enemy] = point
	return targets


func _hit(enemy: CharacterBody3D, damage: float, push: Vector3, head := false) -> void:
	if heavy:
		damage *= float(gun.PELLETS) / gun.BASE_PELLETS
		if special == "slug":
			damage *= 1.5
	victims.append(enemy)
	gun.strike(shooter, enemy, damage * (2.0 if head else 1.0), push, head, heavy)


func _ammo(at: Vector3) -> void:
	if id == "needle" and ticks > 0:
		return
	if not heavy and shooter == gun.player and gun.perks and (special != "" or gun.perks.chain):
		gun.perks.after_shot(special, at, victims, gun.muzzle())
	victims.clear()
	special = ""


func launch(origin: Vector3, forward: Vector3, muzzle: Vector3, ammo: String) -> void:
	pos = origin
	dir = forward
	special = ammo
	match id:
		"needle", "skip", "unnamed":
			show()
			if id == "unnamed" and not heavy:
				_lock()
			return
		"rail":
			if not mesh:
				show()
			age = 0.0
			_beam(muzzle, true)
			return
		"bass":
			_sound(muzzle)
			_ammo(pos + dir * 5.0)
			return
	var end := pos + dir * (28.0 if heavy and id in ["arc", "rift"] else 400.0)
	var contact := _ray(pos, end, TARGETS)
	pos = contact.get("position", end)
	var enemy: CharacterBody3D
	if contact:
		if contact.collider.has_method("hit"):
			enemy = contact.collider
		else:
			gun.hit_prop(contact.collider, pos, dir * 3.0)
			pos += contact.normal * 0.05
	if id == "arc":
		FX.lightning(fx, muzzle, pos, tint)
	else:
		fx.tracer(muzzle, pos, heavy, tint, 0.11 if heavy else 0.05)
	if heavy and id in ["arc", "rift"]:
		show()
		_field()
		return
	match id:
		"rime":
			_frost(enemy)
		"arc":
			if enemy:
				_chain(enemy)
		"rift":
			FX.wave(fx, pos, Vector3.ZERO, tint, 5.5, true)
			var group := _near(pos, 5.5)
			for foe in group:
				fx.tracer(group[foe], pos, false, tint, 0.06)
				_hit(foe, 3.3, ((pos - group[foe]) * 3.5).limit_length(15) + Vector3.UP * 2)
	_ammo(pos)


func _sound(muzzle: Vector3) -> void:
	var radius := 12.0 if heavy else 10.0
	FX.wave(fx, pos if heavy else muzzle, Vector3.ZERO if heavy else dir * radius, tint, radius if heavy else 6.0)
	fx.burst(muzzle, tint, 12, 9.0, 0.13, 0.2)
	var group := _near(pos, radius, not heavy)
	for foe in group:
		var away := pos.direction_to(group[foe])
		_hit(foe, 8.0 if heavy else 3.75, away * (33.0 if heavy else 13.0) + Vector3.UP * (9.0 if heavy else 3.0))
	if heavy and not horde.replica:
		for o in horde.orbs:
			var point: Vector3 = o.mesh.global_position
			if not o.get("parried", false) and pos.distance_to(point) <= radius and _clear(pos, point):
				gun.return_brick(o, shooter, pos.direction_to(point))


func _frost(enemy: CharacterBody3D) -> void:
	if heavy:
		FX.wave(fx, pos, Vector3.ZERO, tint, 5.5)
		fx.burst(pos, tint, 32, 13.0, 0.2, 0.35)
	var group := _near(pos, 5.5) if heavy else {}
	if enemy:
		group[enemy] = _center(enemy)
	for foe in group:
		var shatter: bool = heavy and foe.chill > 0
		fx.burst(group[foe], Color.WHITE if shatter else tint, 18 if heavy else 6, 9.0, 0.18, 0.3)
		if not horde.replica:
			foe.chill = 0.0 if shatter else 2.0
			if not foe.info.get("heavy", false):
				foe.velocity *= 0.25
				foe.stun = maxf(foe.stun, 1.3 if heavy and not shatter else 0.25)
		_hit(foe, (8.0 if shatter else 5.0) if heavy else 1.4, pos.direction_to(group[foe]) * 6 if shatter else Vector3.ZERO)


func _chain(first: CharacterBody3D) -> void:
	var at := _center(first)
	_hit(first, 2.75, dir * 1.5)
	for i in 2:
		var best: CharacterBody3D
		var distance := INF
		var group := _near(at, 12.0)
		for foe in group:
			var d := at.distance_squared_to(group[foe])
			if foe not in victims and d < distance:
				distance = d
				best = foe
		if not best:
			break
		FX.lightning(fx, at, group[best], tint)
		at = group[best]
		_hit(best, 1.65, Vector3.ZERO)


func _field() -> void:
	var group := _near(pos, 9.0)
	var burst := id == "rift" and ticks == 6
	if id == "arc" or burst:
		FX.wave(fx, pos, Vector3.ZERO, tint, 9.0)
	for foe in group:
		var point: Vector3 = group[foe]
		if id == "arc":
			FX.lightning(fx, pos, point, tint)
			_hit(foe, 2.0, Vector3.ZERO)
		elif burst:
			_hit(foe, 8.0, pos.direction_to(point) * 12.0 + Vector3.UP * 28.0)
		else:
			fx.tracer(point, pos, false, tint, 0.055)
			if not horde.replica and not foe.info.get("heavy", false):
				foe.velocity = ((pos - point) * 4.0).limit_length(20.0) + Vector3.UP * 4.0
				foe.stun = maxf(foe.stun, 0.28)
	ticks += 1


func _beam(muzzle: Vector3, pulse: bool) -> void:
	var end := pos + dir * 400.0
	var contact := _ray(pos, end, SOLID)
	end = contact.get("position", end)
	fx.stretch(mesh, muzzle, end)
	if not pulse:
		return
	if contact:
		gun.hit_prop(contact.collider, end, Vector3.ZERO)
		fx.burst(end, tint, 4, 5.0, 0.08, 0.2)
	# Measure the same swept width we draw against each enemy's vertical capsule.
	var radius: float = mesh.mesh.size.x * 0.5
	var damage := 1.02
	if heavy:
		damage = 0.95 * shooter.reload_mul + 0.5
	var contacts := []
	for foe in horde.alive:
		if not is_instance_valid(foe) or foe.dead:
			continue
		var up := Vector3.UP * float(foe.info.scale)
		var pair := Geometry3D.get_closest_points_between_segments(pos, end,
			foe.global_position + up * 0.45, foe.global_position + up * 1.45)
		if pair[0].distance_to(pair[1]) <= 0.45 * up.y + radius and _clear(pair[0], pair[1]):
			contacts.append({"foe": foe, "point": pair[0], "depth": pos.distance_squared_to(pair[0])})
	contacts.sort_custom(func(a, b): return a.depth < b.depth)
	for hit in contacts:
		_hit(hit.foe, damage, Vector3.ZERO)
		fx.burst(hit.point, tint, 4, 4.0, 0.07, 0.18)
		damage *= 0.5
	_ammo(end)
	ticks += 1


func _lock() -> void:
	var score := INF
	var min_dot := cos(steering_left)
	target = null
	for enemy in horde.alive:
		if not is_instance_valid(enemy) or enemy.dead:
			continue
		var point := _center(enemy)
		var offset := point - pos
		var alignment := dir.dot(offset.normalized())
		if alignment < min_dot or offset.length_squared() > 80.0 * 80.0:
			continue
		var cost := offset.length() + (1.0 - alignment) * 85.0
		if cost < score and _clear(pos, point):
			score = cost
			target = enemy


func _seek(delta: float) -> void:
	# A round shares one turn budget across the entire flight, including retargets.
	if steering_left <= 0.0:
		return
	if age >= ticks * 0.1:
		if not is_instance_valid(target) or target.dead or not _clear(pos, _center(target)):
			_lock()
		ticks += 1
	if is_instance_valid(target) and not target.dead:
		var aim := pos.direction_to(_center(target))
		var angle := dir.angle_to(aim)
		if angle >= PI * 0.5:
			target = null
		elif angle > 0.00001:
			var turn := minf(steering_left, minf(angle, TURN_RATE * delta))
			dir = dir.slerp(aim, turn / angle).normalized()
			steering_left -= turn


func _sweep(to: Vector3) -> Dictionary:
	if not sphere:
		ray.exclude = pierced
		return _ray(pos, to, TARGETS)
	# cast_motion ignores shapes that the sphere already touches (e.g. at spawn).
	sphere.exclude = pierced
	sphere.transform = Transform3D(Basis.IDENTITY, pos)
	sphere.motion = Vector3.ZERO
	var overlap := space.intersect_shape(sphere, 1)
	var at := pos
	if overlap.is_empty():
		sphere.motion = to - pos
		var travel := space.cast_motion(sphere)
		if travel[0] >= 1.0:
			return {}
		at = pos.lerp(to, travel[0])
		sphere.transform = Transform3D(Basis.IDENTITY, pos.lerp(to, travel[1]) + dir * 0.001)
		sphere.motion = Vector3.ZERO
		overlap = space.intersect_shape(sphere, 1)
		if overlap.is_empty():
			return {"position": at, "collider": null}
	var result := overlap[0]
	result.position = at
	return result


func _turn() -> void:
	returning = true
	pierced.clear()
	fx.burst(pos, tint, 8, 6.0, 0.08, 0.26)


func _impact(contact: Dictionary) -> bool:
	var obj: Object = contact.collider
	if id == "unnamed" and heavy:
		if not horde.replica:
			# Triple the volume of a barrel blast, not its radius.
			horde.explode(pos, 8.0 * pow(3.0, 1.0 / 3.0), 3.0, 0.0, shooter)
		return false
	fx.burst(pos, tint, 8, 7.0, 0.1, 0.25)
	if obj and obj.has_method("hit"):
		if id == "needle":
			var head: bool = not heavy and pos.y > obj.global_position.y + obj.head_y
			var pull := pos.direction_to(shooter.head.global_position) * 27.0 + Vector3.UP * 4
			_hit(obj, 7.5 if heavy else 2.45, pull if heavy else dir * 1.6, head)
			if heavy:
				fx.tracer(shooter.head.global_position, pos, true, tint, 0.095)
			else:
				_ammo(pos)
				pierced.append(contact.rid)
				ticks += 1
				if ticks < 3:
					return true
		elif id == "skip":
			_hit(obj, 4.5 if heavy else 2.8, dir * 2.0)
			if heavy:
				pierced.append(contact.rid)
				return true
		else:
			_hit(obj, 1.89 * 1.09, dir * 1.2)
	elif id == "skip" and heavy:
		if not returning:
			_turn()
			return true
	elif id == "skip" and not obj.has_method("poke") and ticks < 3 and not contact.normal.is_zero_approx():
		dir = dir.bounce(contact.normal)
		pos += contact.normal * 0.02
		ticks += 1
		return true
	elif obj:
		gun.hit_prop(obj, pos, dir * 4.0)
	_ammo(pos)
	return false


func _touches_player(p: CharacterBody3D) -> bool:
	var foot := p.global_position + Vector3.UP * 0.4
	var top := p.global_position + Vector3.UP * (float(p.capsule.height) - 0.4)
	return not p.dead and horde._seg_dist(foot, top, pos) <= 0.44 + 0.4


func _fly(delta: float) -> bool:
	var speed := 88.0
	match id:
		"skip":
			speed = 42.0 if heavy else 70.0
			if heavy:
				if not returning and age >= 0.6:
					_turn()
				if returning:
					var home: Vector3 = shooter.head.global_position
					if pos.distance_to(home) < 0.8:
						return false
					dir = pos.direction_to(home)
					speed = 58.0
				mesh.rotate_y(delta * 23.0)
		"unnamed":
			speed = 4.0 if heavy else 40.0
			if heavy:
				mesh.rotate_y(delta * 2.2)
				mesh.scale = Vector3.ONE * minf(age / 0.35, 1.0)
				if not _touches_player(shooter):
					left_shooter = true
				elif left_shooter:
					return _impact({"collider": null})
				if horde.mate and _touches_player(horde.mate if shooter == gun.player else gun.player):
					return _impact({"collider": null})
				for o in horde.orbs:
					if o.mesh.global_position.distance_squared_to(pos) < 0.8 * 0.8:
						return _impact({"collider": null})
			else:
				_seek(delta)
	var end := pos + dir * speed * delta
	var contact := _sweep(end)
	var start := pos
	pos = contact.get("position", end)
	mesh.global_position = pos
	if not heavy and id != "needle" and int(age * 32) != int((age - delta) * 32):
		fx.tracer(start - dir * 0.8, pos, false, tint, 0.07)
	if contact:
		return _impact(contact)
	return age < (16.0 if id == "unnamed" and heavy else 3.0)


func step(delta: float) -> bool:
	if not is_instance_valid(shooter):
		return false
	age += delta
	match id:
		"rail":
			if shooter.dead or age >= (BEAM_TIME - 0.00001 if heavy else 0.25):
				return false
			var muzzle: Vector3
			if shooter == gun.player:
				pos = gun._origin()
				dir = gun._fwd()
				muzzle = gun.muzzle()
				gun.aim_t = 0.0
			else:
				muzzle = horde.lan.remote_gun.get_node("muzzle").global_position
			_beam(muzzle, heavy and age >= ticks * 0.1)
		"arc", "rift":
			mesh.rotate_y(delta * 5.0)
			if id == "arc":
				if age >= 2.0:
					return false
				if ticks < 4 and age >= ticks * 0.5:
					_field()
			elif age >= ticks * 0.25:
				_field()
				return ticks <= 6
		_:
			return _fly(delta)
	return true
