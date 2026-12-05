extends RefCounted
## The river bend has a two-shift sailing deadline. Grain changes hands at delivery.

const HOUSEHOLDS := {"keeper": "仓户 · 陶禾", "boat": "船户 · 陆青", "fisher": "渔户 · 陆苇"}
var state: Dictionary = {}


func setup(seed_value: int, scripted: bool) -> void:
	var layout := posmod(seed_value - 190, 3)
	state = {
		"seed": seed_value, "scripted": scripted, "crews": 2 if layout == 1 else 1,
		"old_dock_open": layout != 2, "stage": "plan" if scripted else "ordinary",
		"route": "", "shifts": 2, "day": 1, "season": "春", "order": 2 if scripted else 0,
		"warehouse": 2, "overland": 0, "aboard": 0, "delivered": 0, "on_time": 0,
		"freight_escrow": 2 if scripted else 0, "boat_pay": 0,
		"keeper_coin": 1, "fisher_coin": 0, "reeds": 2, "fish": 0,
		"memory": {"": [], "keeper": [], "boat": [], "fisher": []}
	}
	if scripted:
		_record("买家订了两船粟，船钱已托存。陶禾备货，陆青依约等装船。", ["keeper", "boat"])
	else:
		_record("下游没有订货。陶禾晒粟，陆青渡客，陆苇带孩子察看芦汊。", HOUSEHOLDS.keys())


func actors() -> Dictionary:
	return HOUSEHOLDS.duplicate()


func _families() -> Dictionary:
	if state.has("households"):
		return state.households
	var variant := posmod(int(state.seed) - 190, 6)
	return {"shared": variant in [3, 5], "kin": variant < 3 or variant == 5,
		"promised_coin": false, "debt_paid": false,
		"food": {"keeper": 2, "boat": 2, "fisher": 2},
		"earned": {"keeper": 0, "boat": 0, "fisher": 0},
		"spent": {"keeper": 0, "boat": 0, "fisher": 0}}

func _purse(actor: String, families: Dictionary) -> int:
	var base: int
	match actor:
		"keeper": base = int(state.keeper_coin)
		"fisher": base = int(state.fisher_coin)
		"boat": base = int(state.boat_pay) - int(families.debt_paid)
	return base + int(families.earned[actor]) - int(families.spent[actor])

func layout_summary() -> String:
	var shoal := "旧埠水尺齐线，两船可并靠" if state.old_dock_open else "旧埠水尺低于吃水线，船只能靠高埠"
	var families := _families()
	return "%s。高埠有%d队脚夫，每队走两班可装一船。陆青、陆苇是%s，旧埠芦段由%s管护。" % [
		shoal, state.crews, "姐弟" if families.kin else "邻居", "两户共同" if families.shared else "陆苇"]


func describe(actor: String) -> String:
	var families := _families()
	var lines := PackedStringArray(["%s · 第%d日" % [state.season, state.day]])
	if state.stage in ["plan", "offer"]:
		lines.append("距启航还有两班。")
		if state.old_dock_open:
			lines.append("%s准许后，脚夫能用头一班清芦，后一班在旧埠并装两船。" % ("两户都" if families.shared else "陆苇"))
	elif state.stage == "co_owner":
		lines.append("陆苇已答复。芦段由两户共管，尚待陆青点头。")
	elif state.stage == "work":
		lines.append("离启航还剩%d班，脚夫正走%s。" % [state.shifts, "旧埠" if state.route == "old" else "高埠"])
	elif state.stage == "sail":
		lines.append("装船已毕，陆青即将离埠。")
	match actor:
		"keeper":
			lines.append("你住在高岸仓。仓内有%d船粟，脚夫在途%d船，手头%d钱。" % [state.warehouse, state.overland, _purse(actor, families)])
			lines.append(_manifest())
		"boat":
			lines.append("你在埠头守着自家两条船。船上有%d船粟，船钱已领%d份，托存%d份。" % [state.aboard, state.boat_pay, state.freight_escrow])
		"fisher":
			lines.append("你在浅滩养鱼。眼前芦带%d格，清芦补偿共收%d钱，秋鱼%d篓。" % [state.reeds, state.fisher_coin, state.fish])
		"":
			lines.append(_manifest())
			lines.append("仓中%d船，脚夫在途%d船，船上%d船。仓户余%d钱，渔户得%d钱。船户领%d份船钱，托存%d份。" % [
				state.warehouse, state.overland, state.aboard, _purse("keeper", families), state.fisher_coin, state.boat_pay, state.freight_escrow])
			if state.season == "秋":
				lines.append("浅滩还有%d格芦带，渔户已收%d篓秋鱼。" % [state.reeds, state.fish])
			else:
				lines.append("浅滩有%d格芦带，鱼苗在水下生长。" % state.reeds)
	if actor in ["", "keeper", "boat"]:
		lines.append("上季陆青修船，陶禾替他付木匠一钱。%s" % ("这笔旧债已还清。" if families.debt_paid else "陆青尚欠一钱。"))
	if actor == "boat":
		lines.append("自家手头可用%d钱。" % _purse(actor, families))
	if state.stage == "ordinary":
		for person in HOUSEHOLDS:
			if actor == "" or actor == person:
				lines.append("%s　存口粮%d份，余钱%d。" % [HOUSEHOLDS[person], families.food[person], _purse(person, families)])
	if state.memory.has(actor):
		for memory in state.memory[actor].slice(-3):
			lines.append(memory)
	return "\n".join(lines)


