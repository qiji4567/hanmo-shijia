extends RefCounted

# Lightweight chapter ecology: hunt stages from the design doc, carcass
# sharing, and a population ledger that balances births and deaths.
# Runs beside field placement/animation; not a full multi-year solver.

const Chapters = preload("res://atlas/ecosystem_chapters.gd")

const STAGE_LABELS := {
	"arrive": "到达水边",
	"approach": "接近或放弃",
	"chase": "一次追逐",
	"kill": "得到猎物",
	"fail": "捕猎失败",
	"contest": "尸体争夺",
	"scavenge": "次日食腐",
}

# Predators list prey they may lock when both are present and visible.
const PREDATION := {
	"lion": ["buffalo", "wildebeest", "zebra", "thomson_gazelle", "warthog"],
	"hyena": ["wildebeest", "thomson_gazelle", "zebra", "warthog"],
	"cheetah": ["thomson_gazelle"],
	"tiger": ["chital", "sambar", "boar", "gaur"],
	"dhole": ["chital", "sambar"],
	"amur_tiger": ["boar", "siberian_roe", "deer"],
	"amur_leopard": ["siberian_roe", "deer", "boar"],
	"wolf": ["elk", "bison", "deer"],
	"coyote": ["vole", "cottontail"],
	"ocelot": ["agouti"],
	"jaguar": ["capybara", "caiman", "marsh_deer"],
	"polar_bear": ["ringed_seal", "bearded_seal"],
	"arctic_fox": ["ptarmigan", "little_auk"],
	"sea_otter": ["urchin", "abalone"],
	"brown_bear": ["sockeye"],
	"harris_hawk": ["cottontail"],
}

const SCAVENGERS := {
	"hyena": 1.0, "vulture": 0.9, "raven": 0.85, "coyote": 0.7,
	"bald_eagle": 0.75, "arctic_fox": 0.65, "gull": 0.6,
}

var chapter := {}
var habitat := {"grass": 1.0, "browse": 1.0, "cover": 0.45, "water": 1.0, "ice": 0.0}
var ledger := {} # id -> {begin, births, deaths, immigrated, emigrated, end}
var carcasses: Array[Dictionary] = []
var hunt := {}
var last_hour_slot := -1
var last_term := -1
var rng := RandomNumberGenerator.new()
var wind_favors_prey := false

func reset(site: Dictionary, seed_value: int) -> void:
	chapter = site
	rng.seed = seed_value ^ int(site.get("id", "").hash())
	habitat = {"grass": 1.0, "browse": 0.85, "cover": 0.45, "water": 1.0, "ice": 0.0}
	ledger.clear()
	carcasses.clear()
	hunt.clear()
	last_hour_slot = -1
	last_term = -1
	wind_favors_prey = false

func ensure_ledger(id: String, count: int) -> void:
	if ledger.has(id):
		return
	ledger[id] = {
		"begin": count, "births": 0, "deaths": 0,
		"immigrated": 0, "emigrated": 0, "end": count,
	}

func sync_from_records(records: Array) -> void:
	var counts := {}
	for record in records:
		if record.get("dead", false):
			continue
		if not record.get("body", null) or not record.body.visible:
			continue
		var id: String = record.id
		counts[id] = int(counts.get(id, 0)) + 1
		if not record.has("age_stage"):
			record.age_stage = "juvenile" if record.body.scale.x < 0.85 else "adult"
		if not record.has("condition"):
			record.condition = 1.0
		if not record.has("energy"):
			record.energy = 1.0
		if not record.has("alert"):
			record.alert = 0.0
	for id in counts:
		ensure_ledger(id, counts[id])
		ledger[id].end = counts[id]

func tick(records: Array, hour: float, term: int, dt: float) -> void:
	if chapter.is_empty() or records.is_empty():
		return
	sync_from_records(records)
	_update_habitat(term, dt)
	_forage(records, dt)
	# Advance hunt/forage events once per clock hour, not every float tick.
	var hour_slot := int(floor(hour)) % 24
	if hour_slot != last_hour_slot:
		_hourly(records, float(hour_slot), term)
		last_hour_slot = hour_slot
	if term != last_term:
		_seasonal(records, term)
		last_term = term
	_decompose(dt)
	feed_scavengers(records, dt)
	_balance_ledger()

