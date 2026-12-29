extends Node

signal bought(id: String)

const UI := preload("res://ui.gd")
const Icons := preload("res://icons.gd")
const STAT := Color(0.5, 0.9, 1.0)
const AMMO := Color(1.0, 0.6, 0.3)
const ITEM := Color(0.75, 0.55, 1.0)
const CORE := ["damage", "jump", "sprinter", "tank", "reload", "recharge", "vampire", "life"]
# Steps are total bonuses at each level, starting at level zero.
const POOL := [
	{"id": "damage", "name": "heavy lead", "desc": "Weapon damage", "cost": 1, "kind": "stat", "steps": [0, 10, 15, 20, 25, 30]},
	{"id": "jump", "name": "moon boots", "desc": "Jump height", "cost": 1, "kind": "stat", "steps": [0, 10, 15, 20, 25]},
	{"id": "reload", "name": "quick reload", "desc": "Reload speed", "cost": 1, "kind": "stat", "steps": [0, 8, 12, 16, 20]},
	{"id": "recharge", "name": "afterburner", "desc": "Dash cooldown", "cost": 1, "kind": "stat", "steps": [0, -5, -8, -11, -14]},
	{"id": "sprinter", "name": "sprinter", "desc": "Run speed", "cost": 1, "kind": "stat", "steps": [0, 5, 10, 15]},
	{"id": "dasher", "name": "extra dash", "desc": "+1 dash charge", "cost": 1, "kind": "stat", "max": 2},
	{"id": "bunny", "name": "bunny legs", "desc": "+1 air jump", "cost": 1, "kind": "stat", "max": 2},
	{"id": "tank", "name": "thick skin", "desc": "Max health", "cost": 1, "kind": "stat", "steps": [0, 15, 25, 35]},
	{"id": "vampire", "name": "vampire", "desc": "Health per kill", "cost": 1, "kind": "stat", "steps": [0, 3, 5, 7]},
	{"id": "trigger", "name": "hair trigger", "desc": "Fire rate", "cost": 1, "kind": "stat", "steps": [0, 10, 15, 20]},
	{"id": "boots", "name": "steel boots", "desc": "Kick power and recovery speed", "cost": 1, "kind": "stat", "steps": [0, 15, 25]},
	{"id": "rope", "name": "long rope", "desc": "Hook range", "cost": 1, "kind": "stat", "steps": [0, 20, 30]},
	{"id": "pyro", "name": "pyromaniac", "desc": "Explosion radius", "cost": 1, "kind": "stat", "steps": [0, 15, 25]},
	{"id": "midas", "name": "midas touch", "desc": "Coin ricochet damage", "cost": 1, "kind": "stat", "steps": [0, 30, 50]},
	{"id": "shells", "name": "fat shells", "desc": "Pellets per shot (more recoil)", "cost": 1, "kind": "stat", "steps": [0, 2, 4]},
	{"id": "shield", "name": "bubble shield", "desc": "blocks the next 3 hits", "cost": 1, "kind": "stat", "max": 9},
	{"id": "boom", "name": "boom rounds", "desc": "your next 40 shots explode", "cost": 1, "kind": "ammo", "max": 99},
	{"id": "bounce", "name": "bouncy rounds", "desc": "your next 40 shots jump to another dude", "cost": 1, "kind": "ammo", "max": 99},
	{"id": "slug", "name": "slugs", "desc": "next 10 shotgun blasts fire one huge slug", "cost": 1, "kind": "ammo", "max": 99},
	{"id": "nuke", "name": "pocket nuke", "desc": "1 use: blows up everything around you", "cost": 1, "kind": "item", "max": 99},
	{"id": "slowmo", "name": "bullet time", "desc": "3 uses: slow time down for 4 seconds", "cost": 1, "kind": "item", "max": 99},
	{"id": "life", "name": "extra life", "desc": "come back once with full health", "cost": 2, "kind": "stat", "max": 3},
	{"id": "drone", "name": "buddy drone", "desc": "a little drone that shoots dudes for you, forever", "cost": 2, "kind": "stat", "max": 3},
	{"id": "gigakick", "name": "giga kick", "desc": "every kick that lands explodes", "cost": 2, "kind": "stat", "max": 1},
	{"id": "chain", "name": "chain lightning", "desc": "every shot arcs to two more dudes, forever", "cost": 2, "kind": "stat", "max": 1},
	{"id": "nukes", "name": "nuke pack", "desc": "3 uses: blows up everything around you", "cost": 2, "kind": "item", "max": 99},
]

