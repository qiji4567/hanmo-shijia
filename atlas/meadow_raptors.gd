extends Node3D

const Models = preload("res://atlas/meadow_bird_models.gd")
const Builder = preload("res://atlas/local_mesh_builder.gd")
const Field = preload("res://atlas/field_observations.gd")
const COUNT := 8
const PERCH := Vector3(-20.35,2.28,63.75)
const PATCH := Vector3(-17.45,.038,64.30)
const HEDGE := Vector3(-14.00,0.,64.60)
const MEAL_HOURS := 6
const EATING_SECONDS := 12.
enum Phase { WATCH, PURSUIT, CARRY, EAT, RETURN }

# Male Eurasian sparrowhawks ambush small birds from cover.
# https://www.rspb.org.uk/birds-and-wildlife/sparrowhawk
# Tree sparrows forage in flocks around villages and farmland.
# https://avifauna.hkbws.org.hk/species/0430/052700
var state: Dictionary
var clock_hour := 0
var hawk: Dictionary
var flock: Array[Dictionary] = []
var phase := Phase.WATCH
var target := -1
var rest := 8.
var chase_time := 0.
var refuge_time := 0.
var hawk_activity := "栖在枝头张望"
var result := ""

static func valid_state(data: Variant, latest: int) -> bool:
	if not data is Dictionary: return false
	if data.is_empty(): return true
	if not data.get("flock") is Array or data.flock.size()!=COUNT: return false
	if not data.get("meal") is int or data.meal < -1 or data.meal >= COUNT: return false
	if not data.get("last_meal") is int or data.last_meal < -1 or data.last_meal > latest: return false
	if not (data.get("remaining") is int or data.get("remaining") is float): return false
	if not is_finite(float(data.remaining)) or data.remaining<0. or data.remaining>EATING_SECONDS: return false
	if (data.meal<0) != (data.remaining==0.): return false
	for i in COUNT:
		var slot: Variant = data.flock[i]
		if not slot is Dictionary or not slot.get("id") is int or not slot.get("lost") is int: return false
		if slot.id < i or slot.id % COUNT != i or slot.lost < -1 or slot.lost > latest: return false
		if slot.lost > data.last_meal: return false
		if i == data.meal and (slot.lost < 0 or slot.lost != data.last_meal): return false
	return true

func bind(records: Dictionary, absolute_hour: int) -> void:
	if flock.is_empty(): build()
	state = records
	if state.is_empty():
		state["flock"] = []
		for i in COUNT: state.flock.append({"id":i,"lost":-1})
		state.merge({"meal":-1,"remaining":0.,"last_meal":-1})
	clock_hour = absolute_hour
	advance_clock(absolute_hour)
	target = state.meal
	phase = Phase.EAT if target>=0 else Phase.WATCH
	rest = 8.
	refuge_time = 0.
	result = ""
	hawk.body.position = PERCH
	for i in COUNT:
		var bird := flock[i]
		bird.body.visible = state.flock[i].lost==-1 or state.meal==i
		bird.body.position = bird.patch
		bird.body.rotation = Vector3(0.,bird.body.rotation.y,0.)
		bird.delay = 0.
	if target>=0: hold_meal()

func build() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .94
	var branch := Builder.new()
	var wood := Color("#756451")
	var base := PERCH-Vector3(.62,2.28,.09)
	var elbow := base+Vector3(-.18,1.80,.12)
	branch.tube(base,elbow,.113,.066,wood)
	branch.tube(elbow,PERCH-Vector3.UP*.115,.064,.023,wood)
	branch.tube(PERCH-Vector3.UP*.115,PERCH+Vector3(.32,-.089,.02),.023,.006,wood)
	branch.tube(elbow,elbow+Vector3(-.27,.83,-.32),.048,.009,wood)
	var gen := RandomNumberGenerator.new()
	gen.seed = 229
	var sparrow_mesh := [Models.plumage(false),Models.wing(-1,false),Models.wing(1,false),Models.folded_wings(false)]
	for i in COUNT:
		var angle := TAU*i/COUNT
		var direction := Vector3(cos(angle),0.,sin(angle))
		var twig := HEDGE+direction*(.27+.19*(i%2))+Vector3.UP*(.67+.11*(i%3))
		var knee := HEDGE+direction*.23+Vector3.UP*.31
		branch.tube(HEDGE+direction*.12,knee,.035,.023,wood)
		branch.tube(knee,twig,.023,.012,wood)
		branch.tube(twig,twig+direction*.23,.019,.009,wood)
		for j in 14:
			var sprout := knee.lerp(twig,gen.randf_range(.18,1.))
			var shoot := sprout+Vector3(gen.randf_range(-.44,.44),gen.randf_range(-.05,.35),gen.randf_range(-.44,.44))
			branch.tube(sprout,shoot,.008,.003,wood)
			for k in 7:
				var mid := sprout.lerp(shoot,.27+.12*k)
				var blade := Vector3(gen.randf_range(-.12,.12),gen.randf_range(.016,.10),gen.randf_range(-.12,.12))
				var width := blade.cross(Vector3.UP).normalized()*.033
				var green := Color("#5c693e").lerp(Color("#8b945b"),gen.randf())
				branch.tri(mid,mid+blade*.51-width,mid+blade,green)
				branch.tri(mid,mid+blade,mid+blade*.51+width,green.lightened(.09))
		var bird := Models.bird(self,sparrow_mesh,mat,1.)
		bird.patch = PATCH+direction*(.65+.23*(i%3))
		bird.cover = twig+direction*.12+Vector3.UP*.05
		bird.body.position = bird.patch
		bird.body.rotation.y = angle+.29*i
		bird.delay = 0.
		bird.activity = "跳啄草籽"
		bird.phase = gen.randf()*TAU
		flock.append(bird)
	Models.part(self,branch.finish(),mat)
	hawk = Models.bird(self,[Models.plumage(true),Models.wing(-1,true),Models.wing(1,true),Models.folded_wings(true)],mat,2.4)
	hawk.body.position = PERCH

