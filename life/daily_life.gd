extends RefCounted
## One action includes the walk across the village and one hour of household time.

const Farm = preload("res://life/millet_farm.gd")
const NEED_KEYS := ["hunger", "thirst", "bladder", "bowel", "fatigue", "social"]
const HOURLY_RISE := [4, 6, 3, 2, 4, 2]
const VENUES := {"tavern": [11, 23], "gaming": [13, 22], "entertainment": [17, 23],
	"market": [7, 18], "clinic": [7, 19], "field": [6, 18], "inn": [0, 24]}
const PRIVATE_FEE := 4
const FEELING_WEIGHT := {"愉快":1, "喜悦":1, "恼怒":2, "懊恼":2, "忧虑":3, "欢喜":4, "悲痛":5}

static func setup(world: Dictionary) -> void:
	if not world.has("economy"):
		world.economy = {}
	var economy: Dictionary = world.economy
	var population := maxi(1, world.people.size())
	economy.merge({"grain": population * 60, "cash": population * 20, "wine": 6,
		"wage": 2, "well_count": 2, "well_water": 96, "plots": 8, "field_grain": 0})
	Farm.setup(economy)
	for h in world.households.values():
		if not h.has("hemp"): h.hemp = 4
	for id in world.people:
		var p: Dictionary = world.people[id]
		if p.age_years >= 18 and not p.has("seeks_company"):
			p.seeks_company = posmod(hash([int(world.get("seed", 0)), str(id), "喜好"]), 100) < 25
		if not p.has("needs"):
			p.needs = {}
		if p.needs.size() < NEED_KEYS.size() or not p.needs.has_all(NEED_KEYS):
			for key in NEED_KEYS:
				if not p.needs.has(key):
					p.needs[key] = 14 + posmod(hash(str(id) + key), 20)

static func _open(place: String, hour: int) -> bool:
	var schedule: Array = VENUES.get(place, [7, 18])
	var h := posmod(hour, 24)
	return h >= int(schedule[0]) and h < int(schedule[1])

static func _caregiver(world: Dictionary, child: Dictionary) -> Dictionary:
	for p in world.people.values():
		if p.home == child.home and p.alive and p.age_years >= 18 and p.health >= 20:
			if int(p.get("busy_until", -1)) < world.hour and int(p.get("private_until", -1)) < world.hour:
				return p
	return {}

static func _home(p: Dictionary) -> String:
	return "home_" + str(p.home)

static func _job_place(p: Dictionary) -> String:
	return str(p.get("work_place", "field"))

static func _on_duty(world: Dictionary, place: String, exclude: String) -> Dictionary:
	if not world.places.has(place) or not _open(place, world.hour):
		return {}
	var named := str(world.economy.get("owners", {}).get(place, ""))
	for id in world.people:
		if id == exclude or (not named.is_empty() and id != named):
			continue
		var p: Dictionary = world.people[id]
		if p.alive and p.age_years >= 18 and p.place == place and _job_place(p) == place and p.health >= 30:
			if int(p.get("private_until", -1)) <= int(world.hour):
				return p
	return {}

static func _market_clerk(world: Dictionary, buyer_id: String) -> Dictionary:
	if not world.places.has("market") or not _open("market", world.hour):
		return {}
	var owner_id := str(world.economy.get("owners", {}).get("market", ""))
	var deputy := {}
	for id in world.people:
		var p: Dictionary = world.people[id]
		if id == buyer_id or not p.alive or p.age_years < 18 or p.health < 30:
			continue
		if p.place != "market" or _job_place(p) != "market" or not _can_work(world, p):
			continue
		if not str(p.activity).begins_with(str(p.job) + "当值"):
			continue
		if id == owner_id:
			return p
		if deputy.is_empty() and (p.job in ["摊主", "粮商", "粮仓伙计"] or p.get("market_deputy", false)):
			deputy = p
	return deputy

static func _buy_quantity(world: Dictionary, p: Dictionary) -> int:
	if p.age_years < 12:
		return 0
	if p.age_years < 18:
		# Older children can run a small errand, keeping two coins of their own.
		return 1 if p.cash >= 4 and world.economy.grain > 0 else 0
	return mini(4, mini(int(world.economy.grain), floori(p.cash / 2.0)))

