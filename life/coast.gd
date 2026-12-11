extends RefCounted
## A day at the Kuaiji shore. Seed, tide and fishing ground determine each encounter.

const Catalog = preload("res://life/coast_catalog.gd")
const FISHER := {"fisher": "渔户 · 阿芦"}
const TIDE_WINDOWS := 2
const MARKET_DAYS := 3

var state: Dictionary = {}


func setup(seed_value: int, scripted: bool) -> void:
	state = {
		"seed": seed_value, "scripted": scripted, "day": 1, "stage": "dock",
		"boat": "", "ground": "", "worked": 0, "hold": {},
		"coin": 0, "food": 0, "bonus_paid": {}, "seen": {},
		"journal_ground": "", "memory": []
	}


func actors() -> Dictionary:
	return FISHER.duplicate()


func layout_summary() -> String:
	var morning := "涨潮" if _flooding(0) else "落潮"
	return "会稽海边的几户渔家合用一处船埠。今早%s，阿芦可以随船作业。滩上落潮好采，水深处涨潮好下渔具。" % morning


func _flooding(worked: int) -> bool:
	return posmod(int(state.seed) + int(state.day) - 1 + worked, 2) == 0


func _load_count() -> int:
	var total := 0
	for count in state.hold.values():
		total += int(count)
	return total


func _cargo_summary() -> String:
	if state.hold.is_empty():
		return "船篓空着"
	var entries := PackedStringArray()
	for id in state.hold:
		entries.append("%s%d篓" % [Catalog.SPECIES[id].name, state.hold[id]])
	return "、".join(entries)


func _boat() -> Dictionary:
	return Catalog.BOATS[state.boat]


func _ground_names(boat: Dictionary) -> String:
	var names := PackedStringArray()
	for ground in boat.grounds:
		names.append(Catalog.GROUNDS[ground].name)
	return "、".join(names)


func describe(actor: String) -> String:
	if actor == "fisher" and state.journal_ground != "":
		return _describe_journal()
	var lines := PackedStringArray(["第%d日　·　家中钱%d，留作家食的海货%d篓" % [state.day, state.coin, state.food]])
	if state.scripted and int(state.day) <= MARKET_DAYS:
		lines.append("前三日鱼行认新货。每种初次交来的海货加一钱，已交过%d种。" % state.bonus_paid.size())
	match state.stage:
		"dock":
			lines.append("清晨，阿芦在埠头挑船。窄筏能贴滩，帆船能走外海。选好船就能看可去的渔场。")
		"rigged":
			var boat := _boat()
			lines.append("%s　·　%s，装得下%d篓。" % [boat.name, boat.gear, boat.capacity])
			lines.append(boat.note)
			lines.append("这一船可去%s。每趟能做两回活，转船须在开船前。" % _ground_names(boat))
		"grounds":
			var ground: Dictionary = Catalog.GROUNDS[state.ground]
			lines.append("%s停在%s。%s" % [_boat().name, ground.name, ground.note])
			var left := TIDE_WINDOWS - int(state.worked)
			if left > 0:
				lines.append("眼下%s，还能做%d回活。%s。" % [
					"涨潮" if _flooding(int(state.worked)) else "落潮", left, _cargo_summary()])
			else:
				lines.append("潮时已尽，该收拾回埠了。%s。" % _cargo_summary())
		"return":
			lines.append("%s靠回埠头。%s。" % [_boat().name, _cargo_summary()])
			if not state.hold.is_empty():
				var quote := "鱼行估价%d钱" % _sale_value()
				var bonus := _market_bonus()
				if bonus > 0:
					quote += "，新货另添%d钱" % bonus
				lines.append("%s。也可把这%d篓留给家里。" % [quote, _load_count()])
	if actor == "" and state.stage == "dock":
		lines.append("接手阿芦可以自行挑船、认潮和记下所见。")
	for entry in state.memory.slice(-2):
		lines.append(entry)
	return "\n".join(lines)


func _describe_journal() -> String:
	var ground: String = state.journal_ground
	var lines := PackedStringArray(["渔家见闻 · %s" % Catalog.GROUNDS[ground].name, "按初见水域分记，四处共识得%d种。" % state.seen.size()])
	for id in state.seen:
		var record: Dictionary = state.seen[id]
		if record.ground != ground:
			continue
		var species: Dictionary = Catalog.SPECIES[id]
		lines.append("%s　初见第%d日，最近见于第%d日。%s" % [species.name, record.day, record.last_day, species.sign])
		if record.caught > 0:
			lines.append("　历次共收%d篓，每篓可换%d钱。" % [record.caught, species.value])
	if lines.size() == 2:
		lines.append("这一页还空着。到这处渔场观潮或捕捞，就能记下初见的生物。")
	return "\n".join(lines)


