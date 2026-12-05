extends RefCounted
## 桑田乡。仓钥只授予动用庄仓的权利，各户仍自己交租、出粮。

const NAMES := {
	"keeper": "陆安 · 老管事", "scribe": "陆宁 · 记账人",
	"ahe": "阿禾 · 佃户", "lin": "林嫂 · 佃户", "shi": "石生 · 佃户"
}
const TENANTS := ["ahe", "lin", "shi"]
const DISCOUNT_RENT := {"ahe": 1, "lin": 1, "shi": 2}
const SEASONS := {
	"rent": "秋收 · 送租", "reckon": "深秋 · 对账", "dispute": "深秋 · 议租",
	"winter": "入冬 · 修屋", "spring": "来春 · 清沟", "village": "春日 · 看桑"
}
var state: Dictionary = {}

func setup(seed_value: int, scripted: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var stock := 2 if scripted else 3
	state = {
		"seed": seed_value, "scripted": scripted, "lowland": rng.randi_range(0, 1) == 1,
		"host": rng.randi_range(0, 1) == 1, "labor_market": rng.randi_range(0, 1) == 1,
		"heavy_rain": rng.randi_range(0, 2) != 0,
		"stage": "rent", "holder": "keeper", "copied": false, "witness": false,
		"grain": {"ahe": stock, "lin": stock, "shi": stock, "scribe": 2},
		"paid": {}, "arrears": {}, "unsettled": {}, "departed": [], "warehouse": 0, "wages": 0,
		"credited": 0, "gift": 0, "spent": 0, "leaks": 2 if scripted else 0,
		"hired": false, "flooded": false, "leaves": 0, "day": 0,
		"news": [], "memories": {"keeper": [], "scribe": [], "ahe": [], "lin": [], "shi": []}
	}

func actors() -> Dictionary:
	return NAMES.duplicate()

func layout_summary() -> String:
	return "%s；%s，%s。" % [
		"桑田在坡脚洼地，须三人清沟" if state.lowland else "桑田在缓坡，两人就能清沟",
		"邻庄有亲眷愿接纳迁户" if state.host else "邻庄田地已满",
		"短工已在庄上帮忙" if state.hired else ("乡里可雇一名短工" if state.labor_market else "乡里短工已受雇")
	]

func describe(actor: String) -> String:
	if not actor.is_empty() and not NAMES.has(actor):
		return ""
	var lines := PackedStringArray(["桑田乡　%s" % SEASONS[state.stage]])
	if actor == "" or actor == state.holder or actor == "scribe":
		lines.append("庄账　入仓租粮 %d 筐，垫粮 %d 筐，修屋支 %d 筐，雇工支 %d 筐，现存 %d 筐。" % [
			_rent_total(), state.gift, state.spent, state.wages, state.warehouse
		])
		if state.scripted:
			lines.append("清沟折租两筐%s，已认折 %d 筐。" % ["已抄入庄账" if state.copied else "尚未抄入庄账", state.credited])
		for tenant in state.unsettled:
			lines.append("%s仍有 %d 筐租粮挂账，双方尚未议清。" % [_name(tenant), state.unsettled[tenant]])
		lines.append("仓钥在%s手中。%s" % [_name(state.holder), "两间屋等着修，用粮六筐。" if state.leaks > 0 else "屋顶完好。"])
	if actor in TENANTS:
		lines.append("自家存粮 %d 筐，已送租 %d 筐。%s" % [state.grain[actor], state.paid.get(actor, 0),
			"去年三户一道清沟，约好今年合减两筐。" if state.scripted else "今年每户交租两筐。"])
		if state.unsettled.has(actor):
			lines.append("收据上还有 %d 筐租粮的争议。" % state.unsettled[actor])
		if actor in state.departed:
			lines.append("一家已到邻庄落脚。")
	if actor == "scribe" or actor == "":
		lines.append("陆宁私有冬粮 %d 筐。%s" % [state.grain.scribe, "陆宁曾亲耳听见折租的承诺。" if state.scripted else "今年照常收租。"])
	if state.stage in ["spring", "village"] and actor not in state.departed:
		lines.append("今春%s，留村劳力 %d 人%s。" % ["连雨" if state.heavy_rain else "少雨", 3 - state.departed.size(), "，另有一名短工" if state.hired else ""])
	if state.stage == "village" and actor not in state.departed:
		lines.append("回访第 %d 日，%s，桑叶可收 %d 篓。" % [int(state.day) + 1, "桑地积水" if state.flooded else "沟水通畅", state.leaves])
	var records: Array = state.news if actor == "" else state.memories[actor]
	if not records.is_empty():
		lines.append("\n".join(records.slice(-3)))
	return "\n".join(lines)

func actions(actor: String) -> Dictionary:
	if not actor.is_empty() and not NAMES.has(actor):
		return {}
	var result := {}
	if actor == "keeper" and state.holder == "keeper":
		result["handover"] = "把仓钥与庄账交给陆宁"
	if state.stage == "rent":
		if actor in TENANTS and not state.paid.has(actor):
			var amount := _first_rent(actor)
			result["deliver"] = "把自家 %d 筐租粮送进庄仓" % amount
		if actor == "ahe" and state.scripted and not state.witness:
			result["witness"] = "请陆宁在交租时作证"
	if state.stage in ["rent", "reckon"] and actor == "scribe" and state.scripted and state.holder == "keeper" and not state.copied:
		result["copy"] = "交钥前把旧约抄入庄账"
	if state.stage == "reckon" and actor == state.holder:
		result["honor"] = "按清沟旧约认下两筐折租"
		result["demand"] = "追索剩下的两筐租粮"
	if state.stage == "dispute" and state.arrears.get(actor, 0) > 0:
		result["refuse"] = "留下冬粮，拒交争议租粮"
		result["mediate"] = "找记账人见证，请管事说和"
		result["pay"] = "动用自家冬粮，补交余租"
		if state.host:
			result["move"] = "携家人和余粮投奔邻庄亲眷"
	if state.stage == "winter":
		if actor == "scribe" and state.leaks > 0 and state.warehouse < 6 and state.grain.scribe >= 6 - state.warehouse:
			result["gift"] = "自愿拿出 %d 筐私粮补修屋用度" % (6 - int(state.warehouse))
		if actor == state.holder:
			if state.leaks > 0 and state.warehouse >= 6:
				result["repair"] = "从庄仓拨六筐修屋"
			result["overwinter"] = "缓修，过冬" if state.leaks > 0 else "封仓过冬"
	if state.stage == "spring" and actor == state.holder:
		if state.labor_market and not state.hired and state.warehouse > 0:
			result["hire"] = "付一筐庄粮雇短工清沟"
		result["clear"] = "带现有人手清沟，查看桑地"
	result["advance"] = "看大家下一步怎样做" if actor == "" else "照日常打算推进"
	return result

func act(actor: String, action: String) -> bool:
	if not actions(actor).has(action):
		return false
	if action == "advance":
		_advance()
	else:
		_apply(actor, action)
	return true

func _name(actor: String) -> String:
	return str(NAMES[actor]).get_slice(" · ", 0)

func _first_rent(actor: String) -> int:
	return int(DISCOUNT_RENT[actor]) if state.scripted else 2

func _rent_total() -> int:
	var total := 0
	for amount in state.paid.values():
		total += int(amount)
	return total

func _record(message: String, present: Array) -> void:
	state.news.append(message)
	if state.news.size() > 24:
		state.news.pop_front()
	for person in NAMES:
		if not person in present:
			continue
		var memory: Array = state.memories[person]
		memory.append(message)
		if memory.size() > 12:
			memory.pop_front()

func _advance() -> void:
	var holder := str(state.holder)
	match state.stage:
		"rent":
			if state.scripted and holder == "keeper" and not state.copied:
				_apply("scribe", "copy")
				return
			for tenant in TENANTS:
				if not state.paid.has(tenant):
					_apply(tenant, "deliver")
					return
		"reckon":
			var witnessed: bool = state.copied or state.witness or holder == "scribe"
			_apply(holder, "honor" if witnessed else "demand")
		"dispute":
			for tenant in TENANTS:
				if state.arrears.get(tenant, 0) > 0:
					_apply(tenant, "mediate")
					return
		"winter":
			# The scribe keeps private winter stores unless personally committed.
			_apply(holder, "repair" if state.leaks > 0 and state.warehouse >= 6 else "overwinter")
		"spring":
			var hands: int = 3 - state.departed.size()
			var need := 3 if state.lowland else 2
			if hands < need and actions(holder).has("hire"):
				_apply(holder, "hire")
			else:
				_apply(holder, "clear")
		"village":
			state.day = int(state.day) + 1
			var chores := ["巡查沟口，扫去浮叶", "到桑地察看新芽", "收拾农具，预备采桑"]
			for tenant in TENANTS:
				var location := "在邻庄" if tenant in state.departed else "在乡里"
				_record("%s%s%s。" % [_name(tenant), location, chores[(int(state.day) + TENANTS.find(tenant)) % chores.size()]], [tenant])

func _apply(actor: String, action: String) -> void:
	var holder := str(state.holder)
	match action:
		"handover":
			state.holder = "scribe"
			_record("陆安把仓钥和庄账交给陆宁。各户存粮照旧。", ["keeper", "scribe"])
		"copy":
			state.copied = true
			_record("陆宁把上年三户清沟可折两筐的旧约抄入庄账。", ["scribe", holder])
		"witness":
			state.witness = true
			_record("阿禾请陆宁来作证，管事听到了折租的口约。", ["ahe", "scribe", holder])
		"deliver":
			var amount := _first_rent(actor)
			_pay_rent(actor, amount)
			_record("%s自家送租 %d 筐，庄仓出具收据。" % [_name(actor), amount], [actor, holder, "scribe"])
			if state.paid.size() == TENANTS.size():
				state.stage = "reckon" if state.scripted else "winter"
		"honor":
			state.credited = 6 - _rent_total()
			state.stage = "winter"
			_record("%s收下四筐，认清沟折租两筐，三户租清。" % _name(holder), NAMES.keys())
		"demand":
			for tenant in TENANTS:
				state.arrears[tenant] = 2 - int(state.paid[tenant])
			state.stage = "dispute"
			_record("%s要求纳足六筐。阿禾、林嫂各有一筐待议。" % _name(holder), NAMES.keys())
		"pay", "move", "mediate", "refuse":
			var due := int(state.arrears[actor])
			var detail: String
			match action:
				"pay":
					_pay_rent(actor, due)
					detail = "同意用自家冬粮补租 %d 筐" % due
				"move":
					state.departed.append(actor)
					detail = "携家带粮迁往邻庄，余租挂账"
				"mediate":
					state.credited = int(state.credited) + due
					detail = "请陆宁重述清沟约，管事认下这户折租 %d 筐" % due
				_:
					detail = "拒交余租，争议挂账"
			if action in ["move", "refuse"]:
				state.unsettled[actor] = due
			state.arrears.erase(actor)
			_record("%s%s。" % [_name(actor), detail], [actor, holder, "scribe"])
			if not state.arrears.values().any(func(value): return value > 0):
				state.stage = "winter"
		"gift":
			var amount := 6 - int(state.warehouse)
			state.grain.scribe = int(state.grain.scribe) - amount
			state.gift = int(state.gift) + amount
			state.warehouse = int(state.warehouse) + amount
			_record("陆宁亲自垫付冬粮 %d 筐，庄仓已签收。" % amount, ["scribe", holder])
		"repair":
			state.warehouse = int(state.warehouse) - 6
			state.spent = 6
			state.leaks = 0
			_record("%s从庄仓拨出六筐修屋，两间屋顶补好了。" % _name(holder), NAMES.keys())
		"overwinter":
			if holder == "keeper":
				_apply("keeper", "handover")
			state.stage = "spring"
			_record("冬去春来，旧账随仓钥留在庄上。", NAMES.keys())
		"hire":
			state.warehouse = int(state.warehouse) - 1
			state.wages = 1
			state.hired = true
			_record("短工收下一筐庄粮，答应来清沟。", [holder])
		"clear":
			var hands: int = 3 - state.departed.size() + int(state.hired)
			var need := 3 if state.lowland else 2
			state.flooded = state.heavy_rain and hands < need
			state.leaves = 2 if state.flooded else 4
			state.stage = "village"
			var witnesses: Array = ["keeper", "scribe"]
			for tenant in TENANTS:
				if tenant not in state.departed:
					witnesses.append(tenant)
			_record("%d 人清沟。%s，本季可收桑叶 %d 篓。" % [hands, "雨后低畦积水" if state.flooded else "沟内水退", state.leaves], witnesses)

func _pay_rent(tenant: String, amount: int) -> void:
	state.grain[tenant] = int(state.grain[tenant]) - amount
	state.paid[tenant] = int(state.paid.get(tenant, 0)) + amount
	state.warehouse = int(state.warehouse) + amount
