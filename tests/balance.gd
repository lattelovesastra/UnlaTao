extends "res://game_main.gd"

var failed := false


func _ready() -> void:
	var profile := OS.get_environment("XDG_DATA_HOME")
	if not profile.ends_with("/umg-test-data") or not OS.get_user_data_dir().begins_with(profile + "/"):
		get_tree().quit(2)
		return
	super._ready()
	start("evil", "classic")
	player.respawn(Vector3(0, 130, 0), 0)
	player.set_physics_process(false)
	player.set_process(false)
	player.cam.global_basis = Basis.IDENTITY
	horde.set_physics_process(false)
	gun.set_process(false)
	gun.set_physics_process(false)
	seed(12345)
	var base := 0.0
	var combo := 0.0
	for id: String in Gun.Weapons.LIST:
		gun.equip(id)
		var noob := await measure("noob", false)
		var boss := await measure("boss", false)
		var both := await measure("boss", true)
		if id == "blaster":
			base = boss
			combo = both
		print("%s: noob %.3fs  Mega Noob %.3fs (%.2f DPS)  LMB+RMB %.3fs" % [id, noob, boss, 160.0 / boss, both])
		# The homing round gained 9% damage from its previous 16.97 s kill time.
		var fastest := 16.97 / 1.09 - 0.02 if id == "unnamed" else base * 0.94
		if noob > 0.8 or boss < fastest or boss > base * 1.15 or both < combo * 0.9 or both > base:
			failed = true
			printerr("FAIL: single-target balance ", id)
	print("BALANCE TEST: ", "FAILED" if failed else "PASS")
	get_tree().quit(int(failed))


# Use live collisions and damage at 240 Hz; fix the positions so movement and recoil
# cannot turn this into an accuracy test. Fast-forward only the gun and its effects.
func measure(kind: String, both: bool) -> float:
	horde.reset()
	var foe := horde.spawn_at(kind, gun._origin() + Vector3(0, -2 if kind == "boss" else -1, -8), true)
	foe.set_physics_process(false)
	gun.cd = 0.0
	gun.alt_cd = 0.0
	player.impulse = Vector3.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	var dt := 1.0 / Engine.physics_ticks_per_second
	for i in 6000:
		gun.cd -= dt
		gun.alt_cd -= dt
		if both and gun.alt_cd <= 0.00001:
			gun.fire(true)
		elif gun.cd <= 0.00001 and not (gun.beam_for(player) and gun.beam_for(player).heavy):
			gun.autofire(dt)
		gun._physics_process(dt)
		if foe.dead:
			return (i + 1) * dt
	return INF