var main: Node
var tokens := 0
var owned := {}
var ammo := ""
var ammo_left := 0
var item := ""
var item_uses := 0
var guest := {}
var paid_wave := 0
var paid_boss := 0
var shield := 0
var lives := 0
var gigakick := false
var chain := false
var drones: Array[Node3D] = []
var base := {}
var layer: CanvasLayer
var shop: Control
var cards: HBoxContainer
var token_label: Label
var skip_btn: Button
var info: Label
var open := false
var pending := 0.0
var page := 0
var page_label: Label
var ready_local := false
var ready_guest := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var p: Node = main.player
	var g: Node = main.gun
	base = {"run": p.RUN_SPEED, "stam": p.STAMINA_MAX, "air": p.MAX_AIR_JUMPS, "hp": p.HP_MAX,
		"rate": g.RATE, "kp": g.KICK_POWER, "kcd": g.KICK_CD, "hook": g.HOOK_RANGE, "pel": g.PELLETS, "push": g.ALT_PUSH}
	_build()
	info = Label.new()
	info.add_theme_font_size_override("font_size", 20)
	info.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	info.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	info.add_theme_constant_override("outline_size", 5)
	info.anchor_top = 1.0
	info.anchor_bottom = 1.0
	info.offset_left = 18.0
	info.offset_top = -190.0
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.hud.add_child(info)
	main.horde.boss_defeated.connect(func(n: int) -> void:
		if not main.horde.replica and n > paid_boss and n % 10 == 0:
			paid_boss = n
			_reward(2))
	main.horde.wave_cleared.connect(func(n: int) -> void:
		if main.horde.waves and not main.horde.replica and n > paid_wave and n % 5 == 0:
			paid_wave = n
			_reward(1)
			pending = 1.4)
	main.gun.kicked.connect(func(c: bool) -> void:
		if c and gigakick:
			var cam: Camera3D = main.player.cam
			main.horde.explode(cam.global_position - cam.global_basis.z * 2.6, 5.0, 0.8))


func _reward(count: int) -> void:
	tokens += count
	if main.horde.mate:
		guest.tokens += count
		main.lan.sync_shop()


func balance() -> Dictionary:
	return {"tokens": tokens, "owned": owned.duplicate(), "lives": lives}


func _limit(e: Dictionary) -> int:
	return e.steps.size() - 1 if e.has("steps") else e.max


func _bonus(id: String, levels: Dictionary) -> int:
	var steps: Array = _entry(id).steps
	return steps[clampi(levels.get(id, 0), 0, steps.size() - 1)]


func _mult(id: String, levels: Dictionary) -> float:
	return 1.0 + _bonus(id, levels) * 0.01


func _stats(p: CharacterBody3D, levels: Dictionary) -> void:
	var old: float = p.HP_MAX
	p.HP_MAX = base.hp + _bonus("tank", levels)
	if not p.dead:
		p.hp = clampf(p.hp + p.HP_MAX - old, 0.0, p.HP_MAX)
	p.RUN_SPEED = base.run * _mult("sprinter", levels)
	p.damage_mul = _mult("damage", levels)
	p.jump_mul = sqrt(_mult("jump", levels))
	p.reload_mul = _mult("reload", levels)
	p.dash_regen = 1.0 / _mult("recharge", levels)
	p.vampire = _bonus("vampire", levels)


func set_balances(mine: Dictionary, theirs: Dictionary) -> void:
	var changed: bool = mine.owned != owned
	tokens = mine.tokens
	owned = mine.owned.duplicate()
	lives = mine.lives
	guest = theirs.duplicate(true)
	_stats(main.player, owned)
	_stats(main.lan.remote, guest.owned)
	if changed and open:
		main.sfx.play("coin", 0.0, 0.8)
		_page(0)


func reset() -> void:
	var p: Node = main.player
	var g: Node = main.gun
	_stats(p, {})
	p.STAMINA_MAX = base.stam
	p.MAX_AIR_JUMPS = base.air
	g.RATE = base.rate
	g.KICK_POWER = base.kp
	g.KICK_CD = base.kcd
	g.HOOK_RANGE = base.hook
	g.PELLETS = base.pel
	g.ALT_PUSH = base.push
	main.horde.boom_mul = 1.0
	main.coins.dmg_mul = 1.0
	tokens = 0
	owned.clear()
	ammo = ""
	ammo_left = 0
	item = ""
	item_uses = 0
	paid_wave = 0
	paid_boss = 0
	guest = {"tokens": 0, "owned": {}, "lives": 0}
	shield = 0
	lives = 0
	gigakick = false
	chain = false
	for d in drones:
		if is_instance_valid(d):
			d.queue_free()
	drones.clear()
	if open:
		close()
	pending = 0.0