# Residents first ask a household with at least a week's food to spare.
# In an emergency the public granary can issue a ration even to a penniless home.
static func _food_help(world: Dictionary, p: Dictionary) -> Dictionary:
	if p.age_years < 12 or world.households[p.home].grain >= 2: return {}
	if p.needs.hunger < 88 or not _open("field", world.hour): return {}
	var members := {}
	for other in world.people.values():
		if other.alive: members[other.home] = int(members.get(other.home, 0)) + 1
	var donor := ""
	var surplus := 0
	for home in members:
		var extra: int = world.households[home].grain - 14 * int(members[home])
		if home != p.home and extra > surplus:
			surplus = extra
			donor = home
	if donor != "":
		return {"home":donor, "amount":mini(surplus, 2 * int(members[p.home]))}
	if world.places.has("market") and world.economy.grain > 0:
		return {"home":"", "amount":mini(world.economy.grain, 2 * int(members[p.home]))}
	return {}

static func _performer(world: Dictionary, visitor: String) -> Dictionary:
	for p in world.people.values():
		if p.id != visitor and p.alive and p.place == "market" and p.activity == "在村集表演杂耍":
			return p
	return {}

static func sleeping_hours(person: Dictionary, world_hour: int) -> bool:
	var h := posmod(world_hour,24)
	if person.job == "更夫": return h >= 6 and h < 14
	if person.age_years < 7: return h >= 20 or h < 7
	if person.age_years < 12: return h >= 20 or h < 6
	if person.age_years < 18: return h >= 21 or h < 6
	if person.job == "长者": return h >= 20 or h < 5
	if _job_place(person) in ["inn","tavern","entertainment","gaming"]:
		return h >= 23 or h < 7
	return h >= 21 or h < 5

static func _can_work(world: Dictionary, p: Dictionary) -> bool:
	var place := _job_place(p)
	var h := posmod(int(world.hour), 24)
	var shift := (h >= 20 or h < 5) if p.job == "更夫" else _open(place, world.hour)
	if place == "field": shift = Farm.can_tend(world)
	return p.age_years >= 18 and p.job not in ["", "长者", "孩童", "婴儿", "待业", "无业"] and world.places.has(place) and shift and not sleeping_hours(p,world.hour) and p.health >= 25

static func _company(world: Dictionary, p: Dictionary) -> Dictionary:
	for id in world.people:
		var other: Dictionary = world.people[id]
		if id == p.id or not other.alive or other.place != p.place or p.place == "latrine":
			continue
		if int(other.get("private_until", -1)) > world.hour or other.activity == "安睡":
			continue
		return other
	return {}

static func _comfortable(p: Dictionary) -> bool:
	return p.health >= 40 and p.needs.hunger < 80 and p.needs.thirst < 80 and p.needs.fatigue < 80 and p.needs.bladder < 85 and p.needs.bowel < 85

static func _partners(world: Dictionary, p: Dictionary) -> Array:
	var ids := []
	if not world.places.has("entertainment") or not _open("entertainment", world.hour) or p.age_years < 18:
		return ids
	if p.cash < PRIVATE_FEE or not _comfortable(p) or int(p.get("sober_at", -1)) > world.hour:
		return ids
	for other in world.people.values():
		if int(other.get("private_until", -1)) > world.hour and other.place == "entertainment":
			return []
		if other.id == p.id or not other.alive or other.age_years < 18 or other.place != "entertainment":
			continue
		if other.home == p.home or p.id in other.get("parents", []) or other.id in p.get("parents", []):
			continue
		if _job_place(other) != "entertainment" or not other.get("intimacy_willing", false):
			continue
		if int(other.get("busy_until", -1)) > world.hour or int(other.get("sober_at", -1)) > world.hour or not _comfortable(other):
			continue
		ids.append(other.id)
	return ids