func actions(actor: String) -> Dictionary:
	if actor == "":
		var steps := {"dock": "看阿芦挑船", "rigged": "随船出埠", "grounds": "看阿芦在渔场作业" if state.worked < TIDE_WINDOWS else "随船归埠", "return": "看阿芦收工"}
		return {"advance": steps[state.stage]}
	if actor != "fisher":
		return {}
	var choices := {}
	if state.journal_ground != "":
		for ground in Catalog.GROUNDS:
			if ground != state.journal_ground:
				choices["log_" + ground] = "翻到" + str(Catalog.GROUNDS[ground].name)
		choices["close_log"] = "合上见闻册"
		return choices
	match state.stage:
		"dock":
			for id in Catalog.BOATS:
				var boat: Dictionary = Catalog.BOATS[id]
				choices["boat_" + id] = "%s · %s · %d篓" % [boat.name, boat.gear, boat.capacity]
		"rigged":
			for id in _boat().grounds:
				choices["ground_" + id] = "去" + str(Catalog.GROUNDS[id].name)
			choices["change_boat"] = "回埠头另挑一条船"
		"grounds":
			if state.worked < TIDE_WINDOWS:
				if _load_count() < int(_boat().capacity):
					choices["fish"] = "动手 · " + str(_boat().gear)
				choices["observe"] = "放下渔具，细看一潮"
			choices["return"] = "收船回埠"
		"return":
			if state.hold.is_empty():
				choices["land"] = "系船收工"
			else:
				choices["sell"] = "把海货卖给鱼行"
				choices["keep"] = "把海货带回家"
	choices["log"] = "翻渔家见闻（%d种）" % state.seen.size()
	return choices


func act(actor: String, action: String) -> bool:
	if not actions(actor).has(action):
		return false
	if action == "advance":
		state.journal_ground = ""
		action = _next_work()
	if action.begins_with("boat_"):
		state.boat = action.trim_prefix("boat_")
		state.stage = "rigged"
	elif action.begins_with("ground_"):
		state.ground = action.trim_prefix("ground_")
		state.stage = "grounds"
	elif action.begins_with("log_"):
		state.journal_ground = action.trim_prefix("log_")
	else:
		match action:
			"change_boat":
				state.boat = ""
				state.stage = "dock"
			"observe":
				_observe()
			"fish":
				_fish()
			"return":
				state.stage = "return"
			"sell", "keep", "land":
				_settle(action)
			"log":
				state.journal_ground = state.ground if state.ground != "" else Catalog.GROUNDS.keys()[0]
			"close_log":
				state.journal_ground = ""
	return true


func _next_work() -> String:
	var turn := int(state.seed) - 190 + int(state.day) - 1
	match state.stage:
		"dock":
			var boats := Catalog.BOATS.keys()
			return "boat_" + str(boats[posmod(turn, boats.size())])
		"rigged":
			var grounds: Array = _boat().grounds
			return "ground_" + str(grounds[posmod(floori(float(turn) / Catalog.BOATS.size()), grounds.size())])
		"grounds":
			if state.worked == TIDE_WINDOWS:
				return "return"
			if state.worked == 0 or _load_count() >= int(_boat().capacity):
				return "observe"
			return "fish"
		_:
			return "land" if state.hold.is_empty() else "sell"


func _remember(id: String, caught: int) -> void:
	var seen: Dictionary = state.seen.get(id, {
		"ground": state.ground, "day": state.day, "last_day": state.day, "caught": 0})
	seen.last_day = state.day
	seen.caught += caught
	state.seen[id] = seen


func _record(message: String) -> void:
	state.memory.append("第%d日　%s" % [state.day, message])
	if state.memory.size() > 4:
		state.memory.pop_front()


func _encounter_offset() -> int:
	return int(state.seed) - 190 + int(state.day) - 1 + int(state.worked) * 2


func _observe() -> void:
	var species_ids := Catalog.species_at(state.ground)
	var sightings := PackedStringArray()
	for offset in mini(2, species_ids.size()):
		var id: String = species_ids[posmod(_encounter_offset() + offset, species_ids.size())]
		_remember(id, 0)
		sightings.append("%s：%s" % [Catalog.SPECIES[id].name, Catalog.SPECIES[id].sign])
	_record("阿芦收起渔具，记下所见。%s" % "　".join(sightings))
	state.worked += 1


func _fish() -> void:
	var boat := _boat()
	var candidates: Array[String] = []
	for id in Catalog.species_at(state.ground):
		if boat.gear in Catalog.SPECIES[id].gears:
			candidates.append(id)
	var id := candidates[posmod(_encounter_offset(), candidates.size())]
	var good_tide: bool = _flooding(int(state.worked)) == (state.ground != "flat")
	var haul := 2 if good_tide else 1
	if boat.gear == "围网":
		haul += 1
	var count := mini(haul, int(boat.capacity) - _load_count())
	state.hold[id] = int(state.hold.get(id, 0)) + count
	_remember(id, count)
	_record("%s%s，阿芦用%s收起%s%d篓。" % [
		Catalog.GROUNDS[state.ground].name, "涨潮" if _flooding(int(state.worked)) else "落潮",
		boat.gear, Catalog.SPECIES[id].name, count])
	state.worked += 1


func _sale_value() -> int:
	var value := 0
	for id in state.hold:
		value += int(state.hold[id]) * int(Catalog.SPECIES[id].value)
	return value


func _market_bonus() -> int:
	if not state.scripted or int(state.day) > MARKET_DAYS:
		return 0
	var bonus := 0
	for id in state.hold:
		if not state.bonus_paid.has(id):
			bonus += 1
	return bonus


func _settle(action: String) -> void:
	if action == "sell":
		var bonus := _market_bonus()
		state.coin += _sale_value() + bonus
		var receipt := "%s交给鱼行，得%d钱" % [_cargo_summary(), _sale_value()]
		if bonus > 0:
			for id in state.hold:
				state.bonus_paid[id] = true
			receipt += "，认新货另添%d钱" % bonus
		_record(receipt + "。")
	elif action == "keep":
		state.food += _load_count()
		_record("阿芦把%s带回家，留作家食。" % _cargo_summary())
	else:
		_record("阿芦空篓靠岸，系好了船。")
	state.day += 1
	state.stage = "dock"
	state.boat = ""
	state.ground = ""
	state.worked = 0
	state.hold.clear()
