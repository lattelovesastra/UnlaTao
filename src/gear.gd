extends RefCounted

const Look := preload("res://look.gd")
const INK := Color("202039")
const LIGHT := Color("fffae9")
const GOLD := Color("ffce46")
const MINT := Color("6cfbee")

var model: Node3D
var anchor: Node3D
var unit: float
var facets := SurfaceTool.new()


# Coordinates in avatar blocks, relative to the animated head or torso. Front is -Z.
func _box(p: Vector3, size: Vector3, c: Color, roll := 0.0, glow := 0.0) -> MeshInstance3D:
	var radius := minf(0.075, minf(size.x, minf(size.y, size.z)) * 0.32)
	var m: MeshInstance3D = model._part(anchor, p * unit, size * unit, Color.WHITE, radius * unit)
	m.rotation.z = deg_to_rad(roll)
	m.set_meta("tint", c)
	Look.param(m, "tint", c)
	Look.param(m, "lowpoly", 0.0)
	if glow > 0.0:
		Look.param(m, "glow", glow)
	return m


func fit(avatar: Node3D, s: Dictionary) -> void:
	model = avatar
	unit = avatar.S
	anchor = avatar.head
	_hat(s.hat, s.hat_color)
	_face(s.face, s.face_color)
	anchor = avatar.torso
	_neck(s.neck, s.neck_color)
	_back(s.back, s.back_color)


# Bake coloured facets into one mesh per moving part. Godot uses clockwise faces.
func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color, out := Vector3.ZERO) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.is_zero_approx():
		return
	var flip := normal.dot(out) < 0.0
	facets.set_normal(-normal if flip else normal)
	facets.set_color(color.srgb_to_linear())
	facets.add_vertex(a * unit)
	facets.add_vertex((c if flip else b) * unit)
	facets.add_vertex((b if flip else c) * unit)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, out := Vector3.ZERO) -> void:
	_tri(a, b, c, color, out)
	_tri(a, c, d, color, out)


func _jewel(at: Vector3, face: Vector3, width: float, height: float, c: Color) -> void:
	var side := face.cross(Vector3.UP) * width
	var top := Vector3.UP * height
	var peak := at + face * width * 0.55 + top * 0.18
	_tri(at + top, at + side, peak, c.lightened(0.52), face)
	_tri(at + side, at - top, peak, c, face)
	_tri(at - top, at - side, peak, c.darkened(0.35), face)
	_tri(at - side, at + top, peak, c.lightened(0.12), face)


func _bands(prev: PackedVector3Array, edge: PackedVector3Array, colors: Array) -> void:
	for j in colors.size():
		var k := (j + 1) % edge.size()
		_quad(prev[j], edge[j], edge[k], prev[k], colors[j])


func _lathe(at: Vector3, profile: Array, colors: Array, sides := 12) -> void:
	var prev := PackedVector3Array()
	for i in sides + 1:
		var ray := Vector3(sin(i * TAU / sides), 0, -cos(i * TAU / sides))
		var edge := PackedVector3Array()
		for p: Vector2 in profile:
			edge.append(at + ray * p.x + Vector3.UP * p.y)
		if i > 0:
			_bands(prev, edge, colors)
		prev = edge


func _crown(c: Color) -> void:
	facets.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trim := GOLD.lerp(LIGHT, 0.36)
	var shade := c.lerp(Color("752136"), 0.43)
	var prev := PackedVector3Array()
	for i in 33:
		var ray := Vector3(sin(i * TAU / 32), 0, -cos(i * TAU / 32))
		var high := 1.94 if i % 8 == 0 else 1.73
		var y: float = [high, 1.48, 1.36, 1.48][i % 4]
		var r := 0.78 + (y - 1.3) * 0.2
		var edge := PackedVector3Array()
		for p: Vector2 in [Vector2(0.63, 1.02), Vector2(0.78, 1.02), Vector2(0.79, 1.09),
				Vector2(0.74, 1.12), Vector2(0.76, 1.25), Vector2(0.78, 1.29),
				Vector2(r, y - 0.055), Vector2(r, y), Vector2(r - 0.09, y), Vector2(0.63, 1.14)]:
			edge.append(ray * p.x + Vector3.UP * p.y)
		if i > 0:
			var enamel := c.lightened(0.21) if i % 4 < 2 else c.lerp(shade, 0.52)
			_bands(prev, edge, [shade, c, trim, shade, GOLD, enamel, trim, LIGHT, shade, INK])
		prev = edge
		if i % 4 == 0 and i < 32:
			var at := ray * 0.81 + Vector3.UP * 1.35
			_jewel(at, ray, 0.225, 0.26, trim)
			_jewel(at + ray * 0.068, ray, 0.16, 0.19, Color("f02457") if i % 8 == 0 else Color("18c6c1"))
			_jewel(ray * r + Vector3.UP * y, ray, 0.076, 0.092, GOLD)
	model._mesh(anchor, Vector3.ZERO, facets.commit(), Color.WHITE)