static func actions(world: Dictionary, id: String) -> Dictionary:
	if not world.people.has(id) or not world.people[id].alive:
		return {}
	setup(world)
	var p: Dictionary = world.people[id]
	if int(p.get("busy_until", -1)) > world.hour:
		return {}
	var household: Dictionary = world.households[p.home]
	var options := {"daily_rest": "回家歇息", "daily_sleep": "回家安睡"}
	if household.grain > 0:
		options["daily_eat"] = "用家粮吃饭（1 份）"
	if household.water > 0:
		options["daily_drink"] = "喝家中饮水（1 份）"
	if p.age_years < 7:
		if _caregiver(world, p).is_empty():
			options.erase("daily_eat")
			options.erase("daily_drink")
		options["daily_home_play"] = "在家玩耍"
		return options
	if world.places.has("latrine"):
		options["daily_toilet"] = "去净房方便"
	if world.places.has("well") and world.economy.well_water > 0:
		options["daily_draw_water"] = "到井边汲水回家"
	if not _food_help(world, p).is_empty():
		options["daily_food_help"] = "为家人领取救急口粮"
	var quantity := _buy_quantity(world, p)
	if quantity > 0:
		var clerk := _market_clerk(world, id)
		if not clerk.is_empty():
			options["daily_buy"] = "买公仓粮%d份（%s值摊，%d钱入公账）" % [quantity, clerk.name, 2 * quantity]
	if _can_work(world, p):
		options["daily_work"] = "到岗做工"
	if p.age_years >= 18 and p.health >= 25 and world.places.has("field") and Farm.can_tend(world):
		var task := Farm.job(world)
		if task != "":
			options["daily_" + task] = {"sow":"春播 · 取种下地一畦","irrigate":"夏灌 · 从村井提水入沟","weed":"中耕 · 逐畦锄草松土","harvest":"秋收 · 割穗脱粒，留种分粮"}[task]
	if p.age_years >= 12 and world.places.has("field") and Farm.can_tend(world) and world.economy.field_grain > 0:
		options["daily_glean"] = "到公田收粮带回家" if p.age_years >= 18 else "去公田拾一份穗带回家"
	if not _company(world, p).is_empty():
		options["daily_chat"] = "与身旁的人闲谈"
	if world.places.has("market") and _open("market", world.hour):
		var performer := _performer(world, id)
		options["daily_play"] = "到村集逛集散心" if performer.is_empty() else "看%s在村集演杂耍" % performer.name
		if p.job in ["艺人", "杂耍艺人"] and p.age_years >= 18 and p.health >= 35:
			options["daily_perform"] = "到村集表演杂耍"
	if p.health < 85 and p.cash >= 2 and not _on_duty(world, "clinic", id).is_empty():
		options["daily_treat"] = "找郎中诊治（2 钱）"
	if p.cash >= 1 and not _on_duty(world, "inn", id).is_empty():
		options["daily_lodge"] = "投宿休息（1 钱）"
	if p.age_years >= 18:
		if _comfortable(p) and p.cash >= 2 and world.economy.wine > 0 and int(p.get("sober_at", -1)) <= world.hour and not _on_duty(world, "tavern", id).is_empty():
			options["daily_tavern"] = "去酒肆小酌（2 钱）"
		var banker := _on_duty(world, "gaming", id)
		if _comfortable(p) and p.cash > 0 and not banker.is_empty() and banker.cash > 0 and int(p.get("game_day", -1)) != floori(world.hour / 24.0):
			options["daily_gamble"] = "与坊主博戏一局（双方各押 1 钱）"
		for partner in _partners(world, p):
			options["daily_private_" + str(partner)] = "与%s相约私室（双方自愿，4 钱）" % world.people[partner].name
		if _job_place(p) == "entertainment":
			options["daily_consent"] = "谢绝私室邀约" if p.get("intimacy_willing", false) else "愿意在当值时接受私室邀约"
	return options

static func record_activity(world: Dictionary, p: Dictionary, detail: String) -> void:
	if not p.has("daily_log"):
		p.daily_log = []
	p.daily_log.append("第%d日 %02d时　%s" % [1 + floori(world.hour / 24.0), posmod(int(world.hour), 24), detail])
	if p.daily_log.size() > 6:
		p.daily_log.pop_front()

static func feel(world: Dictionary, p: Dictionary, emotion: String, reason: String, duration: int) -> void:
	if not p.alive or duration < 1: return
	var held: Dictionary = p.get("feeling", {})
	record_activity(world, p, "%s：%s" % [emotion, reason])
	if int(held.get("until", -1)) > int(world.hour) and FEELING_WEIGHT.get(held.mood, 1) > FEELING_WEIGHT.get(emotion, 1):
		return
	p.feeling = {"mood": emotion, "reason": reason, "since": int(world.hour), "until": int(world.hour) + duration}
	p.mood = emotion