func _manifest() -> String:
	if state.order == 0:
		return "今日无订单，高岸仓自行保管余粟。"
	return "订单共%d船，签收%d船，待交%d船，按期交到%d船。" % [
		state.order, state.delivered, int(state.order) - int(state.delivered), state.on_time]


func actions(actor: String) -> Dictionary:
	if actor != "" and not HOUSEHOLDS.has(actor):
		return {}
	var choices := {}
	match state.stage:
		"plan":
			if actor == "keeper":
				if state.old_dock_open:
					choices["offer"] = "出一钱，请陆苇让出一格芦带"
				choices["high"] = "派脚夫走高埠"
			elif actor == "fisher" and state.old_dock_open:
				choices["protect"] = "守住芦汊，请他们走高埠"
			elif actor == "boat":
				choices["high"] = "把两船系到高埠"
				choices["defer"] = "这班暂不开船，告诉仓户"
			choices["advance"] = "听三户商议"
		"offer":
			if actor == "fisher":
				choices["accept"] = "收一钱，准清一格芦"
				choices["waive"] = "免收补偿，准清一格芦"
				choices["protect"] = "保下芦汊，请改走高埠"
			elif actor == "keeper":
				choices["high"] = "撤回提议，改走高埠"
			choices["advance"] = "听陆苇答复"
		"co_owner":
			if actor == "boat":
				choices["allow_reeds"] = "同意动用共管芦段"
				choices["veto_reeds"] = "留住共管芦段，船系高埠"
			choices["advance"] = "听共管人陆青答复"
		"work":
			choices["advance"] = "过一班 · " + _work_label()
		"sail":
			choices["advance"] = "启航，送货签收"
		"evening":
			if state.delivered < state.order:
				choices["advance"] = "到下班船 · 补交迟货"
			else:
				choices["advance"] = "入秋 · 同一片浅滩起篓"
		"ordinary":
			if HOUSEHOLDS.has(actor):
				var job := _occupation(actor)
				choices["work_food"] = job + "，带回两份口粮"
				choices["work_cash"] = job + "，挣一钱"
			choices["advance"] = "过一天 · 看三户收工"
			if state.season == "春":
				choices["autumn"] = "入秋 · 同一片浅滩起篓"
	var families := _families()
	if actor == "boat" and not families.debt_paid and _purse(actor, families) >= 1:
		choices["repay"] = "归还陶禾垫付的修船钱"
	return choices


func act(actor: String, action: String) -> bool:
	if not actions(actor).has(action):
		return false
	if not state.has("households"):
		state.households = _families()
	match action:
		"advance":
			_advance()
		"offer":
			_offer()
		"protect":
			_record("陆苇要留住鱼苗，谢绝清芦。", HOUSEHOLDS.keys())
			_take_high_road()
		"high":
			_take_high_road()
		"defer":
			state.shifts = 0
			state.stage = "evening"
			_record("陆青推迟启航，两船粟留在仓内。买家同意下一班补交，船钱照旧托存。", ["keeper", "boat"])
		"accept", "waive":
			_fisher_agrees(action == "accept")
		"allow_reeds":
			_consent(state.households.promised_coin)
		"veto_reeds":
			_record("陆青提出保住共管芦段。两户未能谈妥，补偿留在仓户手里。", HOUSEHOLDS.keys())
			_take_high_road()
		"repay":
			state.households.debt_paid = true
			state.keeper_coin += 1
			_record("陆青从自家钱袋取出一钱还陶禾，两户对过修船旧账。", ["boat", "keeper"])
		"work_food", "work_cash":
			_ordinary_day(actor, action)
		"autumn":
			_harvest()
	return true


func _offer() -> void:
	state.stage = "offer"
	_record("陶禾当面出一钱补偿，想清出旧埠的一格芦带，等陆苇答复。", HOUSEHOLDS.keys())