func _ears(c: Color) -> void:
	facets.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1, 1]:
		var base := Vector3(0.4 * s, 1.09, -0.22)
		var tip := Vector3(0.75 * s, 1.96, 0.02)
		var a := base - Vector3.RIGHT * s * 0.36
		var b := base + Vector3.RIGHT * s * 0.39
		var rear := base + Vector3.BACK * 0.53
		_tri(a, b, tip, c, Vector3.FORWARD)
		_tri(b, tip, rear, c.darkened(0.25), Vector3.RIGHT * s)
		_tri(a, tip, rear, c.lightened(0.18), Vector3.LEFT * s)
		var inset := base + Vector3(0.11 * s, 0.09, -0.006)
		_tri(inset - Vector3.RIGHT * 0.21, inset + Vector3.RIGHT * 0.21,
			inset.lerp(tip, 0.67) + Vector3.FORWARD * 0.035, Color("ff8eac"), Vector3.FORWARD)
		_jewel(base + Vector3(0.24 * s, 0.035, -0.02), Vector3.FORWARD, 0.09, 0.115, GOLD)
	model._mesh(anchor, Vector3.ZERO, facets.commit(), Color.WHITE)


func _hat(id: String, c: Color) -> void:
	match id:
		"halo":
			facets.begin(Mesh.PRIMITIVE_TRIANGLES)
			_lathe(Vector3.ZERO, [Vector2(0.61, 1.57), Vector2(0.81, 1.57), Vector2(0.84, 1.64),
				Vector2(0.82, 1.71), Vector2(0.61, 1.71)], [c.darkened(0.3), c, LIGHT, c, GOLD], 24)
			_jewel(Vector3(0, 1.63, -0.85), Vector3.FORWARD, 0.1, 0.22, GOLD)
			model._mesh(anchor, Vector3.ZERO, facets.commit(), Color.WHITE)
		"horns":
			for s: float in [-1, 1]:
				_box(Vector3(0.51*s, 1.13, 0), Vector3(0.47, 0.31, 0.51), INK, -35*s)
				_box(Vector3(0.72*s, 1.36, 0), Vector3(0.36, 0.57, 0.4), c, -34*s)
				_box(Vector3(0.84*s, 1.61, 0), Vector3(0.32, 0.12, 0.36), GOLD)
				_box(Vector3(0.77*s, 1.79, 0), Vector3(0.23, 0.37, 0.29), c.lightened(0.2), 24*s)
		"cap":
			_box(Vector3(0, 1.14, 0), Vector3(1.38, 0.36, 1.36), c)
			_box(Vector3(0, 1.32, 0), Vector3(1.08, 0.14, 1.06), c.lightened(0.12))
			_box(Vector3(0, 1.01, -0.83), Vector3(1.47, 0.1, 0.75), c.darkened(0.17))
			_box(Vector3(0, 1.01, -1.205), Vector3(1.36, 0.045, 0.03), LIGHT)
			_box(Vector3(0, 1.21, -0.69), Vector3(0.2, 0.2, 0.055), LIGHT, 45)
			_box(Vector3(0, 1.21, -0.73), Vector3(0.1, 0.1, 0.04), c.darkened(0.25), 45)
			_box(Vector3(0, 1.43, 0), Vector3(0.18, 0.09, 0.18), LIGHT)
		"ears":
			_box(Vector3(0, 1.2, 0), Vector3(1.2, 0.14, 0.34), c)
			_ears(c)
		"crown":
			_crown(c)
		"hat":
			facets.begin(Mesh.PRIMITIVE_TRIANGLES)
			_lathe(Vector3.ZERO, [Vector2(0, 1.05), Vector2(0.95, 1.05), Vector2(0.98, 1.14),
				Vector2(0.63, 1.18), Vector2(0.66, 1.25), Vector2(0.66, 1.42), Vector2(0.61, 1.46),
				Vector2(0.73, 2.03), Vector2(0.69, 2.09), Vector2(0, 2.09)],
				[INK, c.darkened(0.3), c, INK, GOLD, LIGHT, c, c.lightened(0.25), c], 16)
			_jewel(Vector3(0.41, 1.35, -0.53), Vector3.FORWARD, 0.14, 0.17, Color("f02457"))
			model._mesh(anchor, Vector3.ZERO, facets.commit(), Color.WHITE)


