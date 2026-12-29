extends RefCounted

const Look := preload("res://look.gd")
const WIDTH := 0.56


static func _ball(radius: float) -> SphereMesh:
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 16
	ball.rings = 8
	return ball


static func _part(parent: Node3D, mesh: Mesh, tint: Color, glow := 2.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.layers = 2
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.material_override = Look.glow(tint, glow)
	parent.add_child(part)
	return part


static func _ring(radius: float) -> TorusMesh:
	var ring := TorusMesh.new()
	ring.outer_radius = radius
	ring.inner_radius = radius * 0.935
	ring.rings = 32
	ring.ring_segments = 5
	return ring


static func _halo(parent: Node3D, radius: float, color: Color) -> void:
	var shell := _part(parent, _ball(radius), color)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color, 0.17)
	shell.material_override = mat


static func _light(parent: Node3D, radius: float, energy: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.omni_range = radius
	light.light_energy = energy
	light.shadow_enabled = false
	parent.add_child(light)
	return light


static func build(fx: Node3D, id: String, heavy: bool, tint: Color) -> Node3D:
	if id == "rail":
		var width := WIDTH * (3.0 if heavy else 1.0)
		var strip := PlaneMesh.new()
		strip.size = Vector2(width, 1.0)
		strip.subdivide_depth = 8
		var beam := _part(fx, strip, tint)
		var laser := ShaderMaterial.new()
		laser.shader = preload("res://laser.gdshader")
		laser.set_shader_parameter("tint", tint)
		beam.material_override = laser
		beam.extra_cull_margin = width
		return beam
	var root := Node3D.new()
	fx.add_child(root)
	match id:
		"needle":
			var shaft := BoxMesh.new()
			shaft.size = Vector3(0.055, 0.055, 0.82)
			_part(root, shaft, tint).position.z = 0.4
			var tip := CylinderMesh.new()
			tip.top_radius = 0.0
			tip.bottom_radius = 0.17 if heavy else 0.095
			tip.height = 0.29
			tip.radial_segments = 5
			_part(root, tip, Color.WHITE).rotation.x = -PI / 2.0
		"skip":
			if heavy:
				_part(root, _ring(0.53), tint)
				_part(root, _ring(0.32), Color.WHITE)
				var vane := BoxMesh.new()
				vane.size = Vector3(1.0, 0.07, 0.09)
				_part(root, vane, tint)
			else:
				_part(root, _ball(0.105), tint)
		"unnamed":
			if heavy:
				_part(root, _ball(0.44), Color.WHITE, 5.0)
				_halo(root, 0.58, Color.WHITE)
				_halo(root, 0.76, Color.WHITE)
				for s in [-1, 1]:
					_part(root, _ring(0.68), Color.WHITE).rotation.z = 0.75 * s
				if not fx.low_fx:
					_light(root, 6, 3.2)
			else:
				_part(root, _ball(0.105), Color.WHITE)
				_halo(root, 0.22, tint)
		"arc":
			_part(root, _ball(0.23), Color.WHITE)
			for i in [-1, 0, 1]:
				_part(root, _ring(0.46), tint).position.y = i * 0.24
			_part(root, _ring(0.65), tint).rotation.x = PI * 0.5
		"rift":
			_part(root, _ball(0.61), Color("09051c"), 0.0)
			_halo(root, 1.25, tint)
			for i in 3:
				_part(root, _ring(0.83 + i * 0.35), tint).rotation.z = 0.28 + i * 0.75
	return root


static func frost(enemy: Node3D, size: float) -> Node3D:
	var root := Node3D.new()
	enemy.add_child(root)
	root.scale = Vector3.ONE * size
	var ice := PrismMesh.new()
	ice.size = Vector3(0.26, 0.6, 0.17)
	for i in 6:
		var shard := _part(root, ice, Color("55e4ff"), 1.4)
		shard.rotation = Vector3(0.32, i * TAU / 6, 0)
		shard.position = Vector3(0, 0.3, 0.44).rotated(Vector3.UP, shard.rotation.y)
		shard.scale.y = 1.0 if i % 2 == 0 else 0.62
	return root


static func wave(fx: Node3D, pos: Vector3, dir: Vector3, tint: Color, radius: float, inward := false) -> void:
	var wave: MeshInstance3D = fx._glow_mesh(_ring(1.0), tint, 2.0)
	wave.global_position = pos
	var edge := Vector3(radius, 0.6, radius)
	wave.scale = edge if inward else Vector3.ONE * 0.2
	var tw := wave.create_tween()
	if dir != Vector3.ZERO:
		wave.quaternion = Quaternion(Vector3.UP, dir.normalized())
		tw.tween_property(wave, "global_position", pos + dir, 0.19)
	tw.parallel().tween_property(wave, "scale", Vector3.ONE * 0.1 if inward else edge, 0.19)
	tw.tween_callback(wave.queue_free)


static func lightning(fx: Node3D, a: Vector3, b: Vector3, color: Color) -> void:
	var start := a
	for i in range(1, 5):
		var end := a.lerp(b, i / 4.0)
		if i < 4:
			end += Vector3(randf_range(-0.5, 0.5), randf_range(-0.45, 0.45), randf_range(-0.5, 0.5))
		fx.tracer(start, end, true, color, 0.075)
		start = end


static func white_blast(fx: Node3D, pos: Vector3, radius: float) -> void:
	var flash: MeshInstance3D = fx._glow_mesh(_ball(1.0), Color.WHITE, 4.0)
	flash.global_position = pos
	flash.scale = Vector3.ONE * 0.44
	var tw := flash.create_tween()
	tw.tween_property(flash, "scale", Vector3.ONE * radius * 0.65, 0.11).set_ease(Tween.EASE_OUT)
	tw.tween_property(flash, "scale", Vector3.ONE * 0.01, 0.22)
	tw.tween_callback(flash.queue_free)
	if not fx.low_fx:
		var light := _light(fx, radius * 3, 14)
		light.global_position = pos
		var fade := light.create_tween()
		fade.tween_property(light, "light_energy", 0.0, 0.36)
		fade.tween_callback(light.queue_free)
	wave(fx, pos, Vector3.ZERO, Color.WHITE, radius)
	fx.burst(pos, Color.WHITE, 44, 24.0, 0.25, 0.63)
	fx.burst(pos, Color.WHITE, 24, 35.0, 0.09, 0.35)
