extends RefCounted
## Each array index is an enduring field identity. Calendar dates are game days.
## Sika rut and fawning: https://animaldiversity.org/accounts/Cervus_nippon/
## Plains zebra: https://ielc.libguides.com/sdzg/factsheets/plains_zebra/summary
const YEAR := 360
const EVENT_LIMIT := 48
const RangeLife = preload("res://atlas/woodland_range.gd")
const NO_EVENT := 4611686018427387903
const RULES := {
	"deer":{"name":"鹿", "founders":18, "mature":720, "elder":3240, "gestation":220, "capacity":36},
	"zebra":{"name":"斑马", "founders":24, "mature":1080, "elder":6480, "gestation":375, "capacity":48},
}

static func draw(pop: Dictionary, id: int, day: int, stream: int, choices: int) -> int:
	return posmod(hash([pop.kind,pop.seed_value,id,day,stream]),choices)

static func entry(pop: Dictionary, id: int, sex: String, born: int, mother: int, father: int) -> Dictionary:
	var elder: int = RULES[pop.kind].elder
	var remaining_years := 6 if pop.kind=="deer" else 9
	return {"id":id, "sex":sex, "born":born, "mother":mother, "father":father,
		"alive":true, "died":-1, "cause":"", "sick":false, "sick_until":-1,
		"ill_on":pop.day+30+draw(pop,id,born,1,760),
		"old_on":born+elder+YEAR+draw(pop,id,born,2,remaining_years*YEAR),
		"due":-1, "mate":-1, "breed_on":-1}

static func next_breeding(pop: Dictionary, id: int, earliest: int) -> int:
	if pop.kind=="zebra": return earliest+draw(pop,id,earliest,3,65)
	# The calendar starts in spring; September–October corresponds to early autumn.
	var year_start := earliest-posmod(earliest,YEAR)
	var date := year_start+180+draw(pop,id,year_start,3,47)
	if date < earliest:
		year_start += YEAR
		date = year_start+180+draw(pop,id,year_start,3,47)
	return date

static func create(kind: String, seed_value: int, day: int) -> Dictionary:
	assert(RULES.has(kind))
	var pop := {"kind":kind,"seed_value":seed_value,"day":day,"animals":[],"events":[]}
	var rules: Dictionary = RULES[kind]
	for i in int(rules.founders):
		var sex := "M" if i%3==0 else "F"
		var age := int(rules.mature)+YEAR+draw(pop,i,day,4,5*YEAR)
		var mother := -1
		var father := -1
		if i==3: sex = "F"
		if (i==2 and kind=="deer") or i==4:
			mother = 1 if (i==2 or kind=="zebra") else 3
			father = 0
			age = posmod(day-80-draw(pop,i,day,5,28),YEAR) if kind=="deer" else 125
			sex = "M" if i==4 else "F"
		elif i>=8 and i%5==0:
			age = YEAR+draw(pop,i,day,6,int(rules.mature)-YEAR)
		elif i==int(rules.founders)-1:
			age = int(rules.elder)+YEAR
		var animal := entry(pop,i,sex,day-age,mother,father)
		if i==int(rules.founders)-1: animal.old_on = day+95+draw(pop,i,day,7,91)
		if sex=="F":
			animal.breed_on = next_breeding(pop,i,maxi(day+1,animal.born+int(rules.mature)))
		pop.animals.append(animal)
	# Some mature founders conceived before first observation. Their offspring
	# inherit the same ID and parent rules as those conceived during play.
	for i in range(5,pop.animals.size(),3):
		var dam: Dictionary = pop.animals[i]
		var due: int
		if kind=="deer":
			var rut := next_breeding(pop,i,day-posmod(day,YEAR)-YEAR)
			if rut+int(rules.gestation)<=day: rut += YEAR
			due = rut+int(rules.gestation)
		else:
			due = day+18+33*(i-5)/3
		var conception := due-int(rules.gestation)
		var breeding_age: int = conception-dam.born
		if conception<=day and breeding_age>=rules.mature and breeding_age<rules.elder and dam.sex=="F":
			dam.due = due
			dam.mate = 0
			dam.breed_on = -1
	var convalescent: Dictionary = pop.animals[8]
	convalescent.sick = true
	convalescent.sick_until = day+8
	convalescent.ill_on = -1
	add_event(pop,8,"患病，暂时落在群后")
	return pop