func _face(id: String, c: Color) -> void:
	match id:
		"mono":
			_box(Vector3(0.28, 0.67, -0.654), Vector3(0.51, 0.51, 0.09), GOLD, 15)
			_box(Vector3(0.28, 0.67, -0.71), Vector3(0.41, 0.41, 0.06), c, 15)
			_box(Vector3(0.19, 0.72, -0.75), Vector3(0.07, 0.23, 0.03), LIGHT, -25)
			for i in 4:
				_box(Vector3(0.5 + 0.03*i, 0.51 - 0.11*i, -0.67), Vector3(0.09, 0.09, 0.08), GOLD, 45)
		"stache":
			for s: float in [-1, 1]:
				_box(Vector3(0.22*s, 0.31, -0.68), Vector3(0.51, 0.19, 0.15), c, -14*s)
				_box(Vector3(0.5*s, 0.32, -0.68), Vector3(0.23, 0.14, 0.14), c, 35*s)
				_box(Vector3(0.59*s, 0.42, -0.67), Vector3(0.11, 0.17, 0.1), c.lightened(0.12), 9*s)
		"shades":
			_box(Vector3(0, 0.78, -0.63), Vector3(1.34, 0.08, 0.09), GOLD)
			for side: float in [-1, 1]:
				_box(Vector3(side * 0.32, 0.67, -0.63), Vector3(0.59, 0.38, 0.08), INK)
				_box(Vector3(side * 0.32, 0.67, -0.64), Vector3(0.53, 0.32, 0.11), c)
				_box(Vector3(side * 0.32 - 0.08, 0.69, -0.706), Vector3(0.07, 0.2, 0.033), LIGHT, -32)
				_box(Vector3(side * 0.61, 0.75, -0.26), Vector3(0.08, 0.09, 0.8), c)
		"visor":
			_box(Vector3(0, 0.69, 0), Vector3(1.31, 0.21, 1.32), INK)
			_box(Vector3(0, 0.68, -0.6), Vector3(1.41, 0.42, 0.27), INK)
			_box(Vector3(0, 0.68, -0.75), Vector3(1.23, 0.21, 0.08), c, 0, 0.4)
			_box(Vector3(0.37, 0.68, -0.8), Vector3(0.09, 0.18, 0.04), LIGHT, -18)
			for s: float in [-1, 1]:
				_box(Vector3(0.67 * s, 0.69, -0.32), Vector3(0.12, 0.35, 0.32), c.darkened(0.4))
				_box(Vector3(0.736 * s, 0.69, -0.32), Vector3(0.03, 0.15, 0.17), c, 45, 0.6)
		"mask":
			_box(Vector3(0, 0.32, -0.06), Vector3(1.24, 0.42, 1.25), c)
			_box(Vector3(0, 0.33, -0.695), Vector3(0.66, 0.35, 0.095), INK)
			for i in 3:
				_box(Vector3((i - 1) * 0.18, 0.33, -0.75), Vector3(0.065, 0.22, 0.04), c.lerp(MINT, 0.48), -14, 0.3)
		"patch":
			_box(Vector3(0, 0.71, -0.62), Vector3(1.27, 0.085, 0.06), c, 15)
			_box(Vector3(0.24, 0.68, -0.65), Vector3(0.55, 0.5, 0.065), GOLD, 8)
			_box(Vector3(0.24, 0.68, -0.66), Vector3(0.49, 0.44, 0.1), c, 8)
			for angle in [-45, 45]:
				_box(Vector3(0.24, 0.68, -0.73), Vector3(0.07, 0.29, 0.03), LIGHT, angle)


