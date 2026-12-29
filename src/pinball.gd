extends "res://world.gd"

const Gadget := preload("res://gadget.gd")
const INK := Gadget.INK
const PINK := Gadget.PINK
const MINT := Gadget.MINT
const GOLD := Gadget.GOLD
const VIOLET := Color("7546ca")
const TRACK := Color("3b6096")


static func sky() -> Sky:
	var material := ShaderMaterial.new()
	material.shader = preload("res://pinball_sky.gdshader")
	var skybox := Sky.new()
	skybox.sky_material = material
	return skybox


func build() -> void:
	block(0, 0, Vector3(200, 3, 200), Color("555084"), 0, -3)
	Gadget.bar(self, Vector3.ZERO, Vector3(14, 0.03, 198), TRACK)
	Gadget.bar(self, Vector3.ZERO, Vector3(198, 0.02, 12), Color("32658f"))
	pillar(0, 0, 6.1, 0.23, PINK, 0, 0.6)
	pillar(0, 0, 5.7, 0.38, INK)
	Look.paint(Gadget.star(self, 4.8, 0.4), Color("866bc8"))
	hook_anchor(Vector3.UP * 30, Vector3(5, 3, 5), YELLOW)
	coin(Vector3.UP * 32.8)
	for s: float in [-1.0, 1.0]:
		_launch_lane(s)
		_skyway(s)
		for end: float in [-1.0, 1.0]:
			_corner(s, end)


func _hoop(pos: Vector3, dir: Vector3) -> void:
	_ring(pos.x, pos.z, dir)
	var ring: Dictionary = rings.back()
	ring.pos = pos
	ring.mi.position = pos


func _target(pos: Vector3, color: Color) -> void:
	var cube := hook_anchor(pos, Vector3.ONE * 4.4, color)
	for side: float in [-1.0, 1.0]:
		var badge := Gadget.star(cube, 1.75, 0)
		badge.position.z = side * 2.23
		badge.rotation.x = side * PI * 0.5


func _launch_lane(s: float) -> void:
	var f := Vector3.BACK * s
	var yaw := PI if s > 0 else 0.0
	block(0, s * 99, Vector3(200, 1.35, 2), INK)
	Gadget.bar(self, Vector3(0, 1.4, s * 99), Vector3(200, 0.18, 2), PINK, 0.85)
	add_child(Gadget.new("gate", f * 14, yaw))
	kicker(0, s * 23, 12, 38, 11, yaw, PINK)
	for side: float in [-1.0, 1.0]:
		Gadget.bar(self, Vector3(side * 6.7, 0.02, s * 52), Vector3(0.42, 0.04, 90), GOLD, 0.6)
		for i in 3:
			var p := Vector3(side * 0.99, 0.03, s * (16 + 2.4 * i))
			Gadget.bar(self, p, Vector3(2.65, 0.04, 0.48), WHITE, 0.6).rotation.y = side * s * 0.61
	_hoop(f * 48 + Vector3.UP * 7.5, f)
	coin_arc(f * 29 + Vector3.UP * 3.5, f * 78 + Vector3.UP * 3, 6.1, 10)
	add_child(Gadget.new("bumper", f * 86))
	hook_anchor(f * 85 + Vector3.UP * 19, Vector3(15, 2, 3), MINT)
	for side: float in [-1.0, 1.0]:
		_prop("puck", Vector3(side * 3.8, 0.47, s * 9))
		_prop("die", Vector3(side * 8.5, 1, s * 8.5), 0.38 * s * side)
		add_child(Gadget.new("bumper", Vector3(side * 11, 0, s * 17)))
		_target(Vector3(side * 15, 14, s * 22), MINT)
		_target(Vector3(side * 12, 24, s * 51), PINK)
		coin(Vector3(side * 12, 27.5, s * 51))


