extends RefCounted
## A game-scale feeding range for one settlement. Food is standing browse in
## adult-deer rations per ten days. The two resident wolves are scene actors.
## Their litter stays at the den until it disperses in autumn.
const STEP := 10
const HUNT_INTERVAL := 30
const NEWBORN_DAYS := 10
const BREEDING_LIMIT := {"河西草甸":22,"北地林缘":30,"中原林缘":35,"江南林地":36,"南岭常绿林":36}
const GROWTH := {
	"河西草甸":[23,25,19,9],
	"北地林缘":[31,39,25,8],
	"中原林缘":[35,41,29,13],
	"江南林地":[37,42,34,22],
	"南岭常绿林":[39,45,37,31]
}

static func habitat(town: String) -> String:
	match town:
		"武威","敦煌": return "河西草甸"
		"蓟","辽东","晋阳": return "北地林缘"
		"南海","交趾","永昌": return "南岭常绿林"
		"成都","建业","襄阳","江陵","寿春","会稽","长沙","汉中","梓潼","锦水乡","竹里村","江浦镇": return "江南林地"
		_: return "中原林缘"

static func attach(pop: Dictionary, town: String) -> void:
	if pop.has("range_state"): return
	pop.range_state = {"habitat":habitat(town), "food":70, "reserves":66, "pups":0,
		"last_hunt":-1,"prey":-1,"dispersed":0}
	for animal: Dictionary in pop.animals:
		animal.condition = 100
		if animal.cause=="被狼捕食" and animal.died>pop.range_state.last_hunt:
			pop.range_state.last_hunt = animal.died
			pop.range_state.prey = animal.id

static func valid(pop: Dictionary) -> bool:
	var state = pop.range_state
	if pop.kind!="deer" or not state is Dictionary or not state.get("habitat") is String or not GROWTH.has(state.habitat): return false
	for key in ["food","reserves","pups","last_hunt","prey","dispersed"]:
		if not state.get(key) is int: return false
	if state.food<0 or state.food>100 or state.reserves<0 or state.reserves>100: return false
	if state.pups<0 or state.pups>4 or state.dispersed<0: return false
	if state.last_hunt< -1 or state.last_hunt>pop.day or state.prey< -1 or state.prey>=pop.animals.size(): return false
	if state.prey==-1: return state.last_hunt==-1
	var prey: Dictionary = pop.animals[state.prey]
	return not prey.alive and prey.died==state.last_hunt and prey.cause=="被狼捕食"

static func graze(pop: Dictionary, living: Array, season: int) -> Array[String]:
	var state: Dictionary = pop.range_state
	var old_food: int = state.food
	var messages: Array[String] = []
	var growth: int = GROWTH[state.habitat][season] + posmod(hash([pop.seed_value,pop.day,"草"]),7)-3
	var demand := 0.
	for deer: Dictionary in living:
		demand += .6 if pop.day-deer.born<360 else 1.
		if deer.due!=-1: demand += .25
	var balance: int = old_food+growth-ceili(demand)
	state.food = clampi(balance,0,100)
	if old_food>0 and state.food==0:
		messages.append("林下草叶将尽，鹿群开始消耗积蓄的体力。")
	elif old_food<25 and state.food>=25:
		messages.append("林下新叶长出，鹿群又有余粮。")
	for deer: Dictionary in living:
		if balance>=0:
			deer.condition = mini(100,deer.condition+mini(8,2+balance))
		else:
			# Persistent differences in browse selection prevent a whole age
			# class from running out of energy on a single calendar tick.
			var cost := 11+posmod(hash([pop.seed_value,deer.id,"觅食"]),15)
			var loss := ceili(-balance*cost/maxf(1.,demand))
			if deer.sick or pop.day-deer.born>=3240: loss += 3
			if deer.mother>=0 and pop.day-deer.born<180 and not pop.animals[deer.mother].alive: loss += 4
			deer.condition = maxi(0,deer.condition-loss)
	return messages

static func den(pop: Dictionary) -> Array[String]:
	var state: Dictionary = pop.range_state
	var messages: Array[String] = []
	state.reserves = maxi(0,state.reserves-2-state.pups)
	var date := posmod(pop.day,360)
	if date==40 and state.reserves>=40:
		state.pups = mini(4,1+floori(state.reserves/30.))
		messages.append("狼窝新添 %d 只幼崽，双亲开始为幼崽觅食。" % state.pups)
	if state.pups>0 and state.reserves<=10:
		state.pups -= 1
		messages.append("狼窝食物不足，一只幼崽没能活下来。")
	if date==250 and state.pups>0:
		messages.append("窝里的 %d 只幼狼离开林缘，另寻领地。" % state.pups)
		state.dispersed += state.pups
		state.pups = 0
	return messages

static func fed(pop: Dictionary, deer: Dictionary) -> void:
	var state: Dictionary = pop.range_state
	state.prey = deer.id
	state.last_hunt = pop.day
	state.reserves = mini(100,state.reserves+(27 if pop.day-deer.born<360 else 37))

static func ready_to_hunt(pop: Dictionary) -> bool:
	var last: int = pop.range_state.last_hunt
	return last<0 or pop.day-last>=HUNT_INTERVAL

static func eligible_prey(pop: Dictionary, deer: Dictionary) -> bool:
	# The first three animals graze by the gate. Young following either
	# resident doe stay in that safe glade for as long as she is alive.
	if not deer.alive or deer.id<3 or deer.condition<=0: return false
	var age: int = pop.day-deer.born
	if age<NEWBORN_DAYS: return false
	return not (age<360 and deer.mother in [1,2] and pop.animals[deer.mother].alive)

# Both the calendar and live wolves favour the same vulnerable individuals.
static func prey_weight(pop:Dictionary,deer:Dictionary) -> int:
	var age: int = pop.day-deer.born
	var weight := 1
	if age<360 or age>=3240: weight += 4
	if deer.sick: weight += 8
	if deer.condition<65: weight += 6
	if age<360 and deer.mother>=0 and pop.animals[deer.mother].alive: weight = ceili(.6*weight)
	return weight

static func hunt(pop: Dictionary, living: Array) -> int:
	if not ready_to_hunt(pop): return -1
	var state: Dictionary = pop.range_state
	var total := 0
	var candidates := []
	for deer: Dictionary in living:
		if not eligible_prey(pop,deer): continue
		var weight := prey_weight(pop,deer)
		total += weight
		candidates.append([deer.id,total])
	if total==0: return -1
	# Sparse herds rarely cross the den's hunting paths. Hunger alone cannot
	# make up for the loss of trails after several difficult winters.
	var chance := mini(320,roundi(candidates.size()*candidates.size()*(.18+.025*state.pups+(.05 if state.reserves<40 else 0.))))
	if posmod(hash([pop.seed_value,pop.day,"踪迹"]),1000)>=chance: return -1
	var roll := posmod(hash([pop.seed_value,pop.day,"追击"]),total)
	for pair: Array in candidates:
		if roll<pair[1]: return pair[0]
	return -1
