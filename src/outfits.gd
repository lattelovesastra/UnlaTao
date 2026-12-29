extends RefCounted

const PATH := "user://outfits.cfg"
const PARTS := {"head": "Голова", "arms": "Руки", "shirt": "Майка", "pants": "Брюки", "eyes": "Глаза"}
const SLOTS := {"hat": "Голова", "face": "Лицо", "neck": "Шея", "back": "Спина"}
const GEAR := {
	"hat": {"": "Снять", "cap": "Кепка", "ears": "Ушки", "crown": "Корона", "hat": "Цилиндр", "halo": "Нимб", "horns": "Рожки"},
	"face": {"": "Снять", "shades": "Очки", "visor": "Визор", "mask": "Маска", "patch": "Повязка", "mono": "Монокль", "stache": "Усы"},
	"neck": {"": "Снять", "scarf": "Шарф", "bow": "Бабочка", "tie": "Галстук", "chain": "Цепь", "gem": "Алмаз", "phones": "Биты"},
	"back": {"": "Снять", "pack": "Рюкзак", "wings": "Крылья", "jet": "Джетпак", "blade": "Меч", "board": "Скейт", "cape": "Плащ"},
}
const BASE := {
	"name": "Классика", "head": Color("090809"), "arms": Color("090809"), "eyes": Color("e6e0cc"),
	"shirt": Color("090809"), "pants": Color("090809"),
	"hat": "", "hat_color": Color("fc614c"), "face": "", "face_color": Color("273252"),
	"neck": "", "neck_color": Color("ffce46"), "back": "", "back_color": Color("48b0ea"),
}
const PRESETS := [
	{},
	{"name": "Курьер", "head": Color("ffce46"), "arms": Color("ffce46"), "eyes": Color("222036"),
	"shirt": Color("4790ff"), "pants": Color("273252"), "hat": "cap", "back": "pack",
	"back_color": Color("fc614c"), "face": "shades"},
	{"name": "Неон", "shirt": Color("5849aa"), "eyes": Color("6cfbee"), "face": "visor",
	"face_color": Color("6cfbee"), "back": "jet", "back_color": Color("a186ff")},
	{"name": "Зефир", "head": Color("fff0d9"), "arms": Color("fff0d9"), "eyes": Color("222036"),
	"shirt": Color("f582aa"), "pants": Color("613d71"), "hat": "ears", "hat_color": Color("613d71"),
	"back": "wings", "back_color": Color("fff0d9"), "neck": "bow", "neck_color": Color("9b3853")},
	{"name": "Монарх", "shirt": Color("9b3853"), "hat": "crown", "hat_color": Color("ffce46"),
	"back": "blade", "back_color": Color("ffce46"), "neck": "chain"},
]

var items: Array[Dictionary] = []
var active := 0


func _init() -> void:
	for preset: Dictionary in PRESETS:
		items.append(BASE.merged(preset, true))
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	var saved: Variant = file.get_value("wardrobe", "items", [])
	if saved is Array:
		for raw: Variant in saved:
			if not raw is Dictionary or not raw.get("name") is String:
				continue
			var label: String = raw.name.strip_edges().left(20)
			if label.is_empty() or find_name(label) >= 0:
				continue
			var item := appearance(raw)
			item.name = label
			items.append(item)
	active = maxi(0, find_name(str(file.get_value("wardrobe", "active", ""))))


static func appearance(raw: Dictionary) -> Dictionary:
	var item := BASE.duplicate()
	for key: String in BASE:
		var value: Variant = raw.get(key)
		if BASE[key] is Color and value is Color:
			item[key] = value.clamp()
			item[key].a = 1.0
		elif GEAR.has(key) and value is String and GEAR[key].has(value):
			item[key] = value
	return item


func find_name(label: String) -> int:
	for i in items.size():
		if label.nocasecmp_to(items[i].name) == 0:
			return i
	return -1


func _commit(next: Array[Dictionary], index: int) -> String:
	var file := ConfigFile.new()
	file.set_value("wardrobe", "items", next.slice(PRESETS.size()))
	file.set_value("wardrobe", "active", next[index].name)
	var tmp := ProjectSettings.globalize_path(PATH + ".tmp")
	if file.save(tmp) != OK or DirAccess.rename_absolute(tmp, ProjectSettings.globalize_path(PATH)) != OK:
		return "Не удалось записать скины на диск"
	items = next
	active = index
	return ""


func equip(index: int) -> String:
	return _commit(items, index)


func store(draft: Dictionary, index: int) -> String:
	var label: String = draft.name.strip_edges()
	if label.is_empty() or label.length() > 20:
		return "Введи название: от 1 до 20 знаков"
	var found := find_name(label)
	if found >= 0 and found != index:
		return "Такое название уже есть"
	var next := items.duplicate()
	var item := draft.duplicate()
	item.name = label
	if index == -1:
		index = next.size()
		next.append(item)
	elif index >= PRESETS.size() and index < next.size():
		next[index] = item
	else:
		return "Этот скин можно только скопировать"
	return _commit(next, index)


func remove(index: int) -> String:
	if index < PRESETS.size() or index >= items.size():
		return "Этот скин нельзя удалить"
	var next := items.duplicate()
	next.remove_at(index)
	return _commit(next, 0 if active == index else active - int(index < active))