static func _less(p: Dictionary, key: String, amount: int) -> void:
	p.needs[key] = maxi(0, int(p.needs[key]) - amount)

static func _pay(p: Dictionary, payee: Dictionary, price: int) -> void:
	p.cash -= price
	payee.cash += price

static func _apply(world: Dictionary, p: Dictionary, action: String) -> void:
	var household: Dictionary = world.households[p.home]
	var economy: Dictionary = world.economy
	var destination := _home(p)
	var description := ""
	p.daily_action = action
	match action:
		"eat":
			household.grain -= 1
			_less(p, "hunger", 68)
			p.hungry_hours = 0
			p.needs.bowel = mini(100, int(p.needs.bowel) + 12)
			description = "在家吃了一份饭"
		"drink":
			household.water -= 1
			_less(p, "thirst", 68)
			p.drought_hours = 0
			p.needs.bladder = mini(100, int(p.needs.bladder) + 15)
			description = "在家饮水"
		"draw_water":
			destination = "well"
			var amount := mini(6, int(economy.well_water))
			economy.well_water -= amount
			household.water += amount
			description = "从井里汲出%d份水，送入家中水缸" % amount
		"toilet":
			destination = "latrine"
			p.needs.bladder = 0
			p.needs.bowel = 0
			description = "到净房方便"
		"sleep", "rest":
			_less(p, "fatigue", 38 if action == "sleep" else 23)
			description = "安睡" if action == "sleep" else "在家歇息"
		"sow", "irrigate", "weed", "harvest":
			destination = "field"
			description = Farm.work(world, action, p)
		"glean":
			destination = "field"
			var amount := mini(4 if p.age_years >= 18 else 1, int(economy.field_grain))
			economy.field_grain -= amount
			household.grain += amount
			economy.farm.cut_this_crop = true
			economy.farm.harvested += amount
			economy.farm.to_homes += amount
			description = "在公田收了%d份粮归户" % amount
		"work":
			destination = _job_place(p)
			var field_work := ""
			if destination == "field":
				var task := Farm.job(world)
				p.field_job = task
				if task != "": field_work = Farm.work(world, task, p)
				else: field_work = "逐垄查看庄稼长势"
			elif destination == "tavern" and economy.wine < 12 and economy.grain > 0 and household.water > 0:
				economy.grain -= 1
				household.water -= 1
				economy.wine += 1
			var woven := false
			if p.job == "织工" and destination == _home(p) and household.hemp > 0 and household.has("cloth"):
				household.hemp -= 1
				household.cloth += 1
				woven = true
			var wage := mini(int(economy.wage), int(economy.cash))
			economy.cash -= wage
			p.cash += wage
			description = "%s当值，实领%d钱" % [p.job, wage]
			if field_work != "": description += "，" + field_work
			if woven: description += "，用家中一束麻纤维织成一份布"
		"food_help":
			var help := _food_help(world, p)
			var donor: String = help.home
			if donor == "":
				economy.grain -= help.amount
				destination = "market"
			else:
				world.households[donor].grain -= help.amount
				destination = "home_" + donor
			household.grain += help.amount
			description = "从%s领回 %d 份救急口粮" % ["公仓" if donor == "" else world.households[donor].get("name", donor), help.amount]
		"buy":
			destination = "market"
			var amount := _buy_quantity(world, p)
			var clerk := _market_clerk(world, p.id)
			economy.grain -= amount
			household.grain += amount
			_pay(p, economy, 2 * amount)
			description = "%s值摊，付%d钱入公仓账，买%d份公粮归户" % [clerk.name, 2 * amount, amount]
			record_activity(world, clerk, "替公仓发粮%d份给%s，经收%d钱入公账。" % [amount, p.name, 2 * amount])
		"chat":
			destination = str(p.place)
			var other := _company(world, p)
			_less(other, "social", 26)
			_less(p, "social", 38)
			description = "与%s闲谈" % other.name
			feel(world, p, "愉快", "有人停下来聊天解闷。", 3)
			record_activity(world, other, "与%s闲谈" % p.name)
		"home_play":
			_less(p, "social", 22)
			description = "在家玩耍"
		"perform":
			destination = "market"
			_less(p, "social", 20)
			description = "在村集表演杂耍"
		"play":
			destination = "market"
			_less(p, "social", 36)
			var performer := _performer(world, p.id)
			description = "在村集逛集散心" if performer.is_empty() else "看%s在村集表演杂耍" % performer.name
			feel(world, p, "愉快", description + "。", 3)
		"lodge", "treat", "tavern", "gamble":
			destination = {"lodge":"inn", "treat":"clinic", "tavern":"tavern", "gamble":"gaming"}[action]
			var host := _on_duty(world, destination, p.id)
			match action:
				"lodge":
					_pay(p, host, 1)
					_less(p, "fatigue", 42)
					description = "投宿休息，付%s一钱" % host.name
				"treat":
					_pay(p, host, 2)
					p.health = mini(100, int(p.health) + 10)
					description = "请%s诊治，付二钱" % host.name
				"tavern":
					_pay(p, host, 2)
					economy.wine -= 1
					p.sober_at = int(world.hour) + 4
					_less(p, "social", 32)
					p.needs.thirst = mini(100, int(p.needs.thirst) + 8)
					description = "小酌一盏，付%s二钱" % host.name
				"gamble":
					p.game_day = floori(world.hour / 24.0)
					var won := posmod(hash("%s/%s/%s" % [world.get("seed", 0), world.hour, p.id]), 2) == 0
					if won:
						_pay(host, p, 1)
					else:
						_pay(p, host, 1)
					_less(p, "social", 18)
					description = "与%s博戏，%s一钱" % [host.name, "赢得" if won else "输去"]
					feel(world, p, "喜悦" if won else "恼怒", "今日博戏得手。" if won else "今日押注失利，丢了一钱。", 5)
		"consent":
			destination = str(p.place)
			p.intimacy_willing = not p.get("intimacy_willing", false)
			description = "可在当值时接受私室邀约" if p.intimacy_willing else "谢绝私室邀约"
		_:
			var other: Dictionary = world.people[action.trim_prefix("private_")]
			destination = "entertainment"
			_pay(p, other, PRIVATE_FEE)
			_less(p, "social", 46)
			_less(other, "social", 28)
			other.busy_until = int(world.hour) + 1
			p.private_until = int(world.hour) + 1
			other.private_until = p.private_until
			p.daily_action = "private"
			other.daily_action = "private"
			other.activity = "私室会客"
			record_activity(world, other, "自愿赴约，收到四钱")
			description = "私室赴约，付四钱"
	p.place = destination
	p.activity = description
	record_activity(world, p, description)
	if p.age_years < 7 and action in ["drink", "eat"]:
		var carer := _caregiver(world, p)
		if not carer.is_empty():
			carer.place = _home(p)
			carer.activity = "在家照料" + str(p.name)
			carer.daily_action = "care"
			carer.care_hour = world.hour
			record_activity(world, carer, carer.activity)

