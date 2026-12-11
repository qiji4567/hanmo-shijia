extends Node3D
## The yard follows the Eastern Han farm-compound model in Princeton's collection.
## https://artmuseum.princeton.edu/art/collections/objects/40580
## The incubation clock starts when the hen settles on her clutch.
## https://extension.msstate.edu/sites/default/files/publications/P1150_web.pdf
## https://poultry.extension.org/articles/poultry-behavior/normal-behaviors-of-chickens-in-small-and-backyard-poultry-flocks/
const Models = preload("res://atlas/village_poultry_models.gd")
const Field = preload("res://atlas/field_observations.gd")
const MATURITY := 150
const BROOD_CARE := 42
const INCUBATION := 21
const CAPACITY := 14
const CLUTCH_SIZE := 5
const NEST := Vector3(-2.87,.10,-1.83)
const HOUSEHOLD_NEST := Vector3(-1.20,.08,-1.11)

var flock: Dictionary
var actors := {}
var activities := {}
var shell_group: Node3D
var household_eggs: Node3D
var layers: Array[int]=[]
var models := Models.new()
var elapsed := 0.
var last_hour := -1.
var dark := false

static func _bird(id: int, male: bool, born: int, dam := -1, sire := -1) -> Dictionary:
	return {"id":id, "male":male, "born":born, "dam":dam, "sire":sire, "died":-1}

static func _empty_clutch() -> Dictionary:
	return {"dam":-1,"sire":-1,"laid":[],"set_day":-1}

static func _seed_flock(state: Dictionary, world_seed: int) -> void:
	state.merge({"version":1,"seed":world_seed,"day":0,"birds":[],"clutch":_empty_clutch()})
	for i in 4:
		state.birds.append(_bird(i,i==0,-360-posmod(hash([world_seed,i]),330)))
	for i in range(4,7):
		state.birds.append(_bird(i,i==5,-6,1,0))

static func _old_day(state: Dictionary, bird: Dictionary) -> int:
	return bird.born + 5*360 + posmod(hash([state.seed,bird.id,17]),3*360)

static func _tending(state: Dictionary, hen: int, day: int) -> bool:
	for chick: Dictionary in state.birds:
		if chick.dam==hen and chick.died<0 and day-chick.born<BROOD_CARE: return true
	return false

static func _choose_pair(state: Dictionary, day: int) -> Dictionary:
	var hens: Array[Dictionary] = []
	var roosters: Array[Dictionary] = []
	for bird: Dictionary in state.birds:
		if bird.died>=0 or day-bird.born<MATURITY: continue
		if bird.male: roosters.append(bird)
		elif not _tending(state,bird.id,day): hens.append(bird)
	for hen in hens:
		for rooster in roosters:
			if rooster.dam==hen.id or hen.sire==rooster.id: continue
			if hen.dam>=0 and hen.dam==rooster.dam: continue
			return {"dam":hen.id,"sire":rooster.id,"laid":[],"set_day":-1}
	return {}

# Households can gather eggs from hens whether a rooster is present or not.
# The same saved calendar date and birds reproduce the gathering nest on load.
static func household_layers(state: Dictionary) -> Array[int]:
	var ids: Array[int]=[]
	for bird: Dictionary in state.birds:
		if bird.male or bird.died>=0 or state.day-bird.born<MATURITY: continue
		if bird.id==state.clutch.dam or _tending(state,bird.id,state.day): continue
		if posmod(hash([state.seed,bird.id])+int(state.day),3)!=1: ids.append(bird.id)
	return ids

func _lay_hour(id: int) -> float:
	return 7.50+.66*layers.find(id)