static func stage(pop: Dictionary, animal: Dictionary) -> String:
	var age: int = (pop.day if animal.alive else animal.died)-animal.born
	var rules: Dictionary = RULES[pop.kind]
	if age<YEAR: return "幼年"
	if age<rules.mature: return "亚成体"
	if age<rules.elder: return "成年"
	return "老年"

static func size_factor(pop: Dictionary, animal: Dictionary) -> float:
	var age: int = (pop.day if animal.alive else animal.died)-animal.born
	var mature: float = RULES[pop.kind].mature
	var newborn := .51 if pop.kind=="deer" else .61
	var variation := .96+.012*draw(pop,animal.id,animal.born,8,7)
	return lerpf(newborn,variation,sqrt(clampf(age/mature,0.,1.)))

# A game ration, expressed as a fraction of the resident pair's satiety.
# Read the registered size on the day of death, never a scene transform.
static func deer_meal(pop:Dictionary, deer:Dictionary, breed:int) -> float:
	var growth:=clampf((size_factor(pop,deer)-.51)/.49,0.,1.)
	var condition:=clampf(float(deer.get("condition",100))/100.,0.,1.)
	var portion:=lerpf(.54,1.,growth*growth)*lerpf(.82,1.,condition)
	var mass:float=[1.,.76,1.22][breed]
	return clampf(portion*mass,.50,1.)

static func capacity(pop: Dictionary) -> int:
	# The most limiting grazing season sets the sustainable number of mouths.
	# Existing animals stay on the ground when forage becomes scarce.
	var season := floori(posmod(pop.day,YEAR)/90.)
	var penalty: int = [2,0,1,6][season] if pop.kind=="deer" else [0,6,4,1][season]
	if pop.has("range_state"):
		var limit: int = RangeLife.BREEDING_LIMIT[pop.range_state.habitat]
		return limit-penalty-(3 if pop.range_state.food<10 else 0)
	return int(RULES[pop.kind].capacity)-penalty

static func add_event(pop: Dictionary, id: int, words: String) -> void:
	add_note(pop,"%s %d 号%s。" % [RULES[pop.kind].name,id+1,words])

static func add_note(pop: Dictionary, words: String) -> void:
	pop.events.append({"day":pop.day,"text":words})
	if pop.events.size()>EVENT_LIMIT: pop.events.pop_front()

static func die(pop: Dictionary, animal: Dictionary, cause: String) -> void:
	animal.alive = false
	animal.died = pop.day
	animal.cause = cause
	animal.sick = false
	animal.sick_until = -1
	animal.ill_on = -1
	animal.breed_on = -1
	animal.due = -1
	animal.mate = -1
	if pop.has("range_state") and cause=="被狼捕食":
		RangeLife.fed(pop,animal)
	add_event(pop,animal.id,"死亡（%s）" % cause)

static func kill(pop: Dictionary, id: int, day: int, cause: String) -> bool:
	if id<0 or id>=pop.animals.size() or day<pop.day or cause.is_empty(): return false
	if day>pop.day: advance(pop,day)
	var animal: Dictionary = pop.animals[id]
	if not animal.alive: return false
	die(pop,animal,cause)
	return true

static func next_change(pop: Dictionary, animal: Dictionary, today: int) -> int:
	var due: int = animal.old_on
	var rules: Dictionary = RULES[pop.kind]
	for date: int in [animal.ill_on,animal.sick_until,animal.due,animal.breed_on,
			animal.born+YEAR,animal.born+int(rules.mature),animal.born+int(rules.elder)]:
		if date>today: due = mini(due,date)
	return due