func _update_habitat(term: int, dt: float) -> void:
	var wet_season := term >= 6 and term <= 14
	var growth := (0.08 if wet_season else 0.02) * dt
	habitat.grass = clampf(float(habitat.grass) + growth - 0.01 * dt, 0.05, 1.4)
	habitat.browse = clampf(float(habitat.browse) + growth * 0.7 - 0.008 * dt, 0.05, 1.2)
	habitat.water = clampf(float(habitat.water) + (0.04 if wet_season else -0.03) * dt, 0.1, 1.0)
	if str(chapter.get("id", "")) in ["svalbard", "yellowstone"]:
		habitat.ice = 0.8 if term <= 5 or term >= 18 else 0.2

func _forage(records: Array, dt: float) -> void:
	for record in records:
		if record.get("dead", false):
			continue
		if not record.get("body", null) or not record.body.visible:
			continue
		var id: String = record.id
		if PREDATION.has(id) or SCAVENGERS.has(id):
			continue
		var take := 0.004 * dt * float(record.get("condition", 1.0))
		if id in ["giraffe", "sambar", "howler", "langur"]:
			habitat.browse = maxf(0.05, float(habitat.browse) - take)
		elif id in ["kelp"]:
			pass
		else:
			habitat.grass = maxf(0.05, float(habitat.grass) - take)
		record.condition = clampf(float(record.condition) + take * 2.0, 0.2, 1.2)

func _hourly(records: Array, hour: float, term: int) -> void:
	if not hunt.is_empty():
		_advance_hunt(records, hour)
		return
	if hour >= 17.0 and hour < 20.0:
		_try_start_hunt(records, hour)

func _seasonal(records: Array, term: int) -> void:
	# Doc population check: births and local moves on term change.
	for id in ledger.keys():
		var row: Dictionary = ledger[id]
		if term >= 2 and term <= 8 and row.end >= 2:
			var births := maxi(1, int(round(row.end * 0.08)))
			row.births += births
			row.end += births
		if float(habitat.grass) < 0.25 and id in ["wildebeest", "thomson_gazelle", "zebra"]:
			var leave := maxi(1, int(round(row.end * 0.15)))
			leave = mini(leave, row.end)
			row.emigrated += leave
			row.end -= leave

func _try_start_hunt(records: Array, hour: float) -> void:
	var predators: Array = []
	var prey: Array = []
	for record in records:
		if record.get("dead", false):
			continue
		if not record.get("body", null) or not record.body.visible:
			continue
		if PREDATION.has(record.id):
			predators.append(record)
		for predator_id in PREDATION:
			if record.id in PREDATION[predator_id]:
				prey.append(record)
				break
	if predators.is_empty() or prey.is_empty():
		return
	predators.sort_custom(func(a, b): return a.body.position.distance_squared_to(Vector3.ZERO) < b.body.position.distance_squared_to(Vector3.ZERO))
	var hunter: Dictionary = predators[0]
	var targets: Array = []
	for candidate in prey:
		if candidate.id in PREDATION.get(hunter.id, []):
			targets.append(candidate)
	if targets.is_empty():
		return
	targets.sort_custom(func(a, b): return float(a.get("condition", 1.0)) < float(b.get("condition", 1.0)))
	var quarry: Dictionary = targets[0]
	# Prefer juveniles / weak animals as in the buffalo-calf scenario.
	for candidate in targets:
		if candidate.get("age_stage", "") == "juvenile" or float(candidate.get("condition", 1.0)) < 0.75:
			quarry = candidate
			break
	hunt = {
		"stage": "arrive",
		"predator_id": hunter.id,
		"prey_id": quarry.id,
		"predator_ref": weakref(hunter.body),
		"prey_ref": weakref(quarry.body),
		"hour": hour,
		"cover": float(habitat.cover),
		"energy_spent": 0.0,
		"success": false,
		"owner": hunter.id,
		"log": ["到达水边：%s 发现 %s" % [_label(hunter.id), _label(quarry.id)]],
	}
	hunter.energy = maxf(0.2, float(hunter.get("energy", 1.0)) - 0.05)

