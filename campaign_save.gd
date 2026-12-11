extends RefCounted
## Saves a whole strategic turn, including a battle that still awaits settlement.

const World = preload("res://world.gd")
const Battle = preload("res://battle.gd")
const Slot = preload("res://life/save_slot.gd")
const WORLD_FIELDS := [
	"owner", "soldiers", "fields", "stores", "month", "player", "child_age",
	"training", "appointed", "married", "births", "marriage_month", "log_text", "merits", "army"
]
const BATTLE_FIELDS := [
	"source", "target", "cavalry_charge", "round_no", "friendly", "hostile",
	"control_points", "last_report", "enemy_lane", "done", "won", "withdrawn"
]

var slot: Slot
var message := ""
var _loaded: World

func _init(file_path := "user://campaign.save") -> void:
	slot = Slot.new(file_path)

func available() -> bool:
	return slot.available()

func _capture(subject: RefCounted, fields: Array) -> Dictionary:
	var data := {}
	for field in fields:
		data[field] = subject.get(field)
	return data.duplicate(true)

func snapshot(world: World) -> Dictionary:
	var data := _capture(world, WORLD_FIELDS)
	data.version = 2
	data.grain_campaign = world.grain_campaign.duplicate(true)
	data.battle = _capture(world.battle, BATTLE_FIELDS) if world.battle != null else {}
	return data

func save_world(world: World) -> bool:
	var saved := slot.write(snapshot(world))
	message = "战役已保存" if saved else "战役存档写入失败"
	return saved

func load_world() -> World:
	_loaded = null
	message = slot.read_into(self)
	return _loaded

func _in_range(value: Variant, minimum: int, maximum: int) -> bool:
	return value is int and value >= minimum and value <= maximum

func _int_array(value: Variant, count: int, minimum: int, maximum := 9223372036854775807) -> bool:
	if not value is Array or value.size() != count:
		return false
	for item in value:
		if not _in_range(item, minimum, maximum):
			return false
	return true

func _valid_world(data: Dictionary) -> bool:
	if not data.has_all(WORLD_FIELDS) or not data.get("battle") is Dictionary:
		return false
	if not _in_range(data.player, 0, 1) or not _int_array(data.owner, World.NAMES.size(), -1, 1):
		return false
	for field in ["soldiers", "fields", "stores"]:
		if not _int_array(data[field], World.NAMES.size(), 0):
			return false
	for field in ["month", "child_age", "training", "births"]:
		if not data[field] is int or data[field] < 0:
			return false
	if not _int_array(data.merits, World.LEADERS.size(), 0):
		return false
	if not data.appointed is bool or not data.married is bool or not data.log_text is String:
		return false
	if not _in_range(data.marriage_month, -1, data.month):
		return false
	return data.army is Dictionary

func _valid_army(data: Dictionary, world: World) -> bool:
	var army: Dictionary = data.army
	if army.is_empty():
		return data.battle.is_empty()
	if not army.has_all(["route", "step", "leader", "force", "grain", "origin"]):
		return false
	if not army.route is Array or army.route.size() < 2 or army.route.size() > World.NAMES.size():
		return false
	if not _int_array(army.route, army.route.size(), 0, World.NAMES.size() - 1):
		return false
	var seen := {}
	for i in army.route.size():
		var city: int = army.route[i]
		if seen.has(city) or (i > 0 and not world.adjacent(army.route[i - 1], city)):
			return false
		seen[city] = true
	if not _in_range(army.leader, 0, World.LEADERS.size() - 1) or not _in_range(army.origin, 0, World.NAMES.size() - 1):
		return false
	if army.origin != army.route.front() or not army.force is int or army.force < 1 or not army.grain is int or army.grain < 0:
		return false
	var last_step: int = army.route.size() - 1
	if not _in_range(army.step, 0, last_step):
		return false
	# The map draws a next road for every army that has not reached battle.
	return (army.step == last_step) == (not data.battle.is_empty())

func _valid_battle(data: Dictionary) -> bool:
	var b: Dictionary = data.battle
	if b.is_empty():
		return true
	if not b.has_all(BATTLE_FIELDS) or not _in_range(b.round_no, 1, 5) or not _in_range(b.enemy_lane, 0, 2):
		return false
	if not _in_range(b.source, 0, World.NAMES.size() - 1) or b.source != data.army.origin:
		return false
	if not _in_range(b.target, 0, World.NAMES.size() - 1) or b.target != data.army.route.back():
		return false
	if not _int_array(b.friendly, 3, 0) or not _int_array(b.hostile, 3, 0) or not _int_array(b.control_points, 3, -5, 6):
		return false
	# A raid starts the centre one point ahead before the five ordinary rounds.
	if b.control_points[0] > 5 or b.control_points[2] > 5 or (b.control_points[1] > 5 and not data.army.has("raid")):
		return false
	for key in ["cavalry_charge", "done", "won", "withdrawn"]:
		if not b[key] is bool:
			return false
	if (b.won or b.withdrawn) and not b.done:
		return false
	return b.last_report is String and not (b.won and b.withdrawn)

func restore(data: Dictionary) -> bool:
	_loaded = world_from(data)
	return _loaded != null

func world_from(data: Dictionary) -> World:
	if not _in_range(data.get("version"), 1, 2) or not _valid_world(data):
		return null
	var world := World.new()
	if not _valid_army(data, world) or not _valid_battle(data):
		return null
	for field in WORLD_FIELDS:
		var value: Variant = data[field]
		world.set(field, value.duplicate(true) if value is Array or value is Dictionary else value)
	var grain: Variant = {} if data.version == 1 else data.get("grain_campaign")
	if not grain is Dictionary or not world.valid_grain_campaign(grain):
		return null
	world.grain_campaign = grain.duplicate(true)
	if not data.battle.is_empty():
		var battle := Battle.new()
		for field in BATTLE_FIELDS:
			var value: Variant = data.battle[field]
			if value is Array:
				# friendly and hostile are typed arrays in the simulation.
				battle.get(field).assign(value)
			else:
				battle.set(field, value)
		world.battle = battle
	return world
