extends RefCounted
## 柳溪村按时辰演算。一年十二个三十日月；户籍、亲缘与个人遗产跟随稳定身份。
const Daily = preload("res://life/daily_life.gd")
const Clothing = preload("res://life/clothing.gd")
const Hazards = preload("res://life/village_hazards.gd")
const YEAR := 360
const HOUSES := {"he":"何家","lin":"林家","du":"杜家","song":"宋家","gao":"高家"}
const PLACES := {"well":"村井","field":"粟田","latrine":"公厕","market":"村集","tavern":"酒肆",
	"inn":"客栈","gaming":"博局","entertainment":"乐舍","clinic":"医舍"}
# 名、岁、户、营生、岗位、出生性别、立户时已经经历的旧事。
const FOUNDERS := {
	"he_zhao":["何昭",34,"he","农人","field","男","随父认田界，成家后接下了东畦。"],
	"lin_xiu":["林绣",29,"he","织工","home_he","女","从林家带来的织梭还在床头，夫家与娘家隔井相望。"],
	"he_miao":["何苗",9,"he","孩童","home_he","女","跟母亲认得了井沿上的水尺。"],
	"he_bo":["何伯",76,"he","长者","home_he","男","耕过东畦四十年，如今把农具交给了儿子。"],
	"lin_po":["林婆",56,"lin","摊主","market","女","靠村集的粮摊养大了一儿一女。"],
	"lin_qiao":["林桥",23,"lin","车夫","market","男","自小跟姐姐挑粮赶集，如今有了自己的车。"],
	"du_qing":["杜清",55,"du","医者","clinic","女","在村井旁开医舍，留下外甥学着配药。"],
	"du_yan":["杜砚",19,"du","学徒","clinic","男","幼时随母到宋家借住，后跟姨母在医舍学徒。"],
	"song_gui":["宋桂",43,"song","客栈掌柜","inn","女","接下父母的客舍，曾收留杜家的孩子。"],
	"song_yun":["宋云",36,"song","酒肆掌柜","tavern","男","用兄妹合攒的钱开酒肆。"],
	"song_qin":["宋琴",26,"song","艺人","entertainment","女","跟乐师学曲，回乡后在乐舍当值。"],
	"gao_hu":["高虎",48,"gao","更夫","market","男","巡更十余年，雨夜也记得各户门向。"],
	"gao_sheng":["高生",24,"gao","博局掌柜","gaming","男","跟父亲学会算筹，在市口替客人理局。"]
}
const NEEDS := ["hunger", "thirst", "bladder", "bowel", "fatigue", "social"]
const CHILD_NAMES := ["禾","芹","舟","柳","青","芦","梨","竹","荷","松","梅","川"]
var state: Dictionary = {}

