extends RefCounted

const Skins := preload("res://skins.gd")
const Avatar := preload("res://avatar.gd")
const LIST := {
	"blaster": {"name": "blaster", "price": 0, "rate": 0.105, "alt": 1.0, "kick": 17.0, "color": Color("ff9f3f"),
		"desc": "The original all-rounder.",
		"light": ["Every fifth round staggers a foe", "Small radius"],
		"heavy": ["Buckshot kicks you back. Aim down to jump", "Medium radius"]},
	"needle": {"name": "Crossbow", "price": 350, "rate": 0.25, "alt": 2.5, "kick": 5.0, "color": Color("72e562"),
		"desc": "A folding crossbow for tight corridors.",
		"light": ["A bolt pierces up to three enemies", "Small radius"],
		"heavy": ["A harpoon reels in the first foe", "Small radius"]},
	"skip": {"name": "Bankshot", "price": 350, "rate": 0.3, "alt": 3.0, "kick": 8.0, "color": Color("ffb632"),
		"desc": "A revolver that rewards trick shots.",
		"light": ["A round bounces off walls three times", "Small radius"],
		"heavy": ["A disc cuts both ways as it returns", "Medium radius"]},
	"bass": {"name": "Subwoofer", "price": 800, "rate": 0.4, "alt": 3.2, "kick": 23.0, "color": Color("ff718d"),
		"desc": "A portable sound system for close combat.",
		"light": ["A sonic pulse pushes back foes ahead", "Medium radius"],
		"heavy": ["A shockwave repels foes and bricks", "Large radius"]},
	"rime": {"name": "Rime", "price": 900, "rate": 0.15, "alt": 3.0, "kick": 10.0, "color": Color("55e4ff"),
		"desc": "A cryo rifle with two firing modes.",
		"light": ["Frost slows the target for 2 seconds", "Small radius"],
		"heavy": ["Ice shards shatter chilled foes and freeze others", "Medium radius"]},
	"arc": {"name": "Tesla", "price": 1000, "rate": 0.3, "alt": 4.0, "kick": 7.0, "color": Color("9098ff"),
		"desc": "Twin coils arc between nearby enemies.",
		"light": ["Lightning chains through up to 3 targets", "Medium radius"],
		"heavy": ["A coil zaps nearby foes four times", "Large radius"]},
	"rift": {"name": "Rift", "price": 2000, "rate": 0.36, "alt": 5.0, "kick": 12.0, "color": Color("d489ff"),
		"desc": "A gravity well in the palm of your hand.",
		"light": ["A vortex pulls foes toward the impact", "Medium radius"],
		"heavy": ["A black hole traps foes, then launches them", "Large radius"]},
	"rail": {"name": "Horizon", "price": 2000, "rate": 0.105, "alt": 7.0, "kick": 0.0, "color": Color("55ffd1"),
		"desc": "Pierces foes. Each next target takes half damage.",
		"light": ["Hold to fire a continuous laser", "Medium radius"],
		"heavy": ["Sweep a 3× wider beam for 4 seconds", "Large radius"]},
	"unnamed": {"name": "unnamed", "price": 2000, "rate": 0.2, "alt": 10.5, "kick": 6.0, "color": Color("ff703b"),
		"desc": "The white orb packs the punch of three red barrels.",
		"light": ["Rounds steer up to 25° toward visible foes", "Small radius"],
		"heavy": ["A slow white orb explodes on contact", "Large radius"]},
}


static func model(id: String, skin: Dictionary, layer: int, hand := false) -> Node3D:
	if id == "blaster":
		return Skins.build_model(skin, layer, hand)
	var rig := new()
	rig.layer = layer
	rig.accent = LIST[id].color if skin.id == "classic" else skin.accent
	rig.body = skin.body
	rig.metal = skin.barrel
	rig._build(id)
	if hand:
		rig._part(0, -11, 18, 11, 11, 28, Color("090809"))
	rig.root.set_meta("acc", rig.lights)
	return rig.root


var root := Node3D.new()
var layer: int
var accent: Color
var body: Color
var metal: Color
var lights: Array[MeshInstance3D] = []
const IVORY := Color("fff5d5")


# Dimensions in centimetres, muzzle toward -Z. Use the same rig for the shop and both cameras.
func _part(x: float, y: float, z: float, w: float, h: float, d: float, c: Color, tilt := 0.0, yaw := 0.0, roll := 0.0) -> MeshInstance3D:
	var size := Vector3(w, h, d) * 0.01
	var piece := Skins._box(root, Vector3(x, y, z) * 0.01, size, c, layer,
		Vector3(tilt, yaw, roll) * (PI / 180.0), 0.65 if c == accent else 0.0)
	piece.mesh = Avatar.rounded_box(size, minf(0.009, minf(w, minf(h, d)) * 0.002))
	if c == accent:
		lights.append(piece)
	return piece


func _drum(y: float, z: float, radius: float, length: float, c: Color) -> void:
	var drum := CylinderMesh.new()
	drum.radial_segments = 12
	drum.top_radius = radius * 0.01
	drum.bottom_radius = drum.top_radius
	drum.height = length * 0.01
	_part(0, y, z, 1, 1, 1, c, 90).mesh = drum