static func act(world: Dictionary, id: String, action: String) -> String:
	if not world.people.has(id) or not world.people[id].alive:
		return "此人不在村中。"
	var options := actions(world, id)
	if not options.has(action):
		if action.begins_with("daily_private_"):
			return "只接受营业时双方成年、自愿且身体适宜的邀约，须有空闲私室并能支付四钱。"
		return "此时的身体、财物或营业条件不允许这项行动。"
	var p: Dictionary = world.people[id]
	_apply(world, p, action.trim_prefix("daily_"))
	if p.age_years < 7 and action in ["daily_eat", "daily_drink"]:
		var carer := _caregiver(world,p)
		if not carer.is_empty(): carer.busy_until = int(world.hour) + 1
	p.busy_until = int(world.hour) + 1
	return ""

static func _auto(world: Dictionary, p: Dictionary) -> String:
	var h: Dictionary = world.households[p.home]
	var n: Dictionary = p.needs
	var e: Dictionary = world.economy
	var hour := posmod(int(world.hour), 24)
	var young: bool = p.age_years < 7
	if not young or not _caregiver(world, p).is_empty():
		if n.hunger >= 90 and h.grain > 0 and (n.thirst < 90 or int(p.get("hungry_hours", 0)) * 48 > int(p.get("drought_hours", 0)) * 120):
			return "eat"
		if n.thirst >= (50 if young else 59) and h.water > 0: return "drink"
		if n.hunger >= (50 if young else 60) and h.grain > 0: return "eat"
	if p.age_years < 7:
		if hour in range(8,19) and n.social >= 55: return "home_play"
		return "sleep" if sleeping_hours(p,world.hour) else "rest"
	if n.bladder >= 76 or n.bowel >= 76:
		if world.places.has("latrine"): return "toilet"
	if h.water < 2 and e.well_water > 0 and world.places.has("well"): return "draw_water"
	if h.grain < 2:
		var can_glean: bool = p.age_years >= 12 and e.field_grain > 0 and world.places.has("field") and Farm.can_tend(world)
		if n.hunger >= 88 and can_glean: return "glean"
		if p.age_years >= 18 and _buy_quantity(world, p) > 0 and not _market_clerk(world, p.id).is_empty(): return "buy"
		if can_glean: return "glean"
		if not _food_help(world, p).is_empty(): return "food_help"
	if n.fatigue >= 76 or sleeping_hours(p,world.hour): return "sleep"
	if p.health < 60 and p.cash >= 2 and not _on_duty(world, "clinic", p.id).is_empty(): return "treat"
	if n.social >= 68:
		if p.age_years >= 18 and p.cash >= 4 and _comfortable(p) and int(p.get("sober_at", -1)) <= world.hour:
			var preference := posmod(hash([int(world.get("seed", 0)), str(p.id), "消遣"]), 3)
			if p.get("seeks_company", false):
				var partners := _partners(world, p)
				if not partners.is_empty(): return "private_" + str(partners[0])
			if preference == 0 and e.wine > 0 and not _on_duty(world, "tavern", p.id).is_empty():
				return "tavern"
			if preference == 1 and int(p.get("game_day", -1)) != floori(world.hour / 24.0):
				var banker := _on_duty(world, "gaming", p.id)
				if not banker.is_empty() and banker.cash > 0: return "gamble"
		if not _company(world,p).is_empty(): return "chat"
		if world.places.has("market") and _open("market", world.hour): return "play"
	# In a sick or bereaved farm household other working adults can take the field shift.
	if p.age_years >= 18 and p.health >= 35 and world.places.has("field") and Farm.can_tend(world) and _job_place(p) != "field":
		var farming := Farm.job(world)
		if farming != "":
			var farmer_available := false
			for farmer in world.people.values():
				if farmer.alive and farmer.age_years >= 18 and farmer.health >= 25 and _job_place(farmer) == "field":
					farmer_available = true
					break
			if not farmer_available: return farming
	if _can_work(world, p): return "work"
	if p.job in ["艺人","杂耍艺人"] and p.age_years >= 18 and p.health >= 35 and hour >= 13 and hour < 16 and world.places.has("market"):
		return "perform"
	return "rest"