func setup(seed_value: int, start_hour: int = 10) -> void:
	var start := maxi(0, start_hour)
	var today := floori(start / 24.0)
	state = {"version":1, "town":"柳溪村", "seed":seed_value, "hour":start, "registered_hour":start,
		"people":{}, "households":{}, "places":PLACES.duplicate(), "economy":{}, "order":[],
		"events":[], "births":0, "deaths":0}
	for home in HOUSES:
		state.households[home] = {"name":HOUSES[home], "grain":85 + _draw(home,"仓",today,21),
			"water":40, "head":"", "capacity":7, "estate_cash":0}
		state.places["home_" + str(home)] = HOUSES[home] + "院落"
	for id in FOUNDERS:
		var f: Array = FOUNDERS[id]
		var born_day := today - int(f[1]) * YEAR - _draw(id,"生辰",today,YEAR)
		var p := _person(id,f[0],born_day,f[2],f[3],f[4],f[5],[])
		p.cash = 12 + _draw(id,"私房",today,32) if p.age_years >= 16 else 2
		p.memories.append(f[6])
		p.biography.append(f[6])
		p.health = 76 if id == "he_bo" else 85 + _draw(id,"体况",today,15)
		p.intimacy_willing = id == "song_qin"
		_register(p)
		# Opening households carry last autumn's grain through the first spring and summer.
		state.households[p.home].grain += 340
	# Two siblings may have parents who were already dead when the census opened.
	for id in ["song_gui","song_yun","song_qin"]: state.people[id].kin_marks = ["宋家先亲"]
	for id in ["du_yan","du_qing"]: state.people[id].kin_marks = ["杜家外亲"]
	state.people.lin_qiao.familiarity.song_qin = 5
	state.people.song_qin.familiarity.lin_qiao = 5
	state.people.lin_qiao.marriage_wish = "song_qin"
	state.people.song_qin.marriage_wish = "lin_qiao"
	var courtship := "林桥往乐舍送过几季粮，两人各向家里说过愿意成亲。"
	state.people.lin_qiao.biography.append(courtship)
	state.people.song_qin.biography.append(courtship)
	state.people.he_zhao.parents = ["he_bo"]
	state.people.he_zhao.spouse = "lin_xiu"
	state.people.lin_xiu.spouse = "he_zhao"
	state.people.he_miao.parents = ["he_zhao","lin_xiu"]
	state.people.lin_xiu.parents = ["lin_po"]
	state.people.lin_qiao.parents = ["lin_po"]
	state.people.gao_sheng.parents = ["gao_hu"]
	state.people.du_yan.hosts = ["song"]
	state.people.lin_qiao.hosts = ["he"]
	state.people.lin_qiao.market_deputy = true
	state.people.he_bo.caregiver = "he_zhao"
	state.people.he_bo.natural_end = today + 180 + _draw("he_bo","余寿",today,540)
	state.people.he_miao.caregiver = "lin_xiu"
	state.people.lin_xiu.expecting_with = "he_zhao"
	state.people.lin_xiu.due_day = today + 18 + _draw("lin_xiu","临产",today,15)
	state.people.lin_xiu.memories.append("已身怀六甲，全家备好了襁褓。")
	state.households.he.head = "he_zhao"
	state.economy.owners = {"market":"lin_po","tavern":"song_yun","inn":"song_gui","clinic":"du_qing",
		"gaming":"gao_sheng","entertainment":"song_qin"}
	Daily.setup(state)
	var reserved := mini(int(state.economy.grain), int(state.economy.plots) * Daily.Farm.SEED_PER_PLOT)
	state.economy.grain -= reserved
	state.economy.farm.seed = reserved
	Clothing.setup(state)
	for p: Dictionary in state.people.values():
		if Daily.sleeping_hours(p,state.hour):
			p.daily_action = "sleep"
			p.activity = "安睡"
		elif Daily._can_work(state,p):
			p.place = p.work_place
			p.daily_action = "work"
			p.activity = p.job + "当值"

func _draw(id: String, purpose: String, day: int, span: int) -> int:
	return posmod(("%s|%s|%s|%s" % [state.seed,id,purpose,day]).hash(), span)

func _person(id: String, person_name: String, born_day: int, home: String, job: String, work: String, sex: String, parents: Array) -> Dictionary:
	var needs := {}
	for key in NEEDS:
		needs[key] = 8 + _draw(id,key,born_day,18)
	var today := floori(float(state.hour) / 24.0)
	return {"id":id, "name":person_name, "born_day":born_day, "age_years":floori((today-born_day)/float(YEAR)),
		"alive":true, "sex":sex, "home":home, "job":job, "work_place":work, "place":"home_"+home,
		"cash":0, "health":96, "needs":needs, "mood":"安稳", "activity":"在家歇息", "memories":[], "biography":[],
		"parents":parents.duplicate(), "spouse":"", "kin_marks":[], "expecting_with":"",
		"familiarity":{}, "last_visit":{}, "declined":[], "marriage_wish":"", "caregiver":"", "hosts":[], "intimacy_willing":false,
		"busy_until":-1, "care_day":-1, "illness":"", "ill_days":0, "due_day":-1, "last_birth":-10000,
		"natural_end":born_day + (81 + _draw(id,"寿数",born_day,13)) * YEAR + _draw(id,"寿日",born_day,YEAR),
		"died_hour":-1, "death_cause":"", "heir":"", "bequest":0}