static func health(pop: Dictionary, animal: Dictionary) -> void:
	if animal.old_on<=pop.day:
		die(pop,animal,"衰老")
	elif animal.sick_until==pop.day:
		var vulnerable := stage(pop,animal) in ["幼年","老年"]
		var risk := 13 if vulnerable else 3
		if animal.get("condition",100)<55: risk += 18
		if draw(pop,animal.id,pop.day,9,100)<risk:
			die(pop,animal,"病亡")
		else:
			animal.sick = false
			animal.sick_until = -1
			animal.ill_on = pop.day+180+draw(pop,animal.id,pop.day,10,1280)
			add_event(pop,animal.id,"病愈，重新跟群活动")
	elif animal.ill_on==pop.day:
		animal.sick = true
		animal.ill_on = -1
		animal.sick_until = pop.day+7+draw(pop,animal.id,pop.day,11,19)
		add_event(pop,animal.id,"患病，活动放缓")

static func sire_for(dam: Dictionary, sires: Array, pop: Dictionary) -> int:
	if sires.is_empty(): return -1
	var start := draw(pop,dam.id,pop.day,12,sires.size())
	for i in sires.size():
		var sire: Dictionary = sires[(start+i)%sires.size()]
		if dam.father==sire.id or sire.mother==dam.id: continue
		if dam.mother>=0 and dam.mother==sire.mother: continue
		return sire.id
	return -1

static func advance(pop: Dictionary, target_day: int, live_hunt := false, season := -1, on_hunt := Callable()) -> void:
	if target_day<=pop.day: return
	var has_range := pop.has("range_state")
	var living: Array = pop.animals.filter(func(a: Dictionary): return a.alive)
	while not living.is_empty() or (has_range and (pop.range_state.reserves>0 or pop.range_state.pups>0 or pop.range_state.food<100)):
		var next_day := NO_EVENT
		if has_range:
			next_day = pop.day+RangeLife.STEP-posmod(pop.day,RangeLife.STEP)
		for animal: Dictionary in living:
			next_day = mini(next_day,next_change(pop,animal,pop.day))
		if next_day==NO_EVENT or next_day>target_day: break
		pop.day = next_day
		if has_range and posmod(next_day,RangeLife.STEP)==0:
			# The campaign starts at 10 am and increments travel days at
			# midnight. At this boundary the previous daylight just ended.
			var forage_season := season if season>=0 else floori(posmod(next_day-1,YEAR)/90.)
			for note in RangeLife.graze(pop,living,forage_season): add_note(pop,note)
			for note in RangeLife.den(pop): add_note(pop,note)
			for animal: Dictionary in living:
				if animal.condition<=0: die(pop,animal,"缺食衰竭")
			if not live_hunt:
				var prey := RangeLife.hunt(pop,living)
				if prey>=0:
					die(pop,pop.animals[prey],"被狼捕食")
					if on_hunt.is_valid(): on_hunt.call(pop.animals[prey])
		var sires := []
		var expecting := 0
		for animal: Dictionary in living:
			if not animal.alive: continue
			health(pop,animal)
			if not animal.alive: continue
			var age: int = pop.day-animal.born
			if age in [YEAR,RULES[pop.kind].mature,RULES[pop.kind].elder]:
				add_event(pop,animal.id,"进入"+stage(pop,animal))
			if animal.sex=="M" and not animal.sick and animal.get("condition",100)>=55 and stage(pop,animal)=="成年": sires.append(animal)
			if animal.due>=0: expecting += 1
		living = living.filter(func(a: Dictionary): return a.alive)
		var newborns := []
		for dam: Dictionary in living:
			if dam.due==pop.day:
				var id: int = pop.animals.size()
				var sex := "F" if draw(pop,id,pop.day,13,2)==0 else "M"
				var calf := entry(pop,id,sex,pop.day,dam.id,dam.mate)
				if has_range: calf.condition = maxi(60,dam.condition)
				if sex=="F":
					calf.breed_on = next_breeding(pop,id,pop.day+int(RULES[pop.kind].mature))
				pop.animals.append(calf)
				newborns.append(calf)
				add_event(pop,id,"出生，母亲是 %d 号，父亲是 %d 号" % [dam.id+1,dam.mate+1])
				dam.due = -1
				dam.mate = -1
				dam.breed_on = next_breeding(pop,dam.id,pop.day+(150 if pop.kind=="deer" else 110))
			elif dam.breed_on==pop.day:
				dam.breed_on = -1
				if stage(pop,dam)!="成年": continue
				var sire := sire_for(dam,sires,pop)
				if not dam.sick and dam.get("condition",100)>=60 and sire>=0 and living.size()+expecting<capacity(pop):
					dam.due = pop.day+int(RULES[pop.kind].gestation)
					dam.mate = sire
					expecting += 1
					add_event(pop,dam.id,"受孕")
				else:
					dam.breed_on = next_breeding(pop,dam.id,pop.day+(60 if pop.kind=="deer" else 45))
		living.append_array(newborns)
	pop.day = target_day