func _process(delta: float) -> void:
	if pending > 0.0 and not get_tree().paused:
		pending -= delta / maxf(Engine.time_scale, 0.05)
		if pending <= 0.0 and main.horde.mate:
			main.lan.shop_phase.rpc(true)
		elif pending <= 0.0 and main.mode == "evil" and not main.player.dead:
			show_shop()
	var t := ("T × %d\n" % tokens) if tokens > 0 else ""
	if shield > 0:
		t += tr("shield x%d") % shield + "\n"
	if lives > 0:
		t += tr("extra life x%d") % lives + "\n"
	if ammo != "":
		t += "%s  %d\n" % [tr(_entry(ammo).name), ammo_left]
	if item != "":
		t += "[%s] %s x%d\n" % [tr("item") if main.touch else "x", tr(_entry(item).name), item_uses]
	info.text = t
	info.visible = main.horde.waves and main.hud.visible
	_drones(delta)


func _entry(id: String) -> Dictionary:
	for e: Dictionary in POOL:
		if e.id == id:
			return e
	return {}


func _cost(e: Dictionary, level: int) -> int:
	return int(e.cost) + mini(level, 4)


func buy(id: String, expected: int, remote := false) -> bool:
	if not open or main.horde.replica or (ready_guest if remote else ready_local):
		return false
	if (remote and not main.horde.mate) or (main.mode == "lan" and id not in CORE):
		return false
	var e := _entry(id)
	var levels: Dictionary = guest.owned if remote else owned
	var level := int(levels.get(id, 0))
	if e.is_empty() or level != expected or level >= _limit(e):
		return false
	var price := _cost(e, level)
	if (guest.tokens if remote else tokens) < price:
		return false
	if remote:
		guest.tokens -= price
		guest.owned[id] = level + 1
		if id == "life":
			guest.lives += 1
		_stats(main.lan.remote, guest.owned)
	else:
		tokens -= price
		apply(id)
		main.sfx.play("coin", 0.0, 0.8)
		_page(0)
	if main.horde.mate:
		main.lan.sync_shop()
	return true


func _build() -> void:
	layer = CanvasLayer.new()
	layer.layer = 12
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	shop = Control.new()
	shop.theme = UI.palette
	shop.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop.visible = false
	layer.add_child(shop)
	var dim := ColorRect.new()
	dim.color = Color(UI.NIGHT.r, UI.NIGHT.g, UI.NIGHT.b, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	center.add_child(v)
	var title := UI.label("UPGRADE TIME!", 60, UI.YELLOW)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.pivot_offset = Vector2(300, 40)
	title.rotation_degrees = -2.0
	v.add_child(title)
	token_label = UI.label("", 24, UI.PAPER)
	token_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(token_label)
	cards = HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 26)
	v.add_child(cards)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	var prev := UI.button(Button.new(), UI.SKY, 24, 68)
	prev.text = "<"
	prev.pressed.connect(_page.bind(-1))
	row.add_child(prev)
	page_label = UI.label("", 23, UI.PAPER)
	page_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(page_label)
	var next := UI.button(Button.new(), UI.SKY, 24, 68)
	next.text = ">"
	next.pressed.connect(_page.bind(1))
	row.add_child(next)
	skip_btn = UI.button(Button.new(), UI.GREEN, 26, 320.0)
	skip_btn.text = "continue"
	skip_btn.pressed.connect(done)
	row.add_child(skip_btn)


func _amount(id: String, bonus: int) -> String:
	if id == "shells" and main.gun.weapon_id != "blaster":
		return "+%d%%" % roundi(100.0 * bonus / main.gun.BASE_PELLETS)
	return ("+%d" if id in ["tank", "vampire", "shells"] else "%+d%%") % bonus