func _register(person: Dictionary) -> void:
	state.people[person.id] = person
	state.order.append(person.id)
	if state.households[person.home].head == "":
		state.households[person.home].head = person.id

func farm_view() -> Dictionary:
	return Daily.Farm.view(state)

func resident_ids(include_dead: bool = false) -> Array[String]:
	var result: Array[String] = []
	for id in state.order:
		if include_dead or state.people[id].alive:
			result.append(id)
	return result

func _members(home: String) -> Array[String]:
	var members: Array[String] = []
	for id in state.order:
		var p: Dictionary = state.people[id]
		if p.alive and p.home == home: members.append(id)
	return members

func _event(kind: String, who: Array, message: String) -> void:
	state.events.append({"kind":kind,"hour":state.hour,"who":who.duplicate(),"text":message})
	var stamp := "第 %d 日　%s" % [floori(float(state.hour)/24.0)+1, message]
	for id in who:
		var p: Dictionary = state.people[id]
		p.biography.append(stamp)
		p.memories.append(stamp)
		if p.memories.size() > 20: p.memories.pop_front()

func sync_hazards(events: Array) -> void:
	Hazards.sync(self, events)

func apply_hazard(event: Dictionary) -> bool:
	return Hazards.apply(self, event)

func advance(hours: int) -> void:
	for step in maxi(0, hours):
		state.hour += 1
		Hazards.advance(self)
		if posmod(int(state.hour),168) == 6*24+10: _weddings()
		Clothing.prepare_for_day(state)
		Daily.tick(state)
		for id in state.order:
			var p: Dictionary = state.people[id]
			if p.alive and p.health == 0 and p.get("need_fatal","") in ["缺水","断粮"]:
				_die(p,"因%s去世" % p.need_fatal)
		if posmod(int(state.hour),24) == 12: _meet_at_noon()
		if int(state.hour) % 24 == 0:
			_new_day(floori(float(state.hour) / 24.0))

func _new_day(today: int) -> void:
	# The new child begins its own daily cycle on the next day.
	for id in resident_ids():
		var p: Dictionary = state.people[id]
		var age := floori((today - int(p.born_day)) / float(YEAR))
		if age != int(p.age_years):
			p.age_years = age
			if age == 3:
				Clothing.grow(state,id)
				p.job = "幼童"
				_event("growth",[id],"%s满三岁，可以走出襁褓了。" % p.name)
			elif age == 7:
				p.job = "孩童"
				_event("growth",[id],"%s满七岁，开始跟家人识字认路。" % p.name)
			elif age == 18:
				p.job = "农人"
				p.work_place = "field"
				_event("growth",[id],"%s成年，开始独立做工。" % p.name)
		if int(p.natural_end) - today < 360:
			p.health = mini(int(p.health), 45 + maxi(0,int(p.natural_end)-today) / 8)
		if today >= int(p.natural_end) or p.health <= 0:
			_die(p, "寿终" if today >= int(p.natural_end) else "病殁")
			continue
		_illness(p, today)
		if p.health <= 0:
			_die(p, "病殁")
			continue
		if p.due_day >= 0 and today >= p.due_day:
			_birth(p,today)
		elif p.sex == "女" and p.due_day < 0 and age >= 20 and age <= 40 and today - int(p.last_birth) > 800:
			var mate: Dictionary = state.people.get(p.spouse,{})
			if mate.get("alive",false) and mate.sex == "男" and mate.home == p.home and _members(p.home).size() < int(state.households[p.home].capacity):
				if p.health >= 65 and _draw(id,"新孕",today,720) == 0:
					p.expecting_with = mate.id
					p.due_day = today + 270
					_event("pregnancy",[id,mate.id],"%s有孕，家中开始准备婴孩用品。" % p.name)