func advance_clock(absolute_hour: int) -> void:
	clock_hour = absolute_hour
	if state.meal>=0 and clock_hour-state.last_meal>=2:
		finish_meal()
		hawk.body.position = PERCH
	if state.last_meal>=0 and clock_hour-state.last_meal>=MEAL_HOURS: result = ""
	for i in COUNT:
		var slot: Dictionary = state.flock[i]
		# Other foraging groups visit the patch. An arrival has a new field identity.
		if slot.lost>=0 and clock_hour-slot.lost>=24*(4+i%4):
			slot.id += COUNT
			slot.lost = -1
			flock[i].body.visible = true
			flock[i].body.position = flock[i].cover
			flock[i].body.rotation = Vector3(0.,flock[i].body.rotation.y,0.)
			flock[i].activity = "新到篱边"

func choose_prey() -> int:
	var nearest := INF
	var chosen := -1
	for i in COUNT:
		var bird := flock[i]
		if state.flock[i].lost>=0 or bird.body.position.distance_to(bird.patch)>.55: continue
		var distance: float = hawk.body.position.distance_squared_to(bird.body.position)
		if distance<nearest:
			nearest = distance
			chosen = i
	return chosen

func travel(bird: Dictionary, destination: Vector3, speed: float, dt: float) -> bool:
	var body: Node3D = bird.body
	var delta := destination-body.position
	if delta.length_squared()<.0025: return false
	if Vector2(delta.x,delta.z).length_squared()>.0001:
		body.rotation.y = atan2(-delta.z,delta.x)
	body.position = body.position.move_toward(destination,speed*dt)
	return true

func detect_alarm(observer: Vector3, elapsed: float) -> bool:
	for i in COUNT:
		if state.flock[i].lost>=0: continue
		var bird := flock[i]
		if bird.body.position.distance_squared_to(observer)<12.25: return true
		if phase!=Phase.PURSUIT: continue
		# A feeding bird raises its head between pecks and sees further.
		var sight := 1.7+1.1*maxf(0.,sin(elapsed*2.2+bird.phase))
		if bird.body.position.distance_squared_to(hawk.body.position)<sight*sight: return true
	return false

func move_flock(elapsed: float, dt: float, daylight: bool, observer: Vector3) -> void:
	var alarm := daylight and detect_alarm(observer,elapsed)
	if alarm and refuge_time<=0.:
		for bird in flock:
			bird.delay = .10+.36*maxf(0.,-sin(elapsed*2.2+bird.phase))
	refuge_time = 8. if alarm else maxf(0.,refuge_time-dt)
	for i in COUNT:
		if state.flock[i].lost>=0: continue
		var bird := flock[i]
		var body: Node3D = bird.body
		bird.delay = maxf(0.,bird.delay-dt)
		var to_cover: bool = not daylight or (refuge_time>0. and bird.delay<=0.)
		var destination: Vector3 = bird.cover if to_cover else bird.patch
		if dt==0. and not daylight: body.position = destination
		var flying := travel(bird,destination,4.1 if to_cover else 2.7,dt)
		if not daylight: bird.activity = "飞归篱丛" if flying else "篱中夜栖"
		elif refuge_time>0.:
			bird.activity = ("惊飞避入篱丛" if flying else "藏在枝叶间") if to_cover else "抬头警戒"
		else: bird.activity = "飞回草地" if flying else "跳啄草籽"
		body.rotation.z = -.49*pow(maxf(0.,-sin(elapsed*2.2+bird.phase)),3.) if bird.activity=="跳啄草籽" else 0.
		Models.pose(bird,.75*sin(elapsed*31.+bird.phase),flying)

