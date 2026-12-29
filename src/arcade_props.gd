extends "res://props.gd"

const Gadget := preload("res://gadget.gd")
const FACES := [[4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]]
static var dots: MultiMesh


func spawn(spots: Array) -> void:
	super.spawn(spots)
	for spot in spots:
		match spot.kind:
			"die":
				_die(spot.pos, spot.yaw)
			"puck":
				_puck(spot.pos)


func _die(pos: Vector3, yaw: float) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 2.0
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	var die := _body("die", mesh, shape, pos, Color("fff4df"), 4.5, 0.46, Look.flat())
	die.rotation.y = yaw
	die.home = die.global_transform
	if dots == null:
		dots = MultiMesh.new()
		var pip := CylinderMesh.new()
		pip.top_radius = 0.16
		pip.bottom_radius = 0.16
		pip.height = 0.03
		pip.radial_segments = 10
		pip.rings = 0
		dots.mesh = pip
		dots.transform_format = MultiMesh.TRANSFORM_3D
		dots.instance_count = 21
		var index := 0
		var normals := [Vector3.UP, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.DOWN]
		for i in 6:
			var n: Vector3 = normals[i]
			var face := Basis.looking_at(-n, Vector3.UP if n.y == 0 else Vector3.BACK)
			for cell: int in FACES[i]:
				var p := Vector3(cell % 3 - 1, floorf(cell / 3.0) - 1, 0) * 0.53
				dots.set_instance_transform(index, Transform3D(face * Basis(Vector3.RIGHT, PI / 2), n + face * p))
				index += 1
	var marks := MultiMeshInstance3D.new()
	marks.multimesh = dots
	marks.material_override = Look.flat()
	Look.paint(marks, Gadget.INK)
	die.add_child(marks)


func _puck(pos: Vector3) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.35
	mesh.bottom_radius = 1.35
	mesh.height = 0.94
	mesh.radial_segments = 20
	var shape := CylinderShape3D.new()
	shape.radius = mesh.top_radius
	shape.height = mesh.height
	var puck := _body("puck", mesh, shape, pos, Gadget.INK, 8.0, 0.72, Look.flat())
	puck.axis_lock_angular_x = true
	puck.axis_lock_angular_z = true
	puck.physics_material_override.friction = 0.035
	puck.continuous_cd = true
	Gadget.disc(puck, 1.37, 0.28, 0, Gadget.MINT, 0.9)
	Gadget.disc(puck, 1.12, 0.04, 0.47, Gadget.PINK, 0.32)
	Gadget.star(puck, 0.9, 0.51)