func _illness(p: Dictionary, today: int) -> void:
	var ill: bool = p.illness != ""
	if not ill:
		var odds := 120 if p.age_years < 7 or p.age_years >= 65 else 240
		if _draw(p.id,"受寒",today,odds) != 0: return
		p.illness = "风寒"
		p.ill_days = 0
		Daily.feel(state,p,"忧虑","染了风寒，耽搁家事。",48)
		_event("illness",[p.id],"%s染了风寒，需要休息照料。" % p.name)
	p.ill_days += 1
	var cared: bool = p.care_day >= today - 1 or p.place == "clinic"
	var fed: bool = p.needs.hunger < 75 and p.needs.thirst < 75
	if cared or (fed and p.ill_days >= 4):
		p.health = mini(100, int(p.health) + 3)
	else:
		p.health = maxi(0, int(p.health) - (3 if p.age_years >= 65 else 2))
	if (cared and p.ill_days >= 2) or (fed and p.ill_days >= 7):
		p.illness = ""
		p.ill_days = 0
		_event("recovery",[p.id],"%s风寒渐愈，可以恢复平常的作息。" % p.name)

func _birth(mother: Dictionary, today: int) -> void:
	var father: Dictionary = state.people.get(mother.expecting_with,{})
	state.births += 1
	var id := "child_%d" % state.births
	var surname: String = str(father.get("name", mother.name)).left(1)
	var child_name: String = surname + str(CHILD_NAMES[_draw(id,"取名",today,CHILD_NAMES.size())])
	var parents := [mother.id]
	if not father.is_empty(): parents.append(father.id)
	var baby := _person(id,child_name,today,mother.home,"婴儿","home_"+str(mother.home),
		"女" if _draw(id,"生",today,2) == 0 else "男",parents)
	baby.caregiver = mother.id
	_register(baby)
	Clothing.birth(state,id)
	mother.due_day = -1
	mother.expecting_with = ""
	mother.last_birth = today
	var present := [id,mother.id]
	if father.get("alive", false) and father.home == mother.home: present.append(father.id)
	for parent_id in parents:
		if state.people[parent_id].alive:
			Daily.feel(state,state.people[parent_id],"欢喜","家中新添了" + child_name + "。",96)
	_event("birth",present,"%s在%s生下%s，亲属在户籍上记了生日。" % [mother.name,HOUSES[mother.home],child_name])

func _successor(p: Dictionary) -> String:
	for id in resident_ids():
		if p.id in state.people[id].parents: return id
	for id in [p.spouse] + p.parents + _members(p.home):
		if id != p.id and state.people.get(id,{}).get("alive",false): return id
	return ""

func _die(p: Dictionary, cause: String) -> void:
	p.alive = false
	p.died_hour = state.hour
	p.age_years = floori((floori(float(state.hour) / 24.0) - int(p.born_day))/float(YEAR))
	p.death_cause = cause
	p.activity = cause
	p.mood = "已故"
	var heir := _successor(p)
	var amount := int(p.cash)
	p.cash = 0
	p.bequest = amount
	p.heir = heir
	var family: Dictionary = state.households[p.home]
	var people := [p.id]
	if heir != "":
		state.people[heir].cash += amount
		people.append(heir)
	else:
		family.estate_cash += amount
	Clothing.inherit(state, p.id, heir)
	for venue in state.economy.owners.keys():
		if state.economy.owners[venue] != p.id: continue
		var replacement := ""
		for candidate in resident_ids():
			var worker: Dictionary = state.people[candidate]
			if worker.age_years >= 18 and worker.work_place == venue:
				replacement = candidate
				break
		if replacement == "" and venue in ["inn","market","gaming","tavern"] and heir != "" and state.people[heir].age_years >= 18 and not heir in state.economy.owners.values():
			replacement = heir
		if replacement != "":
			state.economy.owners[venue] = replacement
			state.people[replacement].work_place = venue
			state.people[replacement].job = p.job
			_event("succession",[replacement],"%s接手%s的当值。" % [state.people[replacement].name,state.places[venue]])
		else:
			state.economy.owners.erase(venue)
	for id in resident_ids():
		var kin: Dictionary = state.people[id]
		if kin.home == p.home or id == p.spouse or p.id in kin.parents or id in p.parents:
			Daily.feel(state,kin,"悲痛",str(p.name) + cause + "，正在守丧。",96)
	if family.head == p.id:
		_choose_head(p.home)
	for id in _members(p.home):
		var survivor: Dictionary = state.people[id]
		if survivor.caregiver == p.id:
			survivor.caregiver = _caregiver_for(survivor)
			if survivor.caregiver == "" and survivor.age_years < 16:
				_foster(survivor)
	state.deaths += 1
	var recipient: String = state.people[heir].name if heir != "" else HOUSES[p.home] + "公账"
	_event("death",people,"%s%s，享年 %d 岁。遗下的 %d 钱交给%s。" % [p.name,cause,p.age_years,amount,recipient])