static func _one_day(state: Dictionary, day: int) -> void:
	var living := 0
	for bird: Dictionary in state.birds:
		if bird.died<0 and day>=_old_day(state,bird): bird.died=day
		if bird.died<0: living+=1
	var clutch: Dictionary = state.clutch
	if clutch.dam>=0 and state.birds[clutch.dam].died>=0:
		state.clutch=_empty_clutch()
		return
	if clutch.set_day>=0:
		if day-clutch.set_day>=INCUBATION:
			for laid: int in clutch.laid:
				var id: int = state.birds.size()
				var male := posmod(hash([state.seed,id,laid]),2)==0
				state.birds.append(_bird(id,male,day,clutch.dam,clutch.sire))
			state.clutch=_empty_clutch()
		return
	if clutch.dam<0:
		if living>=CAPACITY: return
		clutch=_choose_pair(state,day)
		if clutch.is_empty(): return
		state.clutch=clutch
	if state.birds[clutch.sire].died<0:
		clutch.laid.append(day)
	if clutch.laid.size()>=mini(CLUTCH_SIZE,CAPACITY-living) or state.birds[clutch.sire].died>=0:
		if clutch.laid.is_empty(): state.clutch=_empty_clutch()
		else: clutch.set_day=day

## Also used when loading a yard that spent many months outside the current view.
static func advance(state: Dictionary, target_day: int) -> void:
	while state.day<target_day:
		var day: int = state.day+1
		var next_change := target_day
		var living := 0
		for bird: Dictionary in state.birds:
			if bird.died>=0: continue
			living+=1
			next_change=mini(next_change,_old_day(state,bird))
			for age: int in [BROOD_CARE,MATURITY]:
				if bird.born+age>state.day: next_change=mini(next_change,bird.born+age)
		var clutch: Dictionary = state.clutch
		if clutch.set_day>=0: day=mini(next_change,int(clutch.set_day)+INCUBATION)
		elif clutch.dam<0 and (living>=CAPACITY or _choose_pair(state,day).is_empty()):
			day=next_change
		_one_day(state,day)
		state.day=day

static func valid_state(data: Variant, latest: int) -> bool:
	if not data is Dictionary: return false
	if data.is_empty(): return true
	if data.get("version")!=1 or not data.get("seed") is int or not data.get("day") is int: return false
	if data.day<0 or data.day>floori(latest/24.) or not data.get("birds") is Array or not data.get("clutch") is Dictionary: return false
	var living := 0
	for i in data.birds.size():
		var bird: Variant = data.birds[i]
		if not bird is Dictionary or bird.get("id")!=i or not bird.get("male") is bool: return false
		if not bird.id is int: return false
		for key in ["born","died","dam","sire"]:
			if not bird.get(key) is int: return false
		if bird.born>data.day or bird.died < -1 or bird.died>data.day: return false
		if bird.died>=0 and bird.died<bird.born: return false
		if bird.died<0:
			if _old_day(data,bird)<=data.day: return false
			living+=1
		if (bird.dam==-1)!=(bird.sire==-1): return false
		for key in ["dam","sire"]:
			var parent: int = bird[key]
			if parent < -1 or parent>=i: return false
			if parent<0: continue
			var adult: Dictionary = data.birds[parent]
			if adult.male!=(key=="sire") or adult.born+MATURITY>bird.born-INCUBATION: return false
			if adult.died>=0 and adult.died<bird.born-INCUBATION: return false
			if key=="dam" and adult.died>=0 and adult.died<=bird.born: return false
	if data.birds.size()<7 or living>CAPACITY: return false
	var clutch: Dictionary = data.clutch
	for key in ["dam","sire","set_day"]:
		if not clutch.get(key) is int: return false
	if not clutch.get("laid") is Array or clutch.laid.size()>CLUTCH_SIZE or living+clutch.laid.size()>CAPACITY: return false
	if clutch.dam==-1: return clutch.sire==-1 and clutch.set_day==-1 and clutch.laid.is_empty()
	if clutch.dam<0 or clutch.sire<0 or clutch.dam>=data.birds.size() or clutch.sire>=data.birds.size() or clutch.laid.is_empty(): return false
	var mother: Dictionary = data.birds[clutch.dam]
	var father: Dictionary = data.birds[clutch.sire]
	if mother.male or not father.male or mother.died>=0: return false
	var previous := -1
	for laid: Variant in clutch.laid:
		if not laid is int or laid<=previous or laid>data.day: return false
		if mother.born+MATURITY>laid or father.born+MATURITY>laid or (father.died>=0 and father.died<=laid): return false
		previous=laid
	if clutch.set_day==-1: return previous==data.day
	return clutch.set_day>=previous and clutch.set_day<=data.day and data.day<clutch.set_day+INCUBATION