func _description(e: Dictionary, have: int) -> String:
	var text: String = e.desc
	if main.gun.weapon_id != "blaster":
		if e.id == "shells":
			text = "Heavy attack damage (more recoil)"
		elif e.id == "slug":
			text = "Next 10 heavy attacks hit harder and knock enemies back"
	if not e.has("steps"):
		return text
	var next := mini(have + 1, _limit(e))
	var value := _amount(e.id, e.steps[next])
	if have > 0 and have < next:
		value = _amount(e.id, e.steps[have]) + " → " + value
	return tr(text) + "\n" + value


func _card(e: Dictionary) -> Button:
	var have := int(owned.get(e.id, 0))
	var price := _cost(e, have)
	var full := have >= _limit(e)
	var c: Color = UI.BLUE if e.kind == "stat" else (UI.ORANGE if e.kind == "ammo" else UI.PURPLE)
	if int(e.cost) > 1:
		c = UI.PINK
	var b := Button.new()
	b.custom_minimum_size = Vector2(286, 392)
	var page := UI.palette.get_stylebox("panel", "PanelContainer") as StyleBoxFlat
	var paper := page.bg_color
	var edge := Color("526182") if UI.dark else Color.WHITE
	b.add_theme_stylebox_override("normal", UI.box(paper, edge, 8, 18, 8, 0.0))
	b.add_theme_stylebox_override("hover", UI.box(paper, Color.WHITE, 8, 18, 18, 0.0))
	b.add_theme_stylebox_override("focus", UI.box(paper, Color.WHITE, 8, 18, 18, 0.0))
	b.add_theme_stylebox_override("pressed", UI.box(paper.darkened(0.05), edge, 8, 18, 3, 0.0))
	b.add_theme_stylebox_override("disabled", UI.box(paper.darkened(0.3), edge.darkened(0.15), 8, 18, 0, 0.0))
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	b.focus_entered.connect(func() -> void: UI.wobble(b, 1.04, -1.5))
	b.focus_exited.connect(func() -> void: UI.wobble(b, 1.0, 0.0))
	var head := Panel.new()
	var hs := UI.box(c, Color(1, 1, 1), 0, 12, 0, 0.0)
	hs.corner_radius_bottom_left = 0
	hs.corner_radius_bottom_right = 0
	head.add_theme_stylebox_override("panel", hs)
	head.position = Vector2(8, 8)
	head.size = Vector2(270, 160)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(head)
	var dots := Control.new()
	dots.set_anchors_preset(Control.PRESET_FULL_RECT)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.draw.connect(func() -> void:
		for y in range(12, int(dots.size.y) - 6, 14):
			for x in range(12, int(dots.size.x) - 12, 14):
				dots.draw_circle(Vector2(x + (7 if (y / 14) % 2 == 0 else 0), y), 2.2, c.darkened(0.18)))
	head.add_child(dots)
	var pic := Icons.new()
	pic.id = {"damage": "shells", "jump": "bunny", "reload": "trigger", "recharge": "dasher"}.get(e.id, e.id)
	pic.accent = c
	pic.position = Vector2(73, 14)
	pic.size = Vector2(140, 140)
	head.add_child(pic)
	var tag := UI.label({"stat": "upgrade", "ammo": "ammo", "item": "item"}[e.kind] as String, 17, UI.INK, false)
	var tag_box := PanelContainer.new()
	tag_box.add_theme_stylebox_override("panel", UI.sticker(UI.PAPER, 5.0, 4))
	tag_box.add_child(tag)
	tag_box.position = Vector2(12, 10)
	tag_box.rotation_degrees = -6.0
	tag_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(tag_box)
	var v := VBoxContainer.new()
	v.position = Vector2(18, 178)
	v.size = Vector2(250, 200)
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var nm := UI.pen(e.name, 26)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size.x = 250
	v.add_child(nm)
	var desc := UI.pen(_description(e, have), 19, 0.8)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 250
	v.add_child(desc)
	var level := UI.pen(tr("Level %d/%d") % [have, _limit(e)], 20)
	level.position = Vector2(20, 342)
	b.add_child(level)
	var price_tag := UI.label("MAX" if full else "%d T" % price, 24, UI.YELLOW if tokens >= price or full else UI.RED)
	price_tag.position = Vector2(190, 337)
	b.add_child(price_tag)
	b.disabled = full or ready_local
	b.pressed.connect(func() -> void:
		if tokens < price:
			UI.wobble(b, 0.96, 3.0)
		elif main.horde.replica:
			main.lan.purchase.rpc_id(1, e.id, have)
		else:
			buy(e.id, have))
	return b