func _build(id: String) -> void:
	var tip := 48.0
	_part(0, -11, 10, 7, 18, 8, body, 17)
	_part(0, -19, 7.5, 7.5, 2, 9, metal, 17)
	match id:
		"needle":
			_part(0, -1, -8, 8, 8, 50, body)
			_part(0, 4, -15, 3, 3, 60, accent)
			_part(0, 4, -45, 5, 5, 6, IVORY, 0, 0, 45)
			for s: float in [-1, 1]:
				_part(12*s, 0, -26, 26, 5, 6, metal, 0, -s*18)
				_part(26*s, 0, -17, 5, 5, 16, accent, 0, -s*22)
				_part(14*s, 2, -2, 33, 1, 1, IVORY, 0, s*30)
		"skip":
			tip = 40
			_part(0, -2, 1, 8, 10, 30, body)
			_part(0, 4, -13, 7, 7, 52, metal)
			_part(0, 0, -27, 6, 4, 17, body)
			_part(0, 8, -35, 2, 3, 4, accent)
			_drum(0, -4, 9, 15, body)
			_drum(0, -9, 9.3, 3, accent)
			_drum(4, -38, 4.5, 4, body)
			for s: float in [-1, 1]:
				_part(9*s, 0, -2, 1, 3, 7, IVORY)
		"bass":
			tip = 46
			_part(0, 0, 5, 16, 15, 24, body)
			_part(0, 9, 5, 12, 3, 14, accent)
			_drum(1, -15, 10, 19, metal)
			_drum(1, -23, 11, 5, accent)
			_drum(1, -28, 12, 7, body)
			_drum(1, -35, 14, 8, metal)
			_drum(1, -41, 15, 6, body)
			_drum(1, -44, 12, 1, accent)
			_drum(1, -45, 10, 1, body)
			_drum(1, -46, 4, 2, IVORY)
			for s: float in [-1, 1]:
				for i in 4:
					_part(8*s, 0, i*4, 1.5, 4 + i*2, 2, accent)
		"rime":
			tip = 51
			_part(0, 0, 3, 12, 13, 30, IVORY)
			_part(0, -9, -6, 8, 16, 9, metal, -17)
			_part(0, 6, -6, 8, 5, 31, body)
			_drum(1, -29, 6, 37, accent)
			for i in 4:
				_drum(1, -14 - i*8, 8 - i*0.4, 3, metal)
			_drum(1, -47, 7, 8, body)
			for s: float in [-1, 1]:
				_part(s*6, 0, 3, 2, 8, 19, body)
				_part(s*7, 0, 3, 1, 3, 14, accent)
				_part(s*5, 6, -39, 3, 5, 14, IVORY, 27)
		"arc":
			tip = 49
			_part(0, 0, 5, 15, 16, 26, body)
			_part(0, 0, -10, 21, 11, 8, metal)
			_part(0, -7, -9, 10, 8, 10, accent)
			for s: float in [-1, 1]:
				_part(8*s, 2, -30, 4, 4, 38, accent)
				_part(8*s, 1, 5, 2, 10, 11, accent, 30)
				for i in 4:
					_part(8*s, 2, -17 - i*7, 7, 10, 3, metal, 0, 0, 30*s)
				_part(8*s, 2, -46, 7, 7, 7, IVORY, 45, 0, 45)
		"rift":
			tip = 54
			_drum(0, 3, 10, 28, body)
			_drum(0, -9, 11, 4, accent)
			_drum(0, -16, 12, 10, metal)
			_part(0, 0, -36, 12, 12, 12, accent, 35, 10, 45)
			for angle in [0, 90, 180, 270]:
				var v := Vector2.from_angle(deg_to_rad(angle))
				_part(12*v.x, 12*v.y, -30, 5, 8, 29, body, 0, 0, angle)
				_part(11*v.x, 11*v.y, -47, 6, 9, 12, metal, 0, 0, angle)
				_part(11*v.x, 11*v.y, -53, 5, 7, 2, accent, 0, 0, angle)
		"rail":
			tip = 77
			_part(0, 0, 1, 10, 14, 41, body)
			_part(0, -9, -10, 8, 15, 11, metal, -20)
			_part(0, 7, -2, 4, 6, 12, metal)
			_drum(11, -2, 4, 28, body)
			_drum(11, -14, 5, 6, metal)
			_drum(11, 12, 3, 1, accent)
			_part(0, 1, -45, 5, 3, 58, accent)
			for s: float in [-1, 1]:
				_part(0, 1 + 4*s, -45, 8, 4, 58, metal)
				_part(s*5, 2, 0, 1.5, 3, 27, accent)
			_part(0, 1, -72, 11, 13, 10, body)
			_part(0, 1, -77, 7, 3, 1, accent)
		"unnamed":
			tip = 60
			_part(0, 0, 5, 14, 14, 24, body)
			_part(0, 0, -8, 15, 15, 5, IVORY)
			_part(0, 0, -28, 18, 18, 18, accent, 0, 0, 45)
			for s: float in [-1, 1]:
				_part(3*s, 1, 17, 2, 6, 1, IVORY)
				_part(0, 11*s, -12, 11, 5, 44, body)
				_part(0, 11*s, -34, 11, 5, 14, accent)
				_part(0, 10*s, -51, 10, 6, 18, IVORY, -s*10)
				_part(10*s, 0, -28, 3, 13, 13, body, 45)
				for i in [-1, 1]:
					_part(12*s, 0, -28 + i*2.7, 1, 6, 2, IVORY)
				for i in 3:
					_part(7*s, 0, i*5, 2, 9, 2, accent, -27)
	var muzzle := Node3D.new()
	muzzle.name = "muzzle"
	muzzle.position = Vector3(0, 0.02, -tip * 0.01)
	root.add_child(muzzle)