func build(state: Dictionary, world_seed: int, absolute_hour: int) -> void:
	flock=state
	if flock.is_empty(): _seed_flock(flock,world_seed)
	advance(flock,floori(absolute_hour/24.))
	add_child(models.yard())
	shell_group=Node3D.new()
	add_child(shell_group)
	household_eggs=Node3D.new()
	add_child(household_eggs)
	_sync()
	present(0.,absolute_hour,fposmod(absolute_hour,24.))

static func _role(bird: Dictionary, day: int) -> String:
	var age: int=day-bird.born
	if age<BROOD_CARE: return "雏鸡"
	if age<MATURITY: return "童鸡"
	return "公鸡" if bird.male else "母鸡"

func _sync() -> void:
	layers=household_layers(flock)
	for bird: Dictionary in flock.birds:
		var id: int=bird.id
		var actor: Node3D=actors.get(id)
		var role:=_role(bird,flock.day)
		if is_instance_valid(actor):
			if bird.died<0 and actor.get_meta("role")==role: continue
			actor.free()
			actors.erase(id)
			activities.erase(id)
		if bird.died>=0: continue
		actor=models.bird(role,id)
		add_child(actor)
		actors[id]=actor
	for egg in shell_group.get_children(): egg.free()
	for i in flock.clutch.laid.size():
		var egg:=models.egg()
		shell_group.add_child(egg)
		egg.position=NEST+Vector3((i%3-1)*.059,.023,floori(i/3.)*.062)

func _gathering_nest(local_hour: float) -> void:
	var count:=0
	if local_hour<16.:
		for id in layers:
			if local_hour>=_lay_hour(id)+.5: count+=1
	while household_eggs.get_child_count()>count:
		household_eggs.get_child(-1).free()
	while household_eggs.get_child_count()<count:
		var i:=household_eggs.get_child_count()
		var egg:=models.egg()
		household_eggs.add_child(egg)
		egg.position=HOUSEHOLD_NEST+Vector3((i%3-1)*.061,.026,floori(i/3.)*.062)

func _range_point(id: int, time: float) -> Vector3:
	var patch:=floori((time+id*3.71)/11.)
	var t:=patch*2.07+id*2.71
	return Vector3(.55+2.31*sin(t*.79+id),0.,.15+1.68*cos(t*.63+id*.85))

