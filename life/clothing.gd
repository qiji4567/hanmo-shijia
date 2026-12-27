extends RefCounted
## A piece has one owner and one location. Outfit slots reference those same pieces.
const Daily = preload("res://life/daily_life.gd")
const SLOT := {"里衣":"inner", "里裤":"trousers", "短褐":"coat", "棉衣":"winter", "草鞋":"shoes", "布帽":"hat", "襁褓":"wrap"}
const RECIPES := {"里衣":[1,0], "里裤":[1,0], "短褐":[2,0], "棉衣":[2,1], "布帽":[1,0], "襁褓":[1,0]}
const INSULATION := {"里衣":1, "里裤":1, "短褐":1, "棉衣":3, "襁褓":3}

static func holder(item: Dictionary) -> String:
	return item.get("borrower", item.owner)

static func _home(p: Dictionary) -> String:
	return "home_" + str(p.home)

static func _available_for_loan(s: Dictionary, p: Dictionary) -> bool:
	return p.alive and p.age_years >= 16 and p.place == _home(p) and p.busy_until <= s.hour and p.activity != "安睡"

static func _issue(s: Dictionary, kind: String, owner: String, location: String) -> String:
	var w: Dictionary = s.wardrobe
	var id := "garment_%d" % w.next
	w.next += 1
	w.items[id] = {"kind":kind, "owner":owner, "at":location}
	return id

static func setup(s: Dictionary) -> void:
	s.wardrobe = {"next":1, "items":{}}
	for home in s.households:
		var family: Dictionary = s.households[home]
		family.cloth = 4
		family.padding = 2
		_issue(s, "襁褓", "house:" + home, "home_" + home)
	for id in s.order:
		var p: Dictionary = s.people[id]
		p.dressed = {}
		p.warmth = 0
		for kind in ["里衣","里裤","短褐","草鞋"]:
			var item := _issue(s, kind, id, "worn:" + id)
			p.dressed[SLOT[kind]] = item
		if p.age_years >= 16:
			_issue(s, "布帽", id, "home_" + str(p.home))
		p.warmth = warmth(s, id)
	for home in s.households:
		var head: String = s.households[home].head
		if s.people.has(head): _issue(s, "棉衣", head, "home_" + home)

static func birth(s: Dictionary, id: String) -> void:
	var p: Dictionary = s.people[id]
	p.dressed = {}
	p.warmth = 0
	var chest := "home_" + str(p.home)
	for key in s.wardrobe.items:
		var item: Dictionary = s.wardrobe.items[key]
		if item.kind == "襁褓" and item.at == chest and item.owner == "house:" + str(p.home):
			item.owner = id
			item.at = "worn:" + id
			p.dressed.wrap = key
			p.warmth = warmth(s, id)
			break

static func grow(s: Dictionary, id: String) -> void:
	var p: Dictionary = s.people[id]
	var chest := "home_" + str(p.home)
	if p.dressed.has("wrap"):
		var old_wrap: Dictionary = s.wardrobe.items[p.dressed.wrap]
		old_wrap.owner = "house:" + str(p.home)
		old_wrap.at = chest
		p.dressed.erase("wrap")
	var carer: Dictionary = s.people.get(p.caregiver,{})
	if carer.get("alive",false) and carer.home == p.home:
		for kind in ["里衣","里裤"]:
			if p.dressed.has(SLOT[kind]) or s.households[p.home].cloth < 1: continue
			s.households[p.home].cloth -= 1
			var key := _issue(s,kind,id,"worn:" + id)
			p.dressed[SLOT[kind]] = key
			p.memories.append("%s用家中的布缝了一件%s。" % [carer.name,kind])
	p.warmth = warmth(s,id)

static func prepare_for_day(s: Dictionary) -> void:
	if not s.has("temperature") or posmod(int(s.hour),24) not in [6,7,8,9,16,17]: return
	var outside := float(s.temperature)
	if outside > 5.0 and outside < 17.0: return
	for id in s.order:
		var p: Dictionary = s.people[id]
		if not p.alive or p.age_years < 7 or p.busy_until >= s.hour or p.place != "home_" + str(p.home): continue
		if maxi(p.needs.thirst,p.needs.hunger) >= 70: continue
		var coat: String = p.dressed.get("winter","")
		if outside >= 17.0 and coat != "":
			act(s,id,"remove_" + coat)
		elif outside <= 5.0 and coat == "":
			for key in s.wardrobe.items:
				var item: Dictionary = s.wardrobe.items[key]
				if holder(item) == id and item.at == p.place and item.kind == "棉衣":
					act(s,id,"wear_" + key)
					coat = key
					break
			if coat == "": continue
		else: continue
		p.daily_action = "dress"
		p.busy_until = s.hour