func _neck(id: String, c: Color) -> void:
	match id:
		"gem":
			for s: float in [-1, 1]:
				_box(Vector3(0.32*s, 1.71, -0.57), Vector3(0.1, 0.89, 0.1), GOLD, -47*s)
			facets.begin(Mesh.PRIMITIVE_TRIANGLES)
			_jewel(Vector3(0, 1.23, -0.65), Vector3.FORWARD, 0.39, 0.47, GOLD)
			_jewel(Vector3(0, 1.23, -0.75), Vector3.FORWARD, 0.3, 0.38, c)
			model._mesh(anchor, Vector3.ZERO, facets.commit(), Color.WHITE)
		"phones":
			_box(Vector3(0, 1.96, 0), Vector3(1.8, 0.15, 1.34), INK)
			for s: float in [-1, 1]:
				_box(Vector3(0.69*s, 1.85, -0.52), Vector3(0.15, 0.52, 0.32), c, -21*s)
				_box(Vector3(0.51*s, 1.59, -0.71), Vector3(0.55, 0.56, 0.31), INK, -18*s)
				_box(Vector3(0.51*s, 1.59, -0.88), Vector3(0.43, 0.44, 0.14), c, -18*s)
				_box(Vector3(0.51*s, 1.59, -0.96), Vector3(0.19, 0.19, 0.04), MINT, 45, 0.4)
		"scarf":
			_box(Vector3(0, 1.87, 0), Vector3(1.82, 0.31, 1.42), c.darkened(0.26), -4)
			_box(Vector3(0, 2.01, 0), Vector3(1.88, 0.22, 1.48), c, 4)
			_box(Vector3(-0.27, 1.48, -0.64), Vector3(0.38, 0.68, 0.15), c.darkened(0.19), 24)
			_box(Vector3(-0.49, 1.38, -0.74), Vector3(0.43, 1.04, 0.19), c, -12)
			for i in 2:
				_box(Vector3(-0.58 + i * 0.03, 0.97 + i * 0.14, -0.75), Vector3(0.45, 0.068, 0.21), LIGHT, -12)
		"bow":
			facets.begin(Mesh.PRIMITIVE_TRIANGLES)
			for side: float in [-1, 1]:
				var tip := Vector3(0, 1.71, -0.68)
				var rim := Vector3(side * 0.53, 1.73, -0.68)
				var fold := (tip + rim) * 0.5 + Vector3.FORWARD * 0.11
				_tri(tip, rim + Vector3.UP * 0.27, fold, c.lightened(0.18), Vector3.FORWARD)
				_tri(tip, fold, rim - Vector3.UP * 0.27, c, Vector3.FORWARD)
				_tri(rim + Vector3.UP * 0.27, rim - Vector3.UP * 0.27, fold, c.darkened(0.28), Vector3.FORWARD)
				_box(Vector3(side * 0.18, 1.51, -0.59), Vector3(0.19, 0.51, 0.11), c.darkened(0.24), side * 31)
			_jewel(Vector3(0, 1.72, -0.8), Vector3.FORWARD, 0.15, 0.17, GOLD)
			model._mesh(anchor, Vector3.ZERO, facets.commit(), Color.WHITE)
		"tie":
			for side: float in [-1, 1]:
				_box(Vector3(side * 0.28, 1.83, -0.55), Vector3(0.43, 0.25, 0.1), LIGHT, side * 35)
			_box(Vector3(0, 1.1, -0.59), Vector3(0.29, 1.06, 0.12), c)
			_box(Vector3(0, 0.57, -0.59), Vector3(0.23, 0.23, 0.12), c, 45)
			_box(Vector3(0, 1.68, -0.65), Vector3(0.31, 0.31, 0.13), c.darkened(0.2), 45)
			_box(Vector3(0, 1.16, -0.68), Vector3(0.35, 0.068, 0.07), GOLD)
		"chain":
			facets.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(-5, 6):
				var at := Vector3(i * 0.15, 1.4 + 0.021 * i * i, -0.59 - abs(i % 2) * 0.035)
				var outer := PackedVector3Array()
				var inner := PackedVector3Array()
				for v: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.DOWN, Vector3.LEFT]:
					outer.append(at + v * 0.15)
					inner.append(at + v * 0.064 + Vector3.FORWARD * 0.04)
				_bands(outer, inner, [c.lightened(0.4), c, c.darkened(0.27), c])
			_jewel(Vector3(0, 1.11, -0.68), Vector3.FORWARD, 0.3, 0.34, c)
			_jewel(Vector3(0, 1.11, -0.79), Vector3.FORWARD, 0.186, 0.215, MINT)
			model._mesh(anchor, Vector3.ZERO, facets.commit(), Color.WHITE)


