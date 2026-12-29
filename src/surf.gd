extends "res://world.gd"

const Gadget := preload("res://gadget.gd")
const SEA := Color("28649b")
const FOAM := Color("73dcbc")
const LANES := [RED, YELLOW, PURPLE, GREEN]


static func sky(night: bool) -> Sky:
	var material := ShaderMaterial.new()
	material.shader = preload("res://surf_sky.gdshader")
	material.set_shader_parameter("night", night)
	var skybox := Sky.new()
	skybox.sky_material = material
	return skybox


func build() -> void:
	_terrain()
	pillar(0, 0, 6.0, 0.2, BLUE)
	pillar(0, 0, 5.4, 0.38, STONE)
	hook_anchor(Vector3.UP * 31, Vector3.ONE * 4.6, YELLOW)
	coin(Vector3.UP * 34.5)
	for i in 4:
		var yaw := i * PI * 0.5
		var f := Vector3.FORWARD.rotated(Vector3.UP, yaw)
		_frame = {"o": Vector3.ZERO, "f": f, "r": f.cross(Vector3.UP), "yaw": yaw}
		_runway(LANES[i])
		_bank(LANES[i])


func ground(x: float, z: float) -> float:
	var u := minf(absf(x), absf(z))
	var v := maxf(absf(x), absf(z))
	if v > HALF:
		return -200.0
	# Flat takeoffs, two broad crests down each runway and crossing swells between them.
	var lane := 3.4 * (smoothstep(26, 39, v) - smoothstep(39, 51, v))
	lane += 1.8 * (smoothstep(70, 78, v) - smoothstep(78, 86, v))
	var swell := 2.3 * (1.0 - cos(PI * x / 22.0) * cos(PI * z / 22.0))
	return lerpf(lane, swell, smoothstep(6, 20, u)) * (1.0 - smoothstep(84, 98, v))


func _terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int(HALF) + 1
	for j in n:
		for i in n:
			var x := 2.0 * i - HALF
			var z := 2.0 * j - HALF
			var h := ground(x, z)
			var u := minf(absf(x), absf(z))
			var v := maxf(absf(x), absf(z))
			var color := SEA.lerp(FOAM, h / 4.6)
			if u < 6:
				color = Color("6682b4").lerp(Color("acdee6"), h / 5.0)
			elif u == 6 and v < 90:
				color = WHITE
			st.set_color(color.srgb_to_linear())
			st.add_vertex(Vector3(x, h, z))
			if i > 0 and j > 0:
				var k := j * n + i
				for index in [k - n - 1, k - n, k - 1, k - n, k, k - 1]:
					st.add_index(index)
	st.generate_normals()
	var surface := st.commit()
	_add(surface, surface.create_trimesh_shape(), Transform3D.IDENTITY, WHITE, self)
	box(Vector3(0, -1.6, 0), Vector3(200, 3, 200), SEA.darkened(0.4))
	for side: float in [-99.5, 99.5]:
		box(Vector3(side, 0, 0), Vector3(1, 0.3, 200), YELLOW)
		box(Vector3(0, 0, side), Vector3(198, 0.3, 1), YELLOW)


func _runway(color: Color) -> void:
	var p := L(0, 12)
	pad(p.x, p.z, "boost", 12.0, _frame.f, 0, -0.09)
	p = L(0, 18)
	kicker(p.x, p.z, 11, 39, 10, _frame.yaw, color)
	p = L(0, 38)
	_ring(p.x, p.z, _frame.f)
	coin_arc(L(0, 24, 3.3), L(0, 65, 1.9), 5.7, 10)
	p = L(0, 55)
	pad(p.x, p.z, "bounce", 0.0, Vector3.ZERO, 0, -0.35)
	p = L(0, 67)
	pad(p.x, p.z, "jump", 32, _frame.r, 30, -0.25)
	p = L(0, 88)
	kicker(p.x, p.z, 11, 45, 18, _frame.yaw, BLUE)
	hook_anchor(L(0, 85, 23), Vector3(12, 2, 2), color, Vector3(0, _frame.yaw, 0))
	for s: float in [-1.0, 1.0]:
		hook_anchor(L(s * 11, 22, 14), Vector3.ONE * 3.6)
		hook_anchor(L(s * 13, 54, 22), Vector3.ONE * 4, color)
		coin(L(s * 13, 54, 25.2))
		p = L(s * 6, 18)
		kicker(p.x, p.z, 11, 39, 2, _frame.yaw, WHITE)
		p = L(s * 9, 88)
		pillar(p.x, p.z, 1.4, 11, color, -1)
		pillar(p.x, p.z, 1.5, 0.5, WHITE, 10, 0.5)


func _bank(color: Color) -> void:
	add_child(Gadget.new("fan", L(66, 22)))
	add_child(Gadget.new("bumper", L(22, 66)))
	var p := L(22, 22)
	pad(p.x, p.z, "jump", 32.0)
	coin_line(L(22, 22, 5), L(22, 22, 14), 3)
	hook_anchor(L(28, 29, 24), Vector3.ONE * 4.2, color)
	hook_anchor(L(64, 34, 17), Vector3.ONE * 3.8)
	hook_anchor(L(68, 72, 26), Vector3.ONE * 4.4, PURPLE)
	# A wall-run channel across the swell, with a second route through the ring.
	for side: float in [-1.0, 1.0]:
		var u := 35.0 + side * 5
		_blk(u, 66, Vector3(1, 11, 22), PURPLE)
		_blk(u, 66, Vector3(1.1, 0.5, 22), color, 11)
		coin_line(L(u - side * 1.3, 58, 8), L(u - side * 1.3, 74, 8), 4)
	p = L(35, 66)
	_ring(p.x, p.z, _frame.f)
	hook_anchor(L(35, 79, 18), Vector3(11, 2, 2), FOAM, Vector3(0, _frame.yaw, 0))
	for j in 3:
		for i in (3 - j):
			_prop("crate", L(44 + (i - 1 + j * 0.5) * 1.65, 44, 0.96 + j * 1.62))
		_prop("barrel", L(65, 64 + 1.4 * j, 0.85))
	_prop("ball", L(86, 87, 1.4))
	p = L(44, 88)
	pad(p.x, p.z, "jump", 30, -(_frame.f as Vector3), 18)