func present(dt: float, absolute_hour: float, local_hour: float) -> void:
	if flock.is_empty(): return
	var day:=floori(absolute_hour/24.)
	if day>flock.day:
		advance(flock,day)
		_sync()
	var jump:=dt<=0. or last_hour<0. or absf(last_hour-absolute_hour)>1.
	last_hour=absolute_hour
	elapsed+=dt
	dark=local_hour<5.8 or local_hour>=18.6
	_gathering_nest(local_hour)
	var perch_slot:=0
	var nursing_slot:=0
	var nursing_spots:={}
	for bird: Dictionary in flock.birds:
		if bird.died>=0: continue
		var id: int=bird.id
		var actor:Node3D=actors[id]
		var role: String=actor.get_meta("role")
		var phase:=elapsed*3.+id*2.4
		var active_hen: bool=id==flock.clutch.dam
		var brooding: bool=active_hen and flock.clutch.set_day>=0
		var laying: bool=active_hen and not brooding and local_hour>=8. and local_hour<9.5
		var house_layer:=id in layers and local_hour>=_lay_hour(id) and local_hour<_lay_hour(id)+.5
		var mother: Node3D=actors.get(bird.dam)
		var target:=_range_point(id,elapsed+absolute_hour*.71)
		var behavior: String
		if brooding or laying:
			target=NEST
			behavior="伏在草窝抱卵" if brooding else "蹲进草窝产蛋"
		elif house_layer:
			target=HOUSEHOLD_NEST
			behavior="蹲在舍前的窝产蛋"
		elif dark:
			if role=="雏鸡":
				if is_instance_valid(mother):
					target=mother.position+Vector3(.065*cos(id),0.,.085*sin(id))
					behavior="钻到母鸡翅下过夜"
				else:
					target=Vector3(-1.28,.03,-1.12)+Vector3(.09*cos(id),0.,.09*sin(id))
					behavior="缩在棚下过夜"
			elif _tending(flock,id,day):
				target=Vector3(-2.36+nursing_slot*.56,.03,-1.21)
				nursing_slot+=1
				behavior="在棚下拢住雏鸡"
			else:
				target=Vector3(-3.35+(perch_slot%6)*.46,.46,-2.21+floori(perch_slot/6.)*.45)
				perch_slot+=1
				behavior="收翅上栖木过夜"
		elif role=="雏鸡" and is_instance_valid(mother):
			var slot: int=nursing_spots.get(bird.dam,0)
			nursing_spots[bird.dam]=slot+1
			var angle:=slot*2.4+sin(phase*.17)*.45
			target=mother.position+Vector3(cos(angle),0.,sin(angle))*(.23+.07*slot)
			behavior="跟着母鸡学着啄食"
		elif role=="公鸡" and local_hour<7.1:
			behavior="昂首打鸣"
		elif int(floor(elapsed*.24+id))%3==0:
			behavior="用脚向后刨开浮土"
		else:
			behavior="低头啄找草籽和小虫"
		var direction:=target-actor.position
		var speed:=.80 if role=="雏鸡" else .59
		if jump or not activities.has(id):
			actor.position=target
		else:
			actor.position=actor.position.move_toward(target,dt*speed)
		var walking:=direction.length()>.12 and not jump
		if walking:
			actor.rotation.y=lerp_angle(actor.rotation.y,atan2(-direction.z,direction.x),minf(dt*4.,1.))
			if role!="雏鸡" and not dark and not brooding and not laying and not house_layer and not behavior.contains("打鸣"):
				behavior="换一处地面觅食"
		elif jump: actor.rotation.y=.32*sin(id+local_hour)
		if role=="雏鸡":
			var age_fraction:=clampf((day-bird.born)/float(BROOD_CARE),0.,1.)
			actor.scale=Vector3.ONE*lerpf(.76,1.42,age_fraction)
		elif role=="童鸡":
			var growth:=lerpf(.53,.94,clampf((day-bird.born-BROOD_CARE)/float(MATURITY-BROOD_CARE),0.,1.))
			actor.scale=Vector3.ONE*growth
		models.pose(actor,phase,behavior,walking)
		activities[id]=behavior

func subjects(prefix: String, place: String) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	for bird: Dictionary in flock.birds:
		if bird.died>=0: continue
		var actor:Node3D=actors[bird.id]
		var role:String=actor.get_meta("role")
		var center:=Vector3.UP*(.085 if role=="雏鸡" else .25)
		var point:=actor.to_global(center) if is_inside_tree() else transform*(actor.transform*center)
		var entry:=Field.specimen(prefix,"animal","家鸡",bird.id,place,activities.get(bird.id,"在院内觅食"),point)
		entry.merge({"role":role,"sex":"公" if bird.male else "母","age_days":flock.day-bird.born,"dam":bird.dam,"sire":bird.sire})
		entry.name="%s %d 号" % [role,bird.id+1]
		result.append(entry)
	return result

func brief() -> String:
	var young:=0
	for bird: Dictionary in flock.birds:
		if bird.died<0 and flock.day-bird.born<MATURITY: young+=1
	var text:="何家鸡院 · 成鸡%d 幼鸡%d" % [actors.size()-young,young]
	var clutch:Dictionary=flock.clutch
	if clutch.set_day>=0: return text+" · 抱窝%d天" % (flock.day-clutch.set_day+1)
	if not clutch.laid.is_empty(): return text+" · 窝卵%d枚" % clutch.laid.size()
	if household_eggs.get_child_count()>0: return text+" · 待收蛋%d枚" % household_eggs.get_child_count()
	return text+(" · 已归栖" if dark else "")
