extends "res://world.gd"

const Gadget := preload("res://gadget.gd")
const INK := Color("242849")
const ICE := Color("daebff")
const CYAN := Color("21ebff")
const AMBER := Color("ff8726")
const LILAC := Color("bc6eff")
const SPAN := 180.0
const FIELD_G := 0.14


static func sky() -> Sky:
	var material := ShaderMaterial.new()
	material.shader = preload("res://orbit_sky.gdshader")
	var skybox := Sky.new()
	skybox.sky_material = material
	return skybox


func build() -> void:
	_surface()
	pillar(0, 0, 9.0, 0.22, INK)
	pillar(0, 0, 8.5, 0.31, ICE)
	var crest := Gadget.star(self, 5.0, 0.33)
	Look.paint(crest, Color("5370bd"))
	hook_anchor(Vector3.UP * 30, Vector3(5, 3, 5), CYAN)
	for d: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		_line(d)
	for s: float in [-1.0, 1.0]:
		_field(Vector3(s * 64, 0, -64))
		for end: float in [-1.0, 1.0]:
			var bay := Vector3(s * 37, 0, end * 18)
			_prop("ball", Vector3(s * 9, 1.3, end * 9))
			_prop("die", bay + Vector3.UP * 1.02)
			_prop("crate", bay + Vector3(s * 3, 0.84, 0))
			_prop("crate", bay + Vector3(s * 3, 2.45, 0))
			pad(bay.x, bay.z + 7 * end, "jump", 35)
			var perch := bay + Vector3.UP * 15
			hook_anchor(perch, Vector3(12, 1.8, 8), ICE)
			Gadget.bar(self, perch - Vector3.UP, Vector3(12, 0.4, 8), CYAN, 1.0)
			coin(perch + Vector3.UP * 2)
			var near := Vector3(s * 18, 0, end * 18)
			var far := Vector3(s * 540, 36, end * 540)
			_tower(far - Vector3.UP * 36, 36, CYAN)
			_portal(near, far)
			_portal(far, near)
	for x in range(-4, 5):
		for z in range(-4, 5):
			if x == 0 or z == 0 or (absi(x) == 3 and absi(z) == 3):
				continue
			var p := Vector3(x, 0, z) * SPAN
			match posmod(x + 2 * z, 4):
				0: _field(p)
				1: _yard(p)
				2: _tower(p, 26 + 6 * absi(x + z), AMBER)
				3: _tube(p)


func ground(x: float, z: float) -> float:
	# Level corridors connect the stations. The ground rises between them and at the rim.
	var r := maxf(absf(x), absf(z))
	var lane := minf(absf(wrapf(x, -90, 90)), absf(wrapf(z, -90, 90)))
	var hills := 25.0 + 13.0 * sin(x * 0.027 + z * 0.014) + 10.0 * cos(z * 0.042)
	return hills * smoothstep(25.0, 76.0, lane) * smoothstep(96.0, 158.0, r) + 80.0 * smoothstep(756.0, 810.0, r)


func _surface() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1620, 1620)
	plane.subdivide_width = 179
	plane.subdivide_depth = 179
	var arrays := plane.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors := PackedColorArray()
	colors.resize(verts.size())
	for i in verts.size():
		var v := verts[i]
		v.y = ground(v.x, v.z)
		verts[i] = v
		colors[i] = Color("8885b3").lerp(Color("f0cadd"), smoothstep(0.0, 44.0, v.y))
		if i >= 181 and i % 181 != 0:
			var n := (v - verts[i - 1]).cross(v - verts[i - 181]).normalized()
			normals[i] = n if n.y > 0 else -n
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_add(mesh, mesh.create_trimesh_shape(), Transform3D.IDENTITY, Color("958bc8"), self)


