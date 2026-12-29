extends Area3D

const Look := preload("res://look.gd")
const Player := preload("res://player.gd")
const Enemy := preload("res://enemy.gd")
const INK := Color("29234c")
const PINK := Color("ff427e")
const MINT := Color("3ae9df")
const GOLD := Color("ffb22f")

var kind: String
var solid := StaticBody3D.new()
var trim := Node3D.new()
var rotor: Node3D
var gusts: Array[MeshInstance3D] = []


func _init(id: String, at: Vector3, yaw := 0.0) -> void:
	kind = id
	position = at
	rotation.y = yaw
	collision_layer = 0
	collision_mask = 2 | 4 | 16
	monitorable = false
	add_child(solid)
	add_child(trim)
	match kind:
		"bumper":
			_bumper()
		"fan":
			_fan()
		"gate":
			_gate()
	body_entered.connect(_enter)


func _ready() -> void:
	set_process(kind == "fan")
	set_physics_process(kind == "fan")


static func part(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = Look.flat()
	Look.paint(mi, color, glow)
	parent.add_child(mi)
	return mi


static func bar(parent: Node3D, pos: Vector3, size: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(parent, mesh, pos, color, glow)


static func disc(parent: Node3D, radius: float, height: float, y: float, color: Color, glow := 0.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	mesh.rings = 0
	return part(parent, mesh, Vector3.UP * y, color, glow)


static func star(parent: Node3D, radius: float, y: float) -> MeshInstance3D:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.surface_set_normal(Vector3.UP)
	for i in 10:
		mesh.surface_add_vertex(Vector3.ZERO)
		for j in [i, i + 1]:
			var r := radius if j % 2 == 0 else radius * 0.5
			mesh.surface_add_vertex(Vector3.FORWARD.rotated(Vector3.UP, -j * PI / 5.0) * r)
	mesh.surface_end()
	return part(parent, mesh, Vector3.UP * y, Color("fff078"), 0.8)


func _shape(parent: Node3D, shape: Shape3D, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	parent.add_child(cs)


func _cylinder(parent: Node3D, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	_shape(parent, shape, Vector3.UP * height * 0.5)


func _bumper() -> void:
	_cylinder(solid, 2.5, 2.65)
	# Detect incoming speed just before the solid drum stops the body.
	_cylinder(self, 2.95, 3.05)
	disc(self, 2.55, 0.45, 0.22, INK)
	disc(self, 2.35, 1.8, 1.3, PINK, 0.35)
	disc(trim, 2.49, 0.48, 1.25, GOLD, 1.1)
	disc(trim, 2.6, 0.44, 2.28, PINK, 0.65)
	disc(trim, 2.17, 0.17, 2.56, INK)
	star(trim, 1.82, 2.67)


func _gate() -> void:
	var trigger := BoxShape3D.new()
	trigger.size = Vector3(10, 7.6, 1.6)
	_shape(self, trigger, Vector3.UP * 3.8)
	for s: float in [-1.0, 1.0]:
		var p := Vector3(s * 5.55, 3.8, 0)
		var post := BoxShape3D.new()
		post.size = Vector3(1.1, 7.6, 1.5)
		_shape(solid, post, p)
		bar(self, p, post.size, INK)
		bar(trim, p - Vector3.RIGHT * s * 0.45, Vector3(0.3, 7.6, 1.54), GOLD, 1.0)
		for i in 3:
			bar(self, p + Vector3.UP * (i - 1) * 2.5, Vector3(1.18, 0.75, 1.59), GOLD, 0.4)
	var beam := BoxShape3D.new()
	beam.size = Vector3(12.2, 1.1, 1.5)
	_shape(solid, beam, Vector3.UP * 8.15)
	bar(self, Vector3.UP * 8.15, beam.size, INK)
	bar(trim, Vector3.UP * 7.67, Vector3(10.3, 0.26, 1.55), GOLD, 1.0)
	for i in 7:
		bar(self, Vector3((i - 3) * 1.26, 8.2, 0), Vector3(0.55, 0.65, 1.57), GOLD, 1.2).rotation.z = -0.5


func _fan() -> void:
	_cylinder(solid, 3.6, 0.22)
	_cylinder(self, 4.1, 12.0)
	disc(self, 3.65, 0.2, 0.1, MINT, 0.7)
	disc(self, 3.38, 0.18, 0.12, INK)
	rotor = Node3D.new()
	add_child(rotor)
	for i in 6:
		var yaw := i * TAU / 6
		var p := Vector3(1.94, 0.24, 0).rotated(Vector3.UP, yaw)
		bar(rotor, p, Vector3(2.48, 0.05, 0.8), MINT, 0.45).rotation.y = yaw - 0.25
	disc(self, 0.87, 0.12, 0.28, Color.WHITE)
	for i in 3:
		var hoop := TorusMesh.new()
		hoop.inner_radius = 3.05
		hoop.outer_radius = 3.17
		hoop.rings = 20
		hoop.ring_segments = 5
		var mi := part(self, hoop, Vector3.UP * i * 4, MINT)
		mi.material_override = Look.glow(Color(MINT, 0.55), 1.5)
		gusts.append(mi)


func _process(delta: float) -> void:
	rotor.rotate_y(4.0 * delta)
	for ring in gusts:
		ring.position.y = fmod(ring.position.y + delta * 8.0, 12.0)
		ring.scale = Vector3.ONE * (1.0 - ring.position.y / 30.0)


func _physics_process(delta: float) -> void:
	for body in get_overlapping_bodies():
		if body is Player and not body.dead:
			body.impulse.y += clampf(17.5 - body.velocity.y, 0.0, 92.0 * delta)
		elif body is RigidBody3D and not body.freeze and body.gravity_scale > 0.0:
			body.apply_central_impulse(Vector3.UP * body.mass * clampf(12.0 - body.linear_velocity.y, 0.0, 42.0 * delta))


func _enter(body: Node3D) -> void:
	if body is Player:
		if body.dead:
			return
	elif body is Enemy:
		if body.dead or body.grabbed or body.horde.frozen or body.horde.replica:
			return
	elif not body is RigidBody3D or body.freeze or body.gravity_scale == 0.0:
		return
	var v: Vector3 = body.linear_velocity if body is RigidBody3D else body.velocity
	var out := v
	match kind:
		"bumper":
			var offset := body.global_position - global_position
			var n := Vector3(offset.x, 0, offset.z).normalized()
			if offset.y > 2.5:
				out.y = maxf(26.0, -v.y)
			else:
				out += n * (maxf(31.0, -v.dot(n)) - v.dot(n))
				out.y = maxf(v.y, 11.5 if body is CharacterBody3D else 2.5)
			trim.scale = Vector3(1.22, 0.82, 1.22)
			trim.create_tween().tween_property(trim, "scale", Vector3.ONE, 0.23).set_trans(Tween.TRANS_BACK)
		"gate":
			var axis := -global_basis.z
			if v.dot(axis) < 0:
				axis = -axis
			out += axis * maxf(18.0, 32.0 - v.dot(axis))
			trim.scale.z = 2.2
			trim.create_tween().tween_property(trim, "scale:z", 1.0, 0.25)
		"fan":
			out.y = maxf(v.y, 24.0 if body is Enemy else 6.0)
	if body is Player:
		body.dash_t = 0.0
		body.impulse += Vector3(out.x - v.x, maxf(0.0, out.y - maxf(v.y, 0.0)), out.z - v.z)
		body.fov_kick = maxf(body.fov_kick, 10.0)
		body.stamina = minf(body.STAMINA_MAX, body.stamina + 0.5)
		body.padded.emit("boost" if kind == "gate" else "bounce")
	elif body is Enemy:
		if kind == "gate":
			body.velocity = out
		else:
			body.fling(out)
	else:
		body.apply_central_impulse((out - v) * body.mass)