static func inherit(s: Dictionary, id: String, heir: String) -> void:
	var p: Dictionary = s.people[id]
	var heir_home := str(s.people[heir].home) if s.people.has(heir) else str(p.home)
	for item in s.wardrobe.items.values():
		if item.has("borrower") and (item.owner == id or item.borrower == id):
			_end_loan(s,item)
		if item.owner == id:
			item.owner = heir if heir != "" else "house:" + heir_home
			item.at = "home_" + heir_home
	p.dressed = {}
	p.warmth = 0

static func _end_loan(s: Dictionary, item: Dictionary) -> void:
	var borrower: Dictionary = s.people[item.borrower]
	if item.at == "worn:" + str(borrower.id):
		borrower.dressed.erase(SLOT[item.kind])
		borrower.warmth = warmth(s,borrower.id)
	item.at = _home(s.people[item.owner])
	item.erase("borrower")

static func outfit(s: Dictionary, id: String) -> Dictionary:
	var outfit_names := {"inner":"", "trousers":"", "coat":"", "winter":"", "shoes":"", "hat":"", "wrap":""}
	for slot in s.people[id].get("dressed", {}):
		var item: Dictionary = s.wardrobe.items[s.people[id].dressed[slot]]
		outfit_names[slot] = item.kind
	if outfit_names.winter != "": outfit_names.coat = outfit_names.winter
	return outfit_names

static func warmth(s: Dictionary, id: String) -> int:
	var total := 0
	for item in s.people[id].dressed.values():
		total += int(INSULATION.get(s.wardrobe.items[item].kind, 0))
	return total

static func actions(s: Dictionary, id: String) -> Dictionary:
	var choices := {}
	var p: Dictionary = s.people[id]
	var chest := _home(p)
	if not p.alive or p.age_years < 3 or p.place != chest: return choices
	var family: Dictionary = s.households[p.home]
	var loan_partners: Array[String] = []
	if _available_for_loan(s,p):
		for other: String in s.order:
			if other != id and _available_for_loan(s,s.people[other]):
				loan_partners.append(other)
	for key in s.wardrobe.items:
		var item: Dictionary = s.wardrobe.items[key]
		if holder(item) != id or item.kind == "襁褓": continue
		var slot: String = SLOT[item.kind]
		if item.at == "worn:" + id:
			choices["remove_" + key] = "脱下%s，放入家中衣箱" % item.kind
		elif item.at == chest:
			if not p.dressed.has(slot): choices["wear_" + key] = "穿戴%s" % item.kind
			if item.owner == id and p.age_years >= 16:
				for other in s.order:
					var receiver: Dictionary = s.people[other]
					if other != id and receiver.alive and receiver.home == p.home and receiver.place == chest and receiver.age_years >= 3:
						choices["give_" + key + "_to_" + other] = "把%s送给%s" % [item.kind, receiver.name]
				for other in loan_partners:
					choices["lend_" + key + "_to_" + other] = "把%s借给%s" % [item.kind,s.people[other].name]
		if item.has("borrower") and item.owner in loan_partners:
			choices["return_" + key] = "把%s还给%s" % [item.kind,s.people[item.owner].name]
	if p.age_years >= 16:
		for kind in RECIPES:
			var cost: Array = RECIPES[kind]
			if family.cloth < cost[0] or family.padding < cost[1]: continue
			var materials := "布 %d" % cost[0]
			if cost[1] > 0: materials += "、填料 %d" % cost[1]
			choices["make_" + str(SLOT[kind])] = "缝%s（%s）" % [kind,materials]
	return choices