func _line(d: Vector3) -> void:
	var side := d.cross(Vector3.UP)
	var yaw := atan2(-d.x, -d.z)
	for i in 4:
		var a := d * (SPAN * i)
		var b := a + d * SPAN
		var middle := (a + b) * 0.5
		Gadget.bar(self, middle + Vector3.UP * 0.015, Vector3(12, 0.025, SPAN - 18), INK).rotation.y = yaw
		for sign_x: float in [-1.0, 1.0]:
			Gadget.bar(self, middle + side * sign_x * 5.6 + Vector3.UP * 0.04, Vector3(0.4, 0.02, SPAN - 18), ICE, 0.3).rotation.y = yaw
			var post := a + d * 56 + side * sign_x * 10
			box(post + Vector3.UP * 5, Vector3(2, 10, 4), INK, Vector3(0, yaw, 0))
			Gadget.bar(self, post + Vector3.UP * 8, Vector3(2.2, 1.2, 4.2), AMBER, 1.0).rotation.y = yaw
		hook_anchor(a + d * 56 + Vector3.UP * 11, Vector3(24, 2, 6), ICE, Vector3(0, yaw, 0))
		_ring(middle.x, middle.z, d)
		_launcher(a + d * 24, b, d)
		_launcher(b - d * 24 + side * 14, a + side * 14, -d)
		coin_arc(a + d * 22 + Vector3.UP, b + Vector3.UP, 38.25, 13)
		hook_anchor(middle + Vector3.UP * 51, Vector3(6, 4, 6), AMBER)
		_hoop(b + Vector3.UP * 0.12, 8.0, 0.52, AMBER)
		_prop("ball", b - side * 9 + Vector3.UP * 1.3)
		_prop("crate", b - side * 13 + Vector3.UP * 0.85)
		pad(b.x - side.x * 17, b.z - side.z * 17, "jump", 42)