func _choose_head(home: String) -> void:
	var members := _members(home)
	var head := ""
	for id in members:
		if head == "" or state.people[id].age_years > state.people[head].age_years:
			head = id
	state.households[home].head = head

func _caregiver_for(p: Dictionary) -> String:
	for id in p.parents + _members(p.home):
		var candidate: Dictionary = state.people[id]
		if candidate.alive and candidate.home == p.home and candidate.age_years >= 16 and id != p.id:
			return id
	return ""

func _foster(child: Dictionary) -> void:
	# Kin take precedence. The inn household also offers a bed when its own head can care for a child.
	var hosts: Array = child.parents.duplicate()
	for parent in child.parents:
		hosts.append_array(state.people[parent].parents)
	hosts.append(state.households.song.head)
	for host_id in hosts:
		var host: Dictionary = state.people.get(host_id,{})
		if not host.get("alive",false) or host.age_years < 16 or host.home == child.home: continue
		if _members(host.home).size() >= state.households[host.home].capacity: continue
		_move_home(child,host.home)
		child.caregiver = host_id
		_event("foster",[child.id,host_id],"%s接%s同住，接下照料孩子的担子。" % [host.name,child.name])
		return

func _move_home(p: Dictionary, next: String) -> void:
	var previous: String = p.home
	var old_house := "home_" + previous
	p.home = next
	p.place = "home_" + next
	if p.work_place == old_house: p.work_place = p.place
	for item in state.wardrobe.items.values():
		if Clothing.holder(item) == p.id and item.at == old_house: item.at = p.place
	if state.households[previous].head == p.id: _choose_head(previous)
	if state.households[next].head == "": _choose_head(next)

func _marriageable(p: Dictionary) -> bool:
	return p.alive and p.age_years >= 18 and not state.people.get(p.spouse,{}).get("alive",false)

func _ancestry(p: Dictionary) -> Dictionary:
	var family := {p.id:true}
	for mark in p.kin_marks: family[mark] = true
	for id in p.parents:
		family[id] = true
		var parent: Dictionary = state.people[id]
		for elder in parent.parents: family[elder] = true
		for mark in parent.kin_marks: family[mark] = true
	return family

func _may_court(a: Dictionary, b: Dictionary) -> bool:
	if a.id == b.id or a.caregiver == b.id or b.caregiver == a.id or not _marriageable(a) or not _marriageable(b): return false
	var relatives := _ancestry(a)
	for elder in _ancestry(b):
		if relatives.has(elder): return false
	return true

func _available_for_visit(p: Dictionary) -> bool:
	return p.place != "latrine" and p.activity != "安睡" and int(p.get("private_until",-1)) <= state.hour and p.busy_until <= state.hour

func _know(a: Dictionary, b: Dictionary, day: int) -> void:
	a.last_visit[b.id] = day
	a.familiarity[b.id] = mini(6,int(a.familiarity.get(b.id,0)) + 1)