func capture() -> void:
	var bird := flock[target]
	state.flock[target].lost = clock_hour
	state.last_meal = clock_hour
	state.meal = target
	state.remaining = EATING_SECONDS
	phase = Phase.CARRY
	bird.activity = "被雀鹰攫住"
	Models.pose(bird,0.,false)
	result = "雀鹰抓住了一只树麻雀"

func hold_meal() -> void:
	var bird := flock[state.meal]
	var body: Node3D = hawk.body
	bird.body.position = body.position+body.basis.x.normalized()*.024-Vector3.UP*.069
	bird.body.rotation = Vector3(1.27,body.rotation.y,0.)

func finish_meal() -> void:
	flock[state.meal].body.visible = false
	state.remaining = 0.
	state.meal = -1
	target = -1
	phase = Phase.WATCH

func animate(elapsed: float, dt: float, local_hour: float, absolute_hour: int, observer: Vector3) -> void:
	if absolute_hour>=0 and clock_hour!=absolute_hour: advance_clock(absolute_hour)
	var daylight := local_hour>=6. and local_hour<18.5
	move_flock(elapsed,dt,daylight,observer)
	var flying := false
	var hungry: bool = state.last_meal<0 or clock_hour-state.last_meal>=MEAL_HOURS
	match phase:
		Phase.WATCH:
			rest = maxf(0.,rest-dt)
			hawk_activity = ("栖在枝头张望" if hungry else "食后理羽") if daylight else "并翅夜栖"
			if daylight and hungry and rest<=0. and refuge_time<=0. and dt>0.:
				target = choose_prey()
				if target>=0:
					phase = Phase.PURSUIT
					chase_time = 0.
					result = ""
					hawk_activity = "离枝突袭"
		Phase.PURSUIT:
			var bird := flock[target]
			chase_time += dt
			if not daylight or chase_time>2.1 or bird.body.position.distance_to(bird.cover)<.40:
				result = "树麻雀钻入密枝，这一扑落空了" if daylight else "天暗了，雀鹰收翅归栖"
				phase = Phase.RETURN
				target = -1
			else:
				var grasp: Vector3 = bird.body.position+Vector3.UP*.075
				flying = travel(hawk,grasp,6.4,dt)
				hawk_activity = "贴草追逐树麻雀"
				if hawk.body.position.distance_to(grasp)<.095 and dt>0.: capture()
		Phase.CARRY:
			flying = travel(hawk,PERCH,3.4,dt)
			hawk_activity = "抓着猎物飞回枝头"
			hold_meal()
			if not flying: phase = Phase.EAT
		Phase.EAT:
			hold_meal()
			hawk_activity = "以爪按住树麻雀，低头取食"
			state.remaining = maxf(0.,state.remaining-dt)
			if state.remaining<=0.: finish_meal()
		Phase.RETURN:
			flying = travel(hawk,PERCH,3.4,dt)
			hawk_activity = "扑空后飞回栖枝"
			if not flying:
				phase = Phase.WATCH
				rest = 16.
	if phase==Phase.WATCH and not daylight: hawk.body.position = PERCH
	hawk.body.rotation.z = -.32*absf(sin(elapsed*4.8)) if phase==Phase.EAT else 0.
	var beat := sin(elapsed*14.)*.69 if fposmod(elapsed,.85)<.53 else .05
	Models.pose(hawk,beat,flying)

func subjects(prefix: String, place: String) -> Array[Dictionary]:
	var records: Array[Dictionary] = [Field.specimen(prefix,"animal","雀鹰",0,place,hawk_activity,hawk.body.position)]
	for i in COUNT:
		if state.flock[i].lost>=0: continue
		var bird := flock[i]
		records.append(Field.specimen(prefix,"animal","树麻雀",state.flock[i].id,place,bird.activity,bird.body.position))
	return records

func brief() -> String:
	var live := 0
	var first := ""
	for i in COUNT:
		if state.flock[i].lost>=0: continue
		live += 1
		if first.is_empty(): first = flock[i].activity
	var summary := "雀鹰%s。树麻雀 %d 只" % [hawk_activity,live]
	if not first.is_empty(): summary += "，"+first
	if not result.is_empty(): summary += "。"+result
	return summary+"。"