func _hoop(pos: Vector3, radius: float, thickness: float, tint: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - thickness
	mesh.outer_radius = radius + thickness
	mesh.rings = 36
	mesh.ring_segments = 6
	return Gadget.part(self, mesh, pos, tint, 0.8)


func _trigger(at: Vector3, shape: Shape3D) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2 | 4 | 16
	area.monitorable = false
	area.position = at
	var hit := CollisionShape3D.new()
	hit.shape = shape
	area.add_child(hit)
	add_child(area)
	return area


func _free_body(body: Node3D) -> bool:
	if body == player:
		return not player.dead
	if body is Gadget.Enemy:
		return not body.dead and not body.grabbed and not body.horde.frozen
	return body is RigidBody3D and not body.freeze and body.gravity_scale > 0.0


func _portal(at: Vector3, destination: Vector3) -> void:
	var center := at + Vector3.UP * 5.0
	_hoop(center, 5.9, 0.75, INK).rotation.x = PI * 0.5
	_hoop(center, 5.25, 0.28, CYAN).rotation.x = PI * 0.5
	for s: float in [-1.0, 1.0]:
		var p := at + Vector3(s * 6.3, 4, 0)
		box(p, Vector3(1.7, 8, 3), ICE)
		Gadget.bar(self, p, Vector3(1.85, 1.5, 3.14), INK)
		Gadget.bar(self, p, Vector3(1.91, 0.45, 3.2), CYAN, 1.4)
	var face := QuadMesh.new()
	face.size = Vector2(10.6, 10.6)
	var mi := Gadget.part(self, face, center, CYAN)
	var material := ShaderMaterial.new()
	material.shader = preload("res://orbit_portal.gdshader")
	mi.material_override = material
	var trigger := BoxShape3D.new()
	trigger.size = Vector3(8.6, 9.5, 1.2)
	_trigger(center, trigger).body_entered.connect(_warp.bind(at, destination))


func _warp(body: Node3D, at: Vector3, destination: Vector3) -> void:
	if not _free_body(body):
		return
	var velocity: Vector3 = body.linear_velocity if body is RigidBody3D else body.velocity
	var offset := body.global_position - at
	# Exit beyond the paired trigger, on the side the traveller was moving toward.
	offset.z = 5.0 if velocity.z > 0 else -5.0
	if body == player:
		player.unhook(-1)
		player.gorilla_grip = false
	body.global_position = destination + offset
	body.reset_physics_interpolation()
	if body == player:
		player.padded.emit("bounce")


func _launcher(at: Vector3, destination: Vector3, d: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(8, 1.6, 4)
	var pad_area := _trigger(at + Vector3.UP * 0.8, shape)
	pad_area.rotation.y = atan2(-d.x, -d.z)
	pad_area.body_entered.connect(_launch.bind(destination))
	Gadget.bar(pad_area, Vector3(0, -0.75, 0), Vector3(9, 0.08, 10), AMBER, 0.35)
	for s: float in [-1.0, 1.0]:
		Gadget.bar(pad_area, Vector3(s * 4.3, -0.28, 0), Vector3(0.48, 1.08, 10), INK)
		Gadget.bar(pad_area, Vector3(s * 4.3, 0.3, 0), Vector3(0.32, 0.12, 9.6), AMBER, 1.2)
		for i in 3:
			Gadget.bar(pad_area, Vector3(s * 1.5, -0.68, (i - 1) * 2.8), Vector3(3.8, 0.06, 0.78), WHITE, 0.55).rotation.y = -s * 0.54


func _launch(body: Node3D, destination: Vector3) -> void:
	if not _free_body(body):
		return
	var scale_g: float = player.grav if body == player else 1.0
	var time := 3.0 / sqrt(scale_g)
	var gravity := Gadget.Player.GRAVITY * scale_g
	if body is RigidBody3D:
		gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity")) * body.gravity_scale
	var path := destination - body.global_position
	path.y = 0
	var launch := path / time + Vector3.UP * (0.5 * gravity * time)
	if body == player:
		player.unhook(-1)
		player.dash_t = 0.0
		player.velocity = Vector3.ZERO
		player.impulse = launch
		player.padded.emit("boost")
	elif body is RigidBody3D:
		body.linear_velocity = launch
	else:
		body.fling(launch)


func _field(p: Vector3) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = 22
	shape.height = 44
	var zone := _trigger(p + Vector3.UP * 22, shape)
	zone.gravity_space_override = Area3D.SPACE_OVERRIDE_REPLACE
	zone.gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity")) * FIELD_G
	zone.body_entered.connect(_gravity.bind(FIELD_G))
	zone.body_exited.connect(_gravity.bind(1.0))
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 22
	cylinder.bottom_radius = 22
	cylinder.height = 44
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	var veil := Gadget.part(zone, cylinder, Vector3.ZERO, LILAC)
	veil.material_override = Look.glow(Color(LILAC, 0.12), 0.7)
	for h: float in [0.25, 11.0, 27.0, 44.0]:
		_hoop(p + Vector3.UP * h, 22, 0.25, LILAC)
	for i in 5:
		var a := TAU * i / 5.0
		var spot := p + Vector3(sin(a) * 11, 6 + 6 * i, cos(a) * 11)
		hook_anchor(spot, Vector3(8, 1.4, 8), LILAC, Vector3(0, a, 0))
		coin(spot + Vector3.UP * 1.8)
	_prop("ball", p + Vector3(6, 1.25, 0))
	_prop("die", p + Vector3(-6, 1.1, 0))
	pad(p.x, p.z, "jump", 18)


func _gravity(body: Node3D, factor: float) -> void:
	if body == player:
		player.field_gravity = factor


func _tower(p: Vector3, h: float, tint: Color) -> void:
	pillar(p.x, p.z, 7, h - 2, INK)
	pillar(p.x, p.z, 17, 2, ICE, h - 2)
	_hoop(p + Vector3.UP * (h - 1), 17, 0.5, tint)
	for i in 5:
		var a := TAU * i / 5.0
		var point := p + Vector3(sin(a) * 15, (i + 1) * (h - 5) / 5, cos(a) * 15)
		hook_anchor(point, Vector3(12, 1.8, 8), tint, Vector3(0, a, 0))
		coin(point + Vector3.UP * 2.0)
	pad(p.x + 21, p.z, "jump", sqrt(68.0 * (h + 6)))
	hook_anchor(p + Vector3.UP * (h + 16), Vector3(6, 4, 6), tint)
	coin(p + Vector3(10, h + 1, 0))


func _yard(p: Vector3) -> void:
	# A bowling lane for the gravity gun, with a second route along the walls.
	for s: float in [-1.0, 1.0]:
		box(p + Vector3(s * 12, 5, 0), Vector3(2, 10, 52), ICE)
		Gadget.bar(self, p + Vector3(s * 12, 10.2, 0), Vector3(2, 0.4, 52), AMBER, 0.65)
		coin_line(p + Vector3(s * 12, 11, -22), p + Vector3(s * 12, 11, 22), 6)
		_prop("bigball", p + Vector3(s * 3, 1.5, 23))
	add_child(Gadget.new("gate", p + Vector3.BACK * 12))
	for row in 4:
		for k in row + 1:
			_prop("pin", p + Vector3((k - row * 0.5) * 2, 1.25, -14 - row * 2))


func _tube(p: Vector3) -> void:
	for s: float in [-1.0, 1.0]:
		add_child(Gadget.new("gate", p + Vector3(s * 14, 0, 0), PI * 0.5))
		kicker(p.x + s * 32, p.z, 13, 61, 15, -s * PI * 0.5, AMBER)
		hook_anchor(p + Vector3(s * 60, 25, 0), Vector3(6, 4, 6), CYAN)
		coin_arc(p + Vector3(s * 43, 9, 0), p + Vector3(s * 69, 6, 0), 9, 7)
		_prop("puck", p + Vector3(0, 0.5, s * 3))
	_ring(p.x, p.z, Vector3.RIGHT)