func _meet_at_noon() -> void:
	var day := floori(float(state.hour) / 24.0)
	var met := {}
	for id in state.order:
		var p: Dictionary = state.people[id]
		if met.has(id) or not _marriageable(p) or not _available_for_visit(p): continue
		for other in state.order:
			var q: Dictionary = state.people[other]
			if met.has(other) or p.place != q.place or not _available_for_visit(q) or not _may_court(p,q): continue
			if p.last_visit.get(other,-1) == day: continue
			_know(p,q,day)
			_know(q,p,day)
			for resident in [p,q]:
				var friend: Dictionary = q if resident.id == id else p
				if resident.marriage_wish != "" or friend.id in resident.declined: continue
				if resident.familiarity[friend.id] >= 5 and _draw(resident.id + friend.id,"婚意",day,12) == 0:
					resident.marriage_wish = friend.id
					_event("wish",[resident.id,friend.id],"%s与%s多次往来，表明成家之意。" % [resident.name,friend.name])
			met[id] = true
			met[other] = true
			break

func _weddings() -> void:
	for id in state.order:
		var p: Dictionary = state.people[id]
		var q: Dictionary = state.people.get(p.marriage_wish,{})
		if q.is_empty() or q.marriage_wish != id or not _may_court(p,q): continue
		if p.busy_until >= state.hour or q.busy_until >= state.hour or not _available_for_visit(p) or not _available_for_visit(q): continue
		if _married_home(p,q) != "":
			_court(p,"marry_" + str(q.id))
			p.busy_until = state.hour
			q.busy_until = state.hour

func _married_home(a: Dictionary, b: Dictionary) -> String:
	if a.home == b.home: return a.home
	for moving in [a,b]:
		var destination: String = b.home if moving == a else a.home
		if _has_dependent(moving.id): continue
		if _members(destination).size() < int(state.households[destination].capacity): return destination
	return ""

func _court_options(p: Dictionary) -> Dictionary:
	var result := {}
	if not _marriageable(p): return result
	if p.marriage_wish != "":
		result["withdraw_wish"] = "收回对%s的婚意" % state.people[p.marriage_wish].name
	var day := floori(float(state.hour) / 24.0)
	for id in state.order:
		var q: Dictionary = state.people[id]
		if not _may_court(p,q): continue
		var known := int(p.familiarity.get(id,0))
		if _available_for_visit(q) and p.last_visit.get(id,-1) != day:
			if known > 0 or p.place == q.place or q.place in ["market","well","field","inn","tavern","clinic"]:
				result["visit_" + str(id)] = "与%s叙话" % q.name
		if known < 3: continue
		if p.marriage_wish != id:
			result["wish_" + str(id)] = "向%s表明婚意" % q.name
		elif q.marriage_wish == p.id and _available_for_visit(q):
			var home := _married_home(p,q)
			if home != "": result["marry_" + str(id)] = "与%s成家，居%s" % [q.name,HOUSES[home]]
	return result

func _court(p: Dictionary, action: String) -> void:
	if action == "withdraw_wish":
		if not p.marriage_wish in p.declined: p.declined.append(p.marriage_wish)
		p.marriage_wish = ""
		p.activity = "收回婚意"
		return
	var verb := action.get_slice("_",0)
	var q: Dictionary = state.people[action.trim_prefix(verb + "_")]
	if verb == "visit":
		var day := floori(float(state.hour) / 24.0)
		_know(p,q,day)
		_know(q,p,day)
		p.place = q.place
		p.activity = "与%s叙话" % q.name
		q.activity = "与%s叙话" % p.name
		q.daily_action = "visit"
		q.busy_until = int(state.hour) + 1
		return
	if verb == "wish":
		p.declined.erase(q.id)
		p.marriage_wish = q.id
		p.activity = "向%s表明婚意" % q.name
		_event("wish",[p.id,q.id],"%s表明愿与%s成家。" % [p.name,q.name])
		return
	var residence := _married_home(p,q)
	for partner in [p,q]:
		if partner.home != residence: _move_home(partner,residence)
		partner.place = "home_" + residence
		partner.marriage_wish = ""
		partner.activity = "成婚"
		partner.daily_action = "marriage"
		partner.busy_until = int(state.hour) + 1
		Daily.feel(state,partner,"欢喜","与心意相合的人同住成家。",96)
	p.spouse = q.id
	q.spouse = p.id
	_event("marriage",[p.id,q.id],"%s与%s两相情愿成家，同住%s。" % [p.name,q.name,HOUSES[residence]])