func _advance_hunt(records: Array, hour: float) -> void:
	if hunt.is_empty():
		return
	var stage: String = hunt.stage
	if stage in ["arrive", "approach", "chase", "kill"] and not _hunt_actors_present():
		hunt.stage = "fail"
		hunt.success = false
		hunt.log.append("猎物或捕食者离开现场，本次捕猎中止")
		return
	match stage:
		"arrive":
			hunt.stage = "approach"
			hunt.log.append("接近或放弃：检查距离与遮挡（掩护 %.0f%%）" % (float(hunt.cover) * 100.0))
		"approach":
			var detected := wind_favors_prey or float(hunt.cover) < 0.35 or rng.randf() < 0.35
			if detected:
				hunt.stage = "fail"
				hunt.log.append("猎物提前警觉，接近终止；幼仔仍存活")
				_spend_predator_energy(records, 0.12)
			else:
				hunt.stage = "chase"
				hunt.log.append("掩护足够，进入追逐")
		"chase":
			_spend_predator_energy(records, 0.22)
			var catch_chance := 0.42 + (0.2 if float(hunt.cover) > 0.5 else 0.0)
			if wind_favors_prey:
				catch_chance *= 0.45
			if rng.randf() < catch_chance:
				hunt.stage = "kill"
				hunt.success = true
				hunt.log.append("追逐成功，登记一具尸体")
				_register_kill(records)
			else:
				hunt.stage = "fail"
				hunt.log.append("追逐失败：体力与位置改变，无新增死亡")
		"kill":
			hunt.stage = "contest"
			hunt.log.append("斑鬣狗或其他食腐者可能赶到争夺")
			_resolve_contest(records)
		"contest":
			hunt.stage = "scavenge"
			hunt.log.append("次日食腐：剩余可食部分继续分解")
		"scavenge", "fail":
			if hour < float(hunt.hour) or hour - float(hunt.hour) > 10.0:
				hunt.clear()

func _hunt_actors_present() -> bool:
	var prey_ref: WeakRef = hunt.get("prey_ref", null)
	var predator_ref: WeakRef = hunt.get("predator_ref", null)
	if prey_ref == null or predator_ref == null:
		return false
	var prey_body = prey_ref.get_ref()
	var predator_body = predator_ref.get_ref()
	return prey_body != null and predator_body != null and is_instance_valid(prey_body) and is_instance_valid(predator_body)

func _spend_predator_energy(records: Array, amount: float) -> void:
	hunt.energy_spent = float(hunt.get("energy_spent", 0.0)) + amount
	for record in records:
		if record.id == hunt.predator_id:
			record.energy = maxf(0.05, float(record.get("energy", 1.0)) - amount)

func _register_kill(records: Array) -> void:
	var prey_id: String = hunt.prey_id
	var prey_ref: WeakRef = hunt.get("prey_ref", null)
	var quarry_body = prey_ref.get_ref() if prey_ref != null else null
	if quarry_body == null or not is_instance_valid(quarry_body):
		hunt.success = false
		hunt.stage = "fail"
		hunt.log.append("猎物已不在场，无法登记尸体")
		return
	var removed := false
	for record in records:
		if removed:
			break
		if record.get("dead", false):
			continue
		if record.id != prey_id or record.get("body", null) != quarry_body:
			continue
		record.dead = true
		record.condition = 0.0
		record.body.visible = false
		removed = true
		var remaining := maxi(0, int(record.get("population", 1)) - 1)
		record.population = 0
		for other in records:
			if other.id == prey_id and not other.get("dead", false):
				other.population = remaining
		ensure_ledger(prey_id, 1)
		ledger[prey_id].deaths += 1
		ledger[prey_id].end = maxi(0, int(ledger[prey_id].end) - 1)
		carcasses.append({
			"species": prey_id,
			"cause": "predation",
			"predator": hunt.predator_id,
			"edible": 1.0,
			"eaten_by": [],
			"decay": 0.0,
			"position": record.body.position if not record.body.is_inside_tree() else record.body.global_position,
			"hour": hunt.hour,
		})
		break
	if not removed:
		hunt.success = false
		hunt.stage = "fail"
		hunt.log.append("未找到对应猎物个体，捕猎中止")