func _page(step: int) -> void:
	var offers := CORE.duplicate()
	if main.mode != "lan":
		for e: Dictionary in POOL:
			if e.id not in CORE:
				offers.append(e.id)
	var pages := ceili(offers.size() / 3.0)
	page = posmod(page + step, pages)
	page_label.text = "%d / %d" % [page + 1, pages]
	var focus := get_viewport().gui_get_focus_owner()
	var index := focus.get_index() if focus and focus.get_parent() == cards else -1
	for c in cards.get_children():
		cards.remove_child(c)
		c.queue_free()
	for id in offers.slice(page * 3, page * 3 + 3):
		cards.add_child(_card(_entry(id)))
	if index >= 0:
		var b := cards.get_child(mini(index, cards.get_child_count() - 1)) as Button
		if b.disabled:
			skip_btn.grab_focus()
		else:
			b.grab_focus()
	_refresh()


func show_shop() -> void:
	if open:
		return
	pending = 0.0
	page = 0
	ready_local = false
	ready_guest = false
	skip_btn.disabled = false
	_page(0)
	open = true
	UI.panel(shop, true)
	var i := 0
	for cd in cards.get_children():
		UI.pop_in(cd, 0.08 * i)
		i += 1
	get_tree().paused = true
	if not main.touch and not main.vr_on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.sfx.play("ach")
	if not main.menu.opened:
		skip_btn.grab_focus()


func _refresh() -> void:
	token_label.text = tr("tokens: %d  ·  they only last this run") % tokens
	skip_btn.text = "Waiting for teammate…" if ready_local else ("continue" if tokens == 0 else "save tokens for later")


func done() -> void:
	if main.mode != "lan":
		close()
		return
	ready_local = true
	_page(0)
	skip_btn.disabled = true
	if main.horde.replica:
		main.lan.shop_done.rpc_id(1)
	elif ready_guest:
		main.lan.shop_phase.rpc(false)


func close() -> void:
	open = false
	UI.panel(shop, false)
	get_tree().paused = false
	if not main.touch and not main.vr_on and main.mode != "title" and not main.menu.opened:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func apply(id: String, restoring := false) -> void:
	owned[id] = int(owned.get(id, 0)) + 1
	var p: Node = main.player
	var g: Node = main.gun
	match id:
		"sprinter", "tank", "damage", "jump", "recharge", "reload", "vampire":
			_stats(p, owned)
		"dasher":
			p.STAMINA_MAX += 1.0
			p.stamina = p.STAMINA_MAX
		"bunny":
			p.MAX_AIR_JUMPS += 1
		"trigger":
			g.RATE = base.rate / _mult(id, owned)
		"boots":
			var boost := _mult(id, owned)
			g.KICK_POWER = base.kp * boost
			g.KICK_CD = base.kcd / boost
		"rope":
			g.HOOK_RANGE = base.hook * _mult(id, owned)
		"pyro":
			main.horde.boom_mul = _mult(id, owned)
		"midas":
			main.coins.dmg_mul = _mult(id, owned)
		"shells":
			var extra := _bonus(id, owned)
			g.PELLETS = base.pel + extra
			g.ALT_PUSH = base.push * (1.0 + extra * 0.05)
		"shield":
			shield += 3
		"boom", "bounce":
			ammo = id
			ammo_left = 40
		"slug":
			ammo = id
			ammo_left = 10
		"nuke":
			item = "nuke"
			item_uses = 1
		"nukes":
			item = "nuke"
			item_uses = 3
		"slowmo":
			item = "slowmo"
			item_uses = 3
		"life":
			lives += 1
		"drone":
			_add_drone()
		"gigakick":
			gigakick = true
		"chain":
			chain = true
	if not restoring:
		bought.emit(id)


func use_item() -> void:
	if item == "" or item_uses <= 0 or main.player.dead:
		return
	item_uses -= 1
	var p: CharacterBody3D = main.player
	match item:
		"nuke":
			main.horde.explode(p.global_position + Vector3.UP, 26.0, 2.0)
			main.impact(90)
			main.screen_flash(Color(1.0, 0.95, 0.8), 0.6)
		"slowmo":
			main.slowmo(4000)
	if item_uses <= 0:
		item = ""


func block_hit() -> bool:
	if shield > 0:
		shield -= 1
		main.fx.burst(main.player.global_position + Vector3.UP, Color(0.5, 0.9, 1.0), 20, 8.0, 0.12, 0.4)
		main.screen_flash(Color(0.5, 0.9, 1.0), 0.2)
		return true
	return false