func actions(id: String) -> Dictionary:
	var p: Dictionary = state.people.get(id,{})
	if not p.get("alive",false) or int(p.busy_until) > int(state.hour): return {}
	var options: Dictionary = Daily.actions(state,id).duplicate()
	options.merge(Clothing.actions(state,id))
	options.merge(Hazards.actions(state,p))
	options.merge(_court_options(p))
	var family: Dictionary = state.households[p.home]
	if p.age_years >= 16:
		for other in _members(p.home):
			var relative: Dictionary = state.people[other]
			if other != id and (relative.illness != "" or relative.age_years < 3) and relative.care_day != floori(float(state.hour)/24.0) and family.grain >= 1 and family.water >= 1:
				options["care_" + other] = "带粮水照护%s" % relative.name
		if p.spouse == "" and not _has_dependent(id):
			for home in p.hosts:
				if home != p.home and _members(home).size() < int(state.households[home].capacity) and state.households[home].head != "":
					options["move_" + str(home)] = "应邀迁居" + str(HOUSES[home])
	return options

func _has_dependent(id: String) -> bool:
	for member in _members(state.people[id].home):
		if state.people[member].caregiver == id and (state.people[member].age_years < 16 or state.people[member].age_years >= 65 or state.people[member].illness != ""): return true
	return false

func act(id: String, action: String) -> String:
	if not actions(id).has(action): return "眼下无法这样做。"
	var p: Dictionary = state.people[id]
	var message := ""
	if action.begins_with("relief_"):
		Hazards.respond(self,p,action.trim_prefix("relief_"))
	elif action.begins_with("care_"):
		var relative: Dictionary = state.people[action.trim_prefix("care_")]
		var family: Dictionary = state.households[p.home]
		family.grain -= 1
		family.water -= 1
		p.place = relative.place
		p.activity = "照护" + str(relative.name)
		relative.care_day = floori(float(state.hour)/24.0)
		relative.health = mini(100,int(relative.health)+3)
		relative.needs.hunger = maxi(0,int(relative.needs.hunger)-18)
		relative.needs.thirst = maxi(0,int(relative.needs.thirst)-18)
		_event("care",[id,relative.id],"%s带去家粮和清水，照料%s。" % [p.name,relative.name])
	elif action.begins_with("move_"):
		var previous: String = p.home
		var next := action.trim_prefix("move_")
		_move_home(p,next)
		p.activity = "迁居"
		Daily.feel(state,p,"牵挂","迁离旧宅，惦念原来的家人。",36)
		p.hosts.erase(next)
		if not previous in p.hosts: p.hosts.append(previous)
		_event("move",[id],"%s从%s迁居%s，个人财物随身，户粮留在原仓。" % [p.name,HOUSES[previous],HOUSES[next]])
	elif action == "withdraw_wish" or action.get_slice("_",0) in ["visit","wish","marry"]:
		_court(p,action)
	elif Clothing.actions(state,id).has(action):
		message = Clothing.act(state,id,action)
	else:
		message = Daily.act(state,id,action)
	if message == "":
		p.busy_until = int(state.hour) + 1
		if not action.begins_with("daily_"): p.daily_action = action.get_slice("_",0)
	return message