static func valid(value: Variant) -> bool:
	if not value is Dictionary or not value.get("kind") is String or not RULES.has(value.kind): return false
	if not value.get("seed_value") is int or not value.get("day") is int or value.day<0: return false
	if not value.get("animals") is Array or value.animals.size()<RULES[value.kind].founders: return false
	if not value.get("events") is Array or value.events.size()>EVENT_LIMIT: return false
	var previous := -1
	for event in value.events:
		if not event is Dictionary or not event.get("day") is int or not event.get("text") is String: return false
		if event.day<0 or event.day<previous or event.day>value.day or event.text.is_empty(): return false
		previous = event.day
	for i in value.animals.size():
		var a = value.animals[i]
		if not a is Dictionary or not a.get("sex") in ["F","M"] or not a.get("cause") is String: return false
		if not a.get("alive") is bool or not a.get("sick") is bool: return false
		if value.has("range_state") or a.has("condition"):
			if not a.get("condition") is int or a.condition<0 or a.condition>100 or (a.alive and a.condition==0): return false
		for field in ["id","born","mother","father","died","sick_until","ill_on","old_on","due","mate","breed_on"]:
			if not a.get(field) is int: return false
		if a.id!=i or a.born>value.day or a.old_on<=a.born: return false
		for key in ["mother","father"]:
			var parent: int = a[key]
			if parent< -1 or parent>=i: return false
			if parent>=0:
				var adult: Dictionary = value.animals[parent]
				if adult.sex!=("F" if key=="mother" else "M") or adult.born>=a.born: return false
		if a.alive:
			if a.died!=-1 or not a.cause.is_empty() or a.old_on<=value.day: return false
			if a.sick:
				if a.sick_until<=value.day or a.ill_on!=-1: return false
			elif a.ill_on<=value.day or a.sick_until!=-1: return false
		else:
			if a.died<a.born or a.died>value.day or a.cause.is_empty() or a.sick: return false
			if a.ill_on!=-1 or a.sick_until!=-1 or a.due!=-1 or a.breed_on!=-1: return false
		if a.breed_on!=-1 and (a.breed_on<=value.day or a.sex!="F"): return false
		if a.due!=-1:
			if a.due<=value.day or a.sex!="F" or a.breed_on!=-1 or a.mate<0 or a.mate>=value.animals.size(): return false
			var mate = value.animals[a.mate]
			if not mate is Dictionary or mate.get("sex")!="M": return false
		elif a.mate!=-1: return false
	return not value.has("range_state") or RangeLife.valid(value)