# A tapered, creased plume with a swept tip. Shorter rows overlap on both faces.
func _plume(start: Vector2, tip: Vector2, width: float, depth: float, c: Color) -> void:
	var d := tip - start
	var n := Vector2(-d.y, d.x).normalized() * width
	var rim := PackedVector3Array()
	for p: Vector2 in [start, start + d * 0.24 + n * 0.73, start + d * 0.64 + n * 0.56,
			tip, start + d * 0.68 - n * 0.93, start + d * 0.34 - n * 1.17]:
		rim.append(Vector3(p.x, p.y, 0))
	var ridge := start + d * 0.43 - n * 0.11
	var shades := [c, c.lightened(0.13), c.lightened(0.32), c, c.darkened(0.17), c.darkened(0.29)]
	for face: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
		var peak := Vector3(ridge.x, ridge.y, 0) + face * depth
		for i in rim.size():
			_tri(rim[i], rim[(i + 1) % rim.size()], peak, shades[i], face)


func _wings(c: Color) -> void:
	facets.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shade := c.lerp(Color("45437c"), 0.36)
	var pearl := c.lerp(LIGHT, 0.38)
	var tips := [Vector2(1.19, -1.16), Vector2(1.95, -0.93), Vector2(2.48, -0.38),
		Vector2(2.78, 0.32), Vector2(2.87, 1.07), Vector2(2.73, 1.88)]
	for i in tips.size():
		_plume(Vector2(0.12 + i * 0.115, i * 0.13), tips[i], 0.44, 0.105, shade.lerp(c, i * 0.2))
	for i in 5:
		_plume(Vector2(0.0, i * 0.08), tips[i + 1] * 0.69, 0.34, 0.185, c.lerp(pearl, i * 0.25))
	_plume(Vector2(-0.15, -0.13), Vector2(1.44, 1.07), 0.32, 0.27, pearl)
	_plume(Vector2(-0.1, -0.08), Vector2(1.13, 0.52), 0.17, 0.31, GOLD)
	var shape := facets.commit()
	for side: float in [1, -1]:
		var wing: MeshInstance3D = model._mesh(anchor, Vector3(0.27 * side, 1.23, 0.79) * unit, shape, Color.WHITE)
		wing.basis = Basis(Vector3.UP, -0.21).scaled(Vector3(side, 1, 1))
		model.wings.append(wing)
	_box(Vector3(0, 1.25, 0.78), Vector3(0.62, 0.62, 0.64), GOLD, 45)
	_box(Vector3(0, 1.25, 1.115), Vector3(0.44, 0.44, 0.09), INK, 45)
	facets.begin(Mesh.PRIMITIVE_TRIANGLES)
	_jewel(Vector3(0, 1.25, 1.17), Vector3.BACK, 0.23, 0.26, MINT)
	model._mesh(anchor, Vector3.ZERO, facets.commit(), Color.WHITE)


func _blade(c: Color) -> void:
	facets.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0, -3.58, 0)
	for s: float in [-1, 1]:
		var edge := Vector3(s * 0.225, 0, 0)
		var point := edge + Vector3.DOWN * 3.04
		for face: Vector3 in [Vector3.BACK, Vector3.FORWARD]:
			var ridge := face * 0.095
			var end := ridge + Vector3.DOWN * 3.04
			var steel := LIGHT if face.z * s > 0 else Color("8ba3da")
			_quad(edge, point, end, ridge, steel, face)
			_tri(point, end, tip, steel, face)
			_tri(ridge + edge * 0.42, ridge, face * 0.1 + Vector3.DOWN * 2.85, c, face)
		_jewel(Vector3(s * 0.57, -0.02, 0), Vector3.BACK, 0.14, 0.22, c)
	_jewel(Vector3(0, 0, 0.17), Vector3.BACK, 0.21, 0.27, MINT)
	var pivot := Vector3(0.99, 1.85, 0.81)
	var blade: MeshInstance3D = model._mesh(anchor, pivot * unit, facets.commit(), Color.WHITE)
	blade.rotation_degrees.z = -50
	_box(pivot, Vector3(1.22, 0.22, 0.35), c, -50)
	var axis := Vector3.UP.rotated(Vector3.BACK, deg_to_rad(-50))
	_box(pivot + axis * 0.59, Vector3(0.24, 1.0, 0.21), INK, -50)
	for i in 3:
		_box(pivot + axis * (0.32 + 0.24 * i), Vector3(0.26, 0.08, 0.24), c, -32)
	_box(pivot + axis * 1.1, Vector3(0.33, 0.33, 0.31), c, -5)