func restore(data: Dictionary) -> bool:
	if data.get("version") != 1 or data.get("town") != "柳溪村" or not data.get("seed") is int:
		return false
	for key in ["hour","registered_hour","births","deaths"]:
		if not data.get(key) is int or data[key] < 0: return false
	if data.registered_hour > data.hour: return false
	if data.has("season") and (not data.season is int or data.season < 0 or data.season > 3): return false
	if data.has("temperature"):
		if not (data.temperature is int or data.temperature is float) or not is_finite(float(data.temperature)): return false
	for key in ["people","households","economy","places","wardrobe"]:
		if not data.get(key) is Dictionary: return false
	if not data.get("order") is Array or not data.get("events") is Array: return false
	if data.people.size() != data.order.size() or data.people.size() != FOUNDERS.size() + int(data.births):
		return false
	if not data.people.has_all(FOUNDERS.keys()) or not data.places.has_all(PLACES.keys()):
		return false
	if data.households.size() != HOUSES.size() or not data.households.has_all(HOUSES.keys()):
		return false
	var seen := {}
	var deaths := 0
	for id in data.order:
		if not id is String or seen.has(id) or not data.people.get(id) is Dictionary: return false
		seen[id] = true
		var p: Dictionary = data.people[id]
		if p.get("id") != id or not _valid_person(p,data): return false
		if not p.alive: deaths += 1
	if deaths != data.deaths: return false
	for p: Dictionary in data.people.values():
		if p.spouse != "" and p.alive:
			var mate: Dictionary = data.people[p.spouse]
			if mate.alive and mate.spouse != p.id: return false
	for i in int(data.births):
		if not data.people.has("child_%d" % (i+1)): return false
	for home in data.households:
		var house = data.households[home]
		if not house is Dictionary or not data.places.has("home_" + str(home)): return false
		if not house.get("name") is String or not house.get("head") is String: return false
		for key in ["grain","water","capacity","estate_cash","cloth","padding"]:
			if not house.get(key) is int or house[key] < 0: return false
		var anyone := false
		for p: Dictionary in data.people.values():
			if p.home == home and p.alive:
				anyone = true
				break
		if anyone:
			var head: Dictionary = data.people.get(house.head,{})
			if not head.get("alive",false) or head.home != home: return false
		elif house.head != "": return false
	for label in data.places.values():
		if not label is String: return false
	for event in data.events:
		if not event is Dictionary or not event.get("kind") is String or not event.get("text") is String: return false
		if not event.get("hour") is int or event.hour < data.registered_hour or event.hour > data.hour: return false
		if not event.get("who") is Array or not data.people.has_all(event.who): return false
	if not Daily.valid(data) or not Clothing.valid(data) or not Hazards.valid(data): return false
	state = data.duplicate(true)
	return true

func _valid_person(p: Dictionary, data: Dictionary) -> bool:
	for key in ["name","job","work_place","home","place","mood","activity","illness","heir","death_cause","caregiver","spouse","sex","expecting_with","marriage_wish"]:
		if not p.get(key) is String: return false
	if not data.households.has(p.home) or not data.places.has(p.work_place) or not data.places.has(p.place): return false
	for key in ["heir","caregiver","spouse","expecting_with","marriage_wish"]:
		if p[key] != "" and (not data.people.has(p[key]) or p[key] == p.id): return false
	for key in ["age_years","born_day","cash","health","ill_days","due_day","last_birth","care_day","busy_until","natural_end","died_hour","bequest"]:
		if not p.get(key) is int: return false
	if not p.get("alive") is bool or not p.get("intimacy_willing") is bool: return false
	if p.age_years < 0 or p.health < 0 or p.health > 100 or p.cash < 0 or p.ill_days < 0 or p.bequest < 0: return false
	if (p.died_hour < 0) != p.alive or p.died_hour > data.hour: return false
	var census_day := floori(float(data.hour if p.alive else p.died_hour) / 24.0)
	if p.age_years != floori((census_day-int(p.born_day))/float(YEAR)): return false
	for key in ["biography","memories","parents","hosts","kin_marks","declined"]:
		if not p.get(key) is Array: return false
		for item in p[key]:
			if not item is String: return false
	if not data.people.has_all(p.parents) or p.id in p.parents or not data.households.has_all(p.hosts) or not data.people.has_all(p.declined): return false
	for key in ["familiarity","last_visit"]:
		if not p.get(key) is Dictionary: return false
		for other in p[key]:
			if other == p.id or not data.people.has(other) or not p[key][other] is int or p[key][other] < 0: return false
	if not p.get("needs") is Dictionary: return false
	for key in NEEDS:
		var value = p.needs.get(key)
		if not (value is int or value is float) or not is_finite(float(value)) or value < 0 or value > 100: return false
	return true