func _fisher_agrees(paid: bool) -> void:
	if not state.households.shared:
		_consent(paid)
		return
	state.households.promised_coin = paid
	state.stage = "co_owner"
	_record("陆苇愿意让出一格，只等另一位使用者陆青同意。", HOUSEHOLDS.keys())

func _consent(paid: bool) -> void:
	if paid:
		state.keeper_coin -= 1
		state.fisher_coin += 1
	_record("管护人已应允，陆苇收下一钱，脚夫可清一格。" if paid else "管护人已应允，陆苇免收补偿，脚夫可清一格。", HOUSEHOLDS.keys())
	state.route = "old"
	state.stage = "work"


func _take_high_road() -> void:
	state.route = "high"
	state.stage = "work"
	_record("船系高埠，脚夫绕远路搬粟，两格芦带都留下。", HOUSEHOLDS.keys())


func _work_label() -> String:
	if state.route == "old":
		return "清一格芦带" if state.shifts == 2 else "两船并装"
	return "脚夫从高岸仓出发" if state.shifts == 2 else "脚夫抵埠装船"


func _advance() -> void:
	match state.stage:
		"plan":
			if state.crews == 2 or not state.old_dock_open:
				_take_high_road()
			else:
				_offer()
		"offer":
			_fisher_agrees(true)
		"co_owner":
			_consent(state.households.promised_coin)
		"work":
			if state.shifts == 2:
				if state.route == "old":
					state.reeds -= 1
					_record("脚夫清出浅水边一格泊位，两船靠岸。", HOUSEHOLDS.keys())
				else:
					state.overland = mini(int(state.crews), int(state.warehouse))
					state.warehouse -= state.overland
					_record("脚夫背粟走上高岸小道，头一班花在途中。", ["keeper", "boat"])
			else:
				var load_count := int(state.overland)
				if state.route == "old":
					load_count = int(state.warehouse)
					state.warehouse -= load_count
				state.overland = 0
				state.aboard += load_count
				state.stage = "sail"
				_record("脚夫装船%d份，陆青核过货数，等候启航。" % load_count, ["keeper", "boat"])
			state.shifts -= 1
		"sail":
			_sign_delivery()
			state.on_time = state.delivered
			state.stage = "evening"
		"evening":
			if state.delivered < state.order:
				state.day += 1
				state.aboard = mini(int(state.crews), int(state.order) - int(state.delivered))
				state.warehouse -= state.aboard
				_record("次日脚夫从高埠补运迟货，陆青按约启航。", ["keeper", "boat"])
				_sign_delivery()
			else:
				_harvest()
		"ordinary":
			_ordinary_day("", "")

func _occupation(actor: String) -> String:
	match actor:
		"keeper": return "替邻户晒粟"
		"boat": return "撑船渡客"
		_: return "沿岸撒网"

func _ordinary_day(actor: String, chosen_job: String) -> void:
	state.day += 1
	var families: Dictionary = state.households
	for person in HOUSEHOLDS:
		var take_food: bool = families.food[person] < 2
		if person == actor:
			take_food = chosen_job == "work_food"
		if take_food:
			families.food[person] += 2
		else:
			families.earned[person] += 1
		var account := "收两份口粮" if take_food else "得一钱"
		if families.food[person] == 0:
			families.spent[person] += 1
			families.food[person] += 1
			account += "，用一钱向邻户买一份口粮"
		families.food[person] -= 1
		_record("%s%s，%s。晚饭用去一份口粮。" % [HOUSEHOLDS[person], _occupation(person), account], [person])


func _sign_delivery() -> void:
	var count := int(state.aboard)
	state.delivered += count
	state.boat_pay += count
	state.freight_escrow -= count
	state.aboard = 0
	_record("下游签收%d船粟，从托存船钱中付陆青%d份。" % [count, count], ["keeper", "boat"])
	if state.delivered < state.order:
		_record("高埠搬运未及，两班只能送一船。另有一船迟交，船钱随货延付。", ["keeper", "boat"])


func _harvest() -> void:
	state.season = "秋"
	state.day = 1
	state.fish = int(state.reeds)
	state.stage = "ordinary"
	_record("陆苇回到春天的浅滩，每格留下的芦带养出一篓可售的鱼，共%d篓。" % state.fish, ["fisher"])


func _record(message: String, witnesses: Array) -> void:
	var entries := witnesses.duplicate()
	entries.append("")
	for actor in entries:
		var memory: Array = state.memory[actor]
		memory.append("%s%d日　%s" % [state.season, state.day, message])
		if memory.size() > 12:
			memory.pop_front()