func revive(p: CharacterBody3D) -> void:
	if not main.horde.waves or (guest.lives if p.proxy else lives) <= 0:
		return
	if p.proxy:
		guest.lives -= 1
	else:
		lives -= 1
	p.hp = p.HP_MAX
	main.fx.shockwave(p.global_position, 12.0)
	main.hud.add_float(p.global_position + Vector3.UP * 3.0, "EXTRA LIFE!", Color(0.5, 1.0, 0.6), 40)
	if main.horde.mate:
		main.lan.sync_shop()
	else:
		main.horde.explode(p.global_position + Vector3.UP, 10.0, 1.2)
		main.slowmo(900)


func ammo_for(alt: bool) -> String:
	if ammo == "" or ammo_left <= 0:
		return ""
	if ammo == "slug" and not alt:
		return ""
	if ammo != "slug" and alt:
		return ""
	ammo_left -= 1
	var kind := ammo
	if ammo_left <= 0:
		ammo = ""
	return kind


func after_shot(kind: String, end: Vector3, hit: Array, from: Vector3) -> void:
	var g: Node = main.gun
	if kind == "boom":
		main.horde.explode(end, 3.6, 0.6)
	if kind == "bounce" or chain:
		var jumps := 2 if chain else 1
		var done: Array = hit.duplicate()
		var at := end
		for i in jumps:
			var best: Node3D = null
			var bd := 22.0
			for e in main.horde.alive:
				if e.dead or done.has(e):
					continue
				var d := at.distance_to(e.global_position + Vector3.UP)
				if d < bd:
					bd = d
					best = e
			if best == null:
				break
			var to: Vector3 = best.global_position + Vector3.UP * float(best.info.scale)
			main.fx.tracer(at, to, true, Color(0.6, 0.95, 1.0), 0.05)
			best.hit(1.0, (to - at).normalized() * 3.0, false, "shot")
			done.append(best)
			at = to


func _add_drone() -> void:
	var d := Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.3, 0.5)
	mi.mesh = bm
	mi.material_override = preload("res://look.gd").flat()
	d.add_child(mi)
	preload("res://look.gd").paint(mi, Color(0.75, 0.55, 1.0), 1.2)
	var rotor := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(1.1, 0.04, 0.12)
	rotor.mesh = rm
	rotor.position.y = 0.22
	rotor.material_override = preload("res://look.gd").flat()
	rotor.name = "rotor"
	d.add_child(rotor)
	preload("res://look.gd").paint(rotor, Color(1, 1, 1))
	d.set_meta("cd", 0.5)
	d.set_meta("phase", drones.size() * 2.1)
	main.view.add_child(d)
	d.global_position = main.player.global_position + Vector3.UP * 3.0
	drones.append(d)


func _drones(delta: float) -> void:
	if drones.is_empty() or get_tree().paused:
		return
	var p: CharacterBody3D = main.player
	var space := p.get_world_3d().direct_space_state
	var t := Time.get_ticks_msec() * 0.001
	for d in drones:
		var ph: float = d.get_meta("phase")
		var want := p.global_position + Vector3(cos(t * 1.3 + ph) * 2.2, 3.0 + sin(t * 2.0 + ph) * 0.3, sin(t * 1.3 + ph) * 2.2)
		d.global_position = d.global_position.lerp(want, 1.0 - exp(-6.0 * delta))
		(d.get_node("rotor") as Node3D).rotation.y += delta * 30.0
		var cd: float = float(d.get_meta("cd")) - delta
		if cd <= 0.0 and not p.dead:
			cd = 0.55
			var best: Node3D = null
			var bd := 55.0
			for e in main.horde.alive:
				if e.dead:
					continue
				var to: Vector3 = e.global_position + Vector3.UP * float(e.info.scale)
				var dist := d.global_position.distance_to(to)
				if dist < bd and space.intersect_ray(PhysicsRayQueryParameters3D.create(d.global_position, to, 1)).is_empty():
					bd = dist
					best = e
			if best:
				var to: Vector3 = best.global_position + Vector3.UP * float(best.info.scale)
				main.fx.tracer(d.global_position, to, false, Color(0.8, 0.6, 1.0), 0.04)
				best.hit(1.0, (to - d.global_position).normalized() * 2.0, false, "shot")
				main.sfx.play("shot", -6.0, 1.5)
		d.set_meta("cd", cd)