static func tick(world: Dictionary) -> void:
	if world.get("last_daily_tick", -1) == world.hour:
		return
	setup(world)
	world.last_daily_tick = world.hour
	var hour := posmod(int(world.hour), 24)
	Farm.observe_hour(world)
	if hour == 5:
		var e: Dictionary = world.economy
		var season := Farm.season(world)
		# Soil retains infiltrated rain and meltwater across weather changes.
		var moisture := float(world.get("soil_water", 0.5))
		var matured := Farm.dawn(world)
		var seepage := mini(roundi(e.well_count * lerpf(12., 36., moisture)), maxi(0, int(e.well_count) * 60 - int(e.well_water)))
		e.well_water += seepage
		e.last_growth = {"hour":int(world.hour), "season":season, "ripe_grain":matured, "well_recharge":seepage}
		e.last_growth.soil_water = moisture
	for p in world.people.values():
		if not p.alive: continue
		for index in NEED_KEYS.size():
			var key: String = NEED_KEYS[index]
			p.needs[key] = mini(100, int(p.needs[key]) + int(HOURLY_RISE[index]))
	# Assign care before other workers take this hour's shift.
	var residents: Array = world.people.values()
	var ordered: Array = residents.filter(func(p): return p.alive and p.age_years < 7)
	ordered.append_array(residents.filter(func(p): return p.alive and p.age_years >= 7))
	for p in ordered:
		if int(p.get("busy_until", -1)) < world.hour and int(p.get("care_hour", -1)) != world.hour:
			_apply(world, p, _auto(world, p))
		var n: Dictionary = p.needs
		if p.age_years < 7:
			# A young child's daily care takes place at home.
			if n.bladder >= 68 or n.bowel >= 68:
				n.bladder = 0
				n.bowel = 0
		var temperature := float(world.get("temperature", 18.0))
		var layers_needed := 5 if temperature <= 0.0 else 4
		var cold: bool = temperature <= 5.0 and p.has("warmth") and int(p.warmth) < layers_needed and p.place in ["well","field","market"]
		p.drought_hours = int(p.get("drought_hours", 0)) + 1 if n.thirst >= 90 else 0
		p.hungry_hours = int(p.get("hungry_hours", 0)) + 1 if n.hunger >= 90 else 0
		var fatal_cause := ""
		if p.drought_hours >= 48:
			fatal_cause = "缺水"
		elif p.hungry_hours >= 120:
			fatal_cause = "断粮"
		if maxi(n.hunger, n.thirst) >= 92 or cold:
			p.health = maxi(1 if fatal_cause.is_empty() else 0, int(p.health) - 1)
			p.mood = "饥渴" if not cold else "受寒"
		elif maxi(int(n.bladder), int(n.bowel)) >= 90:
			p.mood = "窘迫"
		elif p.health < 40:
			p.mood = "病弱"
		elif n.fatigue >= 75:
			p.mood = "疲惫"
		elif n.social >= 75:
			p.mood = "寂寞"
		else:
			p.mood = "愉快" if n.social < 35 else "安稳"
		var held: Dictionary = p.get("feeling", {})
		if int(held.get("until", -1)) > world.hour:
			p.mood = held.mood
		elif not held.is_empty():
			p.erase("feeling")
		if p.get("daily_action", "") in ["sleep","rest","lodge"] and n.hunger < 65 and n.thirst < 65 and not cold:
			p.health = mini(100, int(p.health) + 1)
		if not fatal_cause.is_empty():
			# Treatment can ease symptoms, but cannot replace water or food.
			var remaining_health := (72 - int(p.drought_hours)) * 2 if fatal_cause == "缺水" else (168 - int(p.hungry_hours))
			p.health = clampi(int(p.health), 0, maxi(0, remaining_health))
			if p.health == 0: p.need_fatal = fatal_cause