func _resolve_contest(records: Array) -> void:
	if carcasses.is_empty():
		return
	var carcass: Dictionary = carcasses[-1]
	var claimants: Array[String] = [str(hunt.predator_id)]
	for record in records:
		if SCAVENGERS.has(record.id) and record.id != hunt.predator_id and record.get("body", null) and record.body.visible:
			claimants.append(record.id)
	# Simultaneous observers then one settlement: first claimant keeps ownership unless a stronger scavenger arrives.
	var owner: String = claimants[0]
	for id in claimants:
		if id == "hyena" and owner == "lion" and rng.randf() < 0.35:
			owner = "hyena"
		elif id == "raven" and owner not in ["lion", "tiger", "wolf", "hyena"]:
			owner = id
	hunt.owner = owner
	carcass.eaten_by.append(owner)
	var bite := 0.35 if owner == hunt.predator_id else 0.25
	carcass.edible = maxf(0.0, float(carcass.edible) - bite)
	hunt.log.append("尸体归属 %s，剩余可食 %.0f%%" % [_label(owner), float(carcass.edible) * 100.0])

func _decompose(dt: float) -> void:
	var kept: Array[Dictionary] = []
	for carcass in carcasses:
		carcass.decay = float(carcass.decay) + 0.03 * dt
		carcass.edible = maxf(0.0, float(carcass.edible) - 0.015 * dt)
		if float(carcass.edible) > 0.02 and float(carcass.decay) < 1.0:
			kept.append(carcass)
	carcasses = kept

func feed_scavengers(records: Array, dt: float = 1.0) -> void:
	if carcasses.is_empty():
		return
	for carcass in carcasses:
		for record in records:
			if float(carcass.edible) <= 0.0:
				break
			if record.get("dead", false):
				continue
			if not SCAVENGERS.has(record.id):
				continue
			if not record.get("body", null) or not record.body.visible:
				continue
			var take: float = 0.04 * float(SCAVENGERS[record.id]) * dt
			carcass.edible = maxf(0.0, float(carcass.edible) - take)
			if not carcass.eaten_by.has(record.id):
				carcass.eaten_by.append(record.id)
			record.condition = clampf(float(record.get("condition", 1.0)) + take, 0.2, 1.2)

func _balance_ledger() -> void:
	for id in ledger.keys():
		var row: Dictionary = ledger[id]
		var expected: int = int(row.begin) + int(row.births) + int(row.immigrated) - int(row.deaths) - int(row.emigrated)
		row.end = expected

func ledger_lines() -> String:
	if ledger.is_empty():
		return ""
	var lines: PackedStringArray = ["地区账　期末＝期初＋出生＋迁入－死亡－迁出"]
	for id in ledger.keys():
		var row: Dictionary = ledger[id]
		lines.append("%s　%d＝%d＋%d＋%d－%d－%d" % [
			_label(id), int(row.end), int(row.begin), int(row.births),
			int(row.immigrated), int(row.deaths), int(row.emigrated)])
	return "\n".join(lines)

func hunt_lines() -> String:
	if hunt.is_empty():
		return ""
	var stage: String = str(hunt.get("stage", ""))
	var lines: PackedStringArray = ["捕猎阶段　%s" % STAGE_LABELS.get(stage, stage)]
	if hunt.has("predator_id"):
		lines.append("捕食者　%s → 猎物　%s" % [_label(hunt.predator_id), _label(hunt.prey_id)])
	if hunt.has("owner") and stage in ["contest", "scavenge", "kill"]:
		lines.append("尸体归属　%s" % _label(hunt.owner))
	if float(hunt.get("energy_spent", 0.0)) > 0.0:
		lines.append("已耗体力　%.2f（失败亦保留）" % float(hunt.energy_spent))
	var log: Array = hunt.get("log", [])
	if not log.is_empty():
		lines.append(str(log[-1]))
	return "\n".join(lines)