func _jet(c: Color) -> void:
	_box(Vector3(0, 1, 0.74), Vector3(1.38, 1.34, 0.53), INK)
	facets.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1, 1]:
		var at := Vector3(0.63 * s, 0, 1.0)
		_lathe(at, [Vector2(0, 0.26), Vector2(0.31, 0.26), Vector2(0.25, 0.47), Vector2(0.37, 0.54),
			Vector2(0.37, 0.69), Vector2(0.35, 0.72), Vector2(0.35, 1.64), Vector2(0.38, 1.68),
			Vector2(0.38, 1.83), Vector2(0.34, 1.86), Vector2(0.33, 2.07), Vector2(0.19, 2.25), Vector2(0, 2.25)],
			[INK, INK, MINT, INK, GOLD, c, INK, LIGHT, INK, c, c.lightened(0.18), MINT])
		for i in 3:
			_box(at + Vector3(0, 0.98 + i * 0.18, 0.35), Vector3(0.31, 0.085, 0.05), INK, s * 15)
	model._mesh(anchor, Vector3.ZERO, facets.commit(), Color.WHITE)
	facets.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1, 1]:
		_lathe(Vector3(0.63 * s, 0, 0), [Vector2(0, -1), Vector2(0.14, -0.51),
			Vector2(0.22, -0.18), Vector2(0.21, 0)], [Color("4291ff"), MINT, LIGHT], 8)
	model.exhaust = model._mesh(anchor, Vector3(0, 0.27, 1.0) * unit, facets.commit(), Color.WHITE)
	model.exhaust.scale.y = 0.36
	Look.param(model.exhaust, "glow", 0.54)


func _back(id: String, c: Color) -> void:
	match id:
		"board":
			var axis := Vector3(-0.5, 0.866, 0)
			var center := Vector3(0, 1.12, 0.7)
			_box(center, Vector3(0.9, 3.32, 0.17), c, 30)
			_box(center + Vector3.BACK*0.1, Vector3(0.61, 0.61, 0.05), LIGHT, 75)
			_box(center + Vector3.BACK*0.14, Vector3(0.38, 0.38, 0.05), INK, 75)
			for s: float in [-1, 1]:
				var axle := center + axis * (1.13*s) + Vector3.BACK * 0.21
				_box(axle, Vector3(1, 0.12, 0.18), INK, 30)
				for t: float in [-1, 1]:
					_box(axle + Vector3(0.39, 0.225, 0)*t, Vector3(0.21, 0.31, 0.32), GOLD, 30)
		"cape":
			_box(Vector3(0, 1.92, 0.63), Vector3(1.98, 0.26, 0.3), GOLD)
			facets.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in 8:
				var x := i - 4.0
				var a := Vector3(x*0.23, 1.93, 0.67)
				var b := Vector3(x*0.34, -0.91 + 0.18*(i%2), 1.14 + 0.18*(i%2))
				var d := Vector3((x+1)*0.34, -0.91 + 0.18*((i+1)%2), 1.14 + 0.18*((i+1)%2))
				_quad(a, b, d, a + Vector3.RIGHT*0.23, c if i%2 else c.darkened(0.19), Vector3.BACK)
				_quad(b, b - Vector3.UP*0.12, d - Vector3.UP*0.12, d, GOLD, Vector3.BACK)
			model._mesh(anchor, Vector3.ZERO, facets.commit(), Color.WHITE)
		"pack":
			_box(Vector3(0, 1, 0.85), Vector3(1.58, 1.74, 0.79), c)
			_box(Vector3(0, 1.88, 0.88), Vector3(0.65, 0.23, 0.22), INK)
			_box(Vector3(0, 0.78, 1.27), Vector3(1.26, 0.85, 0.23), c.darkened(0.2))
			_box(Vector3(0, 1.06, 1.4), Vector3(1.13, 0.075, 0.07), LIGHT)
			_box(Vector3(0.34, 0.97, 1.46), Vector3(0.11, 0.24, 0.08), GOLD, 15)
			_box(Vector3(0, 1.54, 1.27), Vector3(0.31, 0.31, 0.09), GOLD, 45)
			_box(Vector3(0, 1.54, 1.33), Vector3(0.16, 0.16, 0.035), INK, 45)
			for side: float in [-1, 1]:
				_box(Vector3(0.74 * side, 1.29, 0), Vector3(0.23, 1.48, 1.15), c)
				_box(Vector3(0.74 * side, 0.92, -0.6), Vector3(0.29, 0.21, 0.14), INK)
				_box(Vector3(0.79 * side, 0.64, 0.94), Vector3(0.29, 0.67, 0.51), c.darkened(0.25))
		"wings":
			_wings(c)
		"jet":
			_jet(c)
		"blade":
			_blade(c)