static func valid(world: Dictionary) -> bool:
	if not world.get("economy") is Dictionary or not world.get("people") is Dictionary:
		return false
	for key in ["grain", "cash", "wine", "wage", "well_water", "field_grain", "plots", "well_count"]:
		if not world.economy.get(key) is int or world.economy[key] < 0: return false
	if not Farm.valid(world.economy, world.hour): return false
	if world.economy.has("owners"):
		if not world.economy.owners is Dictionary: return false
		for owner in world.economy.owners.values():
			if not world.people.has(owner): return false
	if world.has("season") and (not world.season is int or world.season not in range(4)): return false
	if world.has("soil_water") and (not world.soil_water is float or not (world.soil_water >= 0. and world.soil_water <= 1.)): return false
	for h in world.households.values():
		if h.has("hemp") and (not h.hemp is int or h.hemp < 0): return false
	for p in world.people.values():
		if not p is Dictionary or not p.get("needs") is Dictionary: return false
		for key in NEED_KEYS:
			if not p.needs.get(key) is int or p.needs[key] < 0 or p.needs[key] > 100: return false
		for key in ["busy_until", "care_hour", "game_day", "private_until", "sober_at"]:
			if p.has(key) and not p[key] is int: return false
		for key in ["drought_hours", "hungry_hours"]:
			if p.has(key) and (not p[key] is int or p[key] < 0): return false
		if p.has("need_fatal") and p.need_fatal not in ["缺水", "断粮"]: return false
		if p.has("seeks_company") and not p.seeks_company is bool: return false
		if p.has("intimacy_willing") and not p.intimacy_willing is bool: return false
		if p.has("daily_log") and not p.daily_log is Array: return false
		if p.has("feeling"):
			if not p.feeling is Dictionary or not p.feeling.get("mood") is String or not p.feeling.get("reason") is String: return false
			if not p.feeling.get("since") is int or not p.feeling.get("until") is int or p.feeling.until <= p.feeling.since: return false
	return true