static func act(s: Dictionary, id: String, action: String) -> String:
	if not actions(s,id).has(action): return "这件衣物或所需材料不在手边。"
	var p: Dictionary = s.people[id]
	var chest := _home(p)
	if action.begins_with("make_"):
		var kind: String = SLOT.find_key(action.trim_prefix("make_"))
		var cost: Array = RECIPES[kind]
		s.households[p.home].cloth -= cost[0]
		s.households[p.home].padding -= cost[1]
		_issue(s, kind, "house:" + str(p.home) if kind == "襁褓" else id, chest)
		p.activity = "缝好" + kind
	elif action.begins_with("give_"):
		var parts := action.trim_prefix("give_").split("_to_",false,1)
		var item: Dictionary = s.wardrobe.items[parts[0]]
		item.owner = parts[1]
		p.activity = "把%s送给%s" % [item.kind,s.people[parts[1]].name]
		Daily.record_activity(s,s.people[parts[1]],"收到%s赠的%s" % [p.name,item.kind])
	elif action.begins_with("lend_"):
		var parts := action.trim_prefix("lend_").split("_to_",false,1)
		var item: Dictionary = s.wardrobe.items[parts[0]]
		var borrower: Dictionary = s.people[parts[1]]
		item.borrower = borrower.id
		item.at = _home(borrower)
		p.place = item.at
		p.activity = "把%s借给%s" % [item.kind,borrower.name]
		Daily.record_activity(s,borrower,"借到%s的%s" % [p.name,item.kind])
	elif action.begins_with("return_"):
		var item: Dictionary = s.wardrobe.items[action.trim_prefix("return_")]
		var owner: Dictionary = s.people[item.owner]
		_end_loan(s,item)
		p.place = item.at
		p.activity = "把%s还给%s" % [item.kind,owner.name]
		Daily.record_activity(s,owner,"%s还回了%s" % [p.name,item.kind])
	else:
		var putting_on := action.begins_with("wear_")
		var key := action.trim_prefix("wear_") if putting_on else action.trim_prefix("remove_")
		var item: Dictionary = s.wardrobe.items[key]
		if putting_on:
			item.at = "worn:" + id
			p.dressed[SLOT[item.kind]] = key
		else:
			item.at = chest
			p.dressed.erase(SLOT[item.kind])
		p.activity = ("穿上" if putting_on else "收好") + str(item.kind)
	p.warmth = warmth(s, id)
	p.daily_action = "dress"
	Daily.record_activity(s,p,p.activity)
	return ""

static func valid(s: Dictionary) -> bool:
	var w = s.get("wardrobe")
	if not w is Dictionary or not w.get("items") is Dictionary or not w.get("next") is int or w.next < 1:
		return false
	for home in s.households.values():
		for material in ["cloth","padding"]:
			if not home.get(material) is int or home[material] < 0: return false
	for key in w.items:
		var item = w.items[key]
		if not key is String or not key.begins_with("garment_") or not item is Dictionary: return false
		var serial: String = key.trim_prefix("garment_")
		if not serial.is_valid_int() or serial != str(int(serial)) or int(serial) < 1 or int(serial) >= w.next: return false
		if not SLOT.has(item.get("kind")) or not item.get("owner") is String or not item.get("at") is String: return false
		var owner: String = item.owner
		if owner.begins_with("house:"):
			var home := owner.trim_prefix("house:")
			if item.has("borrower") or not s.households.has(home) or item.at != "home_" + home: return false
			continue
		if not s.people.has(owner) or not s.people[owner].alive: return false
		if item.has("borrower"):
			if not item.borrower is String or item.borrower == owner or item.kind == "襁褓": return false
		var holding_id := holder(item)
		if not s.people.has(holding_id): return false
		var person: Dictionary = s.people[holding_id]
		if not person.alive or not person.get("dressed") is Dictionary: return false
		if item.at == "worn:" + holding_id:
			if person.dressed.get(SLOT[item.kind]) != key: return false
		elif item.at != _home(person): return false
	for id in s.people:
		var p: Dictionary = s.people[id]
		if not p.get("dressed") is Dictionary: return false
		for slot in p.dressed:
			var item = w.items.get(p.dressed[slot])
			if item == null or holder(item) != id or item.at != "worn:" + str(id) or SLOT[item.kind] != slot: return false
		if p.get("warmth") != warmth(s,id): return false
	return true