func _skyway(s: float) -> void:
	# A sideways run over the fan clears the lower court and lands on the bridge.
	var f := Vector3.RIGHT * s
	add_child(Gadget.new("fan", f * 17))
	_hoop(f * 32 + Vector3.UP * 14.5, f)
	coin_line(f * 16 + Vector3.UP * 4, f * 21 + Vector3.UP * 11, 3)
	coin_arc(f * 23 + Vector3.UP * 13, f * 39 + Vector3.UP * 10, 2.8, 5)
	var x := 40 * s
	block(x, 0, Vector3(12, 1.2, 48), VIOLET, 0, 6.8)
	for edge: float in [-1.0, 1.0]:
		Gadget.bar(self, Vector3(x + edge * 5.82, 8, 0), Vector3(0.39, 0.12, 48), MINT, 0.85)
		ramp(x, edge * 36, 24, 8, 12, PI if edge < 0 else 0, TRACK)
		coin_line(Vector3(x, 9.2, edge * 7), Vector3(x, 9.2, edge * 22), 4)
		_target(Vector3(x, 22, edge * 21), VIOLET)
	# Straight shot under the bridge, with a bank of targets for the puck.
	_prop("puck", Vector3(s * 35, 0.47, 0))
	for row in 3:
		for j in row + 1:
			_prop("pin", Vector3(s * (48 + row * 1.7), 1.2, (j - 0.5 * row) * 1.6))
	add_child(Gadget.new("bumper", f * 60))
	add_child(Gadget.new("gate", f * 78))
	block(s * 99, 0, Vector3(2, 1.35, 196), INK)
	Gadget.bar(self, Vector3(s * 99, 1.4, 0), Vector3(2, 0.18, 196), MINT, 0.85)
	for edge: float in [-1.0, 1.0]:
		Gadget.bar(self, Vector3(s * 78 + edge * 6, 0.015, 0), Vector3(0.5, 0.03, 162), MINT, 0.45)


func _corner(s: float, end: float) -> void:
	# Slanted, rounded flippers double as wall-run lanes.
	var p := Vector3(s * 29, 0, end * 63)
	var yaw := -s * end * 0.48
	var axis := Vector3.RIGHT.rotated(Vector3.UP, yaw)
	block(p.x, p.z, Vector3(28, 4.6, 5), VIOLET, yaw)
	Gadget.bar(self, p + Vector3.UP * 4.6, Vector3(28, 0.14, 5.05), PINK, 0.42).rotation.y = yaw
	for offset: float in [-14, 14]:
		var q := p + axis * offset
		pillar(q.x, q.z, 2.6, 4.8, PINK)
		pillar(q.x, q.z, 1.6, 0.16, GOLD, 4.8, 0.65)
	coin_line(p - axis * 13 + Vector3.UP * 6, p + axis * 13 + Vector3.UP * 6, 6)
	_target(p + Vector3.UP * 17, MINT)
	add_child(Gadget.new("fan", Vector3(s * 52, 0, end * 53)))
	add_child(Gadget.new("bumper", Vector3(s * 60, 0, end * 29)))
	_target(Vector3(s * 63, 23, end * 56), PINK)
	_target(Vector3(s * 22, 18, end * 39), VIOLET)
	pad(s * 20, end * 46, "jump", 25, Vector3.BACK * end, 16)
	_prop("ball", Vector3(s * 26, 1.2, end * 33))
	for i in 3:
		_prop("die", Vector3(s * (54 + 2.15 * i), 1, end * 17))
		_prop("barrel", Vector3(s * 26, 0.65, end * (80 + i * 1.3)))
	_prop("puck", Vector3(s * 55, 0.47, end * 9))
	# Outer lanes launch in opposite directions and return along the curved ends.
	for side: float in [-1.0, 1.0]:
		block(s * 78 + side * 6, end * 36, Vector3(1, 7, 24), TRACK)
		Gadget.bar(self, Vector3(s * 78 + side * 6, 7, end * 36), Vector3(1.05, 0.2, 24), GOLD, 0.7)
	_ring(s * 78, end * 36, Vector3.BACK * end)
	coin_line(Vector3(s * 78, 1.5, end * 14), Vector3(s * 78, 1.5, end * 52), 7)
	kicker(s * 78, end * 77, 12, 77, 21, PI if end > 0 else 0, VIOLET)
	hook_anchor(Vector3(s * 78, 18, end * 74), Vector3(15, 2, 3), GOLD)
	coin(Vector3(s * 78, 21, end * 74))