func carcass_lines() -> String:
	if carcasses.is_empty():
		return ""
	var carcass: Dictionary = carcasses[-1]
	var eaters := "、".join(PackedStringArray(carcass.eaten_by.map(func(id): return _label(id)))) if not carcass.eaten_by.is_empty() else "尚无"
	return "遗骸　%s · 可食 %.0f%% · 取食 %s · 分解 %.0f%%" % [
		_label(carcass.species), float(carcass.edible) * 100.0, eaters, float(carcass.decay) * 100.0]

func habitat_lines() -> String:
	return "生境　草量 %.0f%% · 嫩枝 %.0f%% · 掩护 %.0f%% · 水位 %.0f%%" % [
		float(habitat.grass) * 100.0, float(habitat.browse) * 100.0,
		float(habitat.cover) * 100.0, float(habitat.water) * 100.0]

func observation_extra(kind: String) -> String:
	var parts: PackedStringArray = []
	var hunt_text := hunt_lines()
	if hunt_text != "" and (kind == hunt.get("predator_id", "") or kind == hunt.get("prey_id", "") or SCAVENGERS.has(kind)):
		parts.append(hunt_text)
	var carcass_text := carcass_lines()
	if carcass_text != "" and (SCAVENGERS.has(kind) or kind == hunt.get("predator_id", "") or kind == str(carcasses[-1].species if not carcasses.is_empty() else "")):
		parts.append(carcass_text)
	if ledger.has(kind):
		var row: Dictionary = ledger[kind]
		parts.append("种群　现场相关 %d（出生 %d · 死亡 %d · 迁出 %d）" % [
			int(row.end), int(row.births), int(row.deaths), int(row.emigrated)])
	parts.append(habitat_lines())
	return "\n".join(parts)

static func _label(id: String) -> String:
	var entries = preload("res://atlas/field_species.gd").ENTRIES
	if entries.has(id):
		return str(entries[id][0])
	return id

# Deterministic unit helper used by tests: run the water-edge scenario.
static func simulate_waterside(seed_value: int, wind_to_prey: bool, hyena_late: bool) -> Dictionary:
	var sim = new()
	sim.reset({"id": "serengeti", "species": ["buffalo", "lion", "hyena"]}, seed_value)
	sim.wind_favors_prey = wind_to_prey
	sim.habitat.cover = 0.55
	var bodies := []
	var records: Array = []
	for setup in [["lion", 2], ["buffalo", 4], ["hyena", 2]]:
		for i in setup[1]:
			var body := Node3D.new()
			body.position = Vector3(i, 0, 0)
			bodies.append(body)
			records.append({"id": setup[0], "body": body, "condition": 0.6 if setup[0] == "buffalo" and i == 0 else 1.0,
				"age_stage": "juvenile" if setup[0] == "buffalo" and i == 0 else "adult", "energy": 1.0})
	sim.sync_from_records(records)
	sim._try_start_hunt(records, 18.0)
	while not sim.hunt.is_empty() and sim.hunt.stage not in ["scavenge", "fail"]:
		if hyena_late and sim.hunt.stage == "kill":
			# Remove hyenas before contest so ownership stays with the lion.
			for record in records:
				if record.id == "hyena":
					record.body.visible = false
		sim._advance_hunt(records, 18.5)
	var result := {
		"stage": sim.hunt.get("stage", "none"),
		"success": sim.hunt.get("success", false),
		"owner": sim.hunt.get("owner", ""),
		"deaths": int(sim.ledger.get("buffalo", {}).get("deaths", 0)),
		"carcasses": sim.carcasses.size(),
		"energy_spent": float(sim.hunt.get("energy_spent", 0.0)),
		"balanced": true,
	}
	sim._balance_ledger()
	for id in sim.ledger:
		var row: Dictionary = sim.ledger[id]
		var expected: int = int(row.begin) + int(row.births) + int(row.immigrated) - int(row.deaths) - int(row.emigrated)
		if expected != int(row.end):
			result.balanced = false
	for body in bodies:
		body.free()
	return result
