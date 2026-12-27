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
var perch:=preload("res://atlas/meadow_perch.gd").new()
var site_seed:=0
var state: Dictionary
var clock_hour := 0
var hawk: Dictionary
var flock: Array[Dictionary] = []
var phase := Phase.WATCH
var target := -1
var rest := 8.
var return_path := Curve3D.new()
var flown := 0.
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
	rest = 8. if site_seed==0 else 6.+posmod(site_seed,131)*.1
	refuge_time = 0.
	result = ""
	hawk.body.position = PERCH
	hawk.body.rotation = Vector3.ZERO
	return_path.clear_points()
	for i in COUNT:
		var bird := flock[i]
		bird.body.visible = state.flock[i].lost==-1 or state.meal==i
		bird.body.position = bird.patch
		bird.body.rotation = Vector3(0.,bird.body.rotation.y,0.)
		bird.delay = 0.
	if target>=0: hold_meal()

func build() -> void:
	var feathers:=ShaderMaterial.new()
	feathers.shader=preload("res://atlas/meadow_feather.gdshader")
	var branch := Builder.new()
	var wood := Color("#756451")
	var base := PERCH-Vector3(.62,2.28,.09)
	var elbow := base+Vector3(-.18,1.80,.12)
	branch.tube(base,elbow,.113,.066,wood)
	branch.tube(elbow,PERCH-Vector3.UP*.115,.064,.023,wood)
	perch.crown(branch,PERCH)
	branch.tube(elbow,elbow+Vector3(-.27,.83,-.32),.048,.009,wood)
	var gen := RandomNumberGenerator.new()
	gen.seed = 229 if site_seed==0 else site_seed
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
				perch.leaf(mid,blade,width,green)
		var bird := Models.bird(self,false,feathers,1.)
		bird.patch = PATCH+direction*(.65+.23*(i%3))
		if site_seed!=0:
			bird.patch+=Vector3(gen.randf_range(-.22,.22),0.,gen.randf_range(-.23,.23))
			bird.body.scale*=gen.randf_range(.94,1.06)
		bird.roost = twig+direction*.12+Vector3.UP*(.014+.038*bird.body.scale.y)
		bird.cover = bird.roost
		bird.body.position = bird.patch
		bird.body.rotation.y = angle+.29*i
		bird.delay = 0.
		bird.activity = "跳啄草籽"
		bird.phase = gen.randf()*TAU
		flock.append(bird)
	Models.part(self,branch.finish(),perch.bark)
	perch.sprays.generate_normals()
	perch.sprays.index()
	Models.part(self,perch.sprays.commit(),perch.leaves)
	hawk = Models.bird(self,true,feathers,2.4)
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
	if delta.length_squared()<.0025:
		if dt>0.:body.position=destination
		return false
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
		var t:float=elapsed+bird.phase
		var dip:=pow(maxf(0.,-sin(elapsed*2.2+bird.phase)),5.) if bird.activity=="跳啄草籽" else 0.
		var scan:=.54*sin(t*3.7+.37*sin(4.5*t))
		bird.rig.pose(t,dt,.75*sin(elapsed*31.+bird.phase),flying,dip,scan)

# Keep forward momentum through the strike. Two quarter turns share a
# tangent, then approach from the side, clear of the parent trunk.
func fly_home(landing: Vector3, dt: float) -> bool:
	var body: Node3D = hawk.body
	if dt <= 0.: return true
	if return_path.point_count == 0:
		var start := body.position
		var ahead := body.basis.x.slide(Vector3.UP).normalized()
		var across := ahead.cross(Vector3.UP)
		var turn := start+ahead*.94+across*.94+Vector3.UP*.48
		var tangent := across*.52+Vector3.UP*.24
		return_path.bake_interval=.025
		return_path.add_point(start,Vector3.ZERO,ahead*.52+Vector3.UP*.07)
		return_path.add_point(turn,-tangent,tangent)
		var exit := start+across*1.88+Vector3.UP*minf(.95,(landing.y-start.y)*.67)
		var back := -ahead*.52+Vector3.UP*(exit.y-turn.y)*.39
		if start.distance_to(landing) > 2.:
			return_path.add_point(exit,-back,back)
			return_path.add_point(landing,exit.lerp(landing,.66)+across*.51-landing)
		else:
			return_path.add_point(landing,across*2.05+ahead*.70)
		flown = 0.
	var length := return_path.get_baked_length()
	var speed := lerpf(1.35,lerpf(3.25,4.1,smoothstep(2.6,3.75,flown)),smoothstep(0.,1.3,length-flown))
	flown = minf(length,flown+dt*speed)
	var flare := smoothstep(0.,.68,length-flown)
	var shift := landing-return_path.get_point_position(return_path.point_count-1)
	body.position = return_path.sample_baked(flown,true)+shift*smoothstep(.65,1.,flown/length)
	var axis := return_path.sample_baked(minf(length,flown+.05),true)-return_path.sample_baked(maxf(0.,flown-.05),true)
	var yaw := atan2(-axis.z,axis.x)
	var rate := angle_difference(body.rotation.y,yaw)/dt
	var bank := lerpf(body.rotation.x,clampf(rate*.13,-.53,.53),1.-exp(-10.*dt))
	body.rotation = Vector3(bank*flare,yaw,axis.normalized().y*.51*flare)
	if flown < length: return true
	body.position = landing
	return_path.clear_points()
	return false

func capture() -> void:
	var bird := flock[target]
	state.flock[target].lost = clock_hour
	state.last_meal = clock_hour
	state.meal = target
	state.remaining = EATING_SECONDS
	phase = Phase.CARRY
	bird.activity = "被雀鹰攫住"
	bird.rig.pose(0.,0.,0.,false,0.,0.)
	result = "雀鹰抓住了一只树麻雀"

func hold_meal() -> void:
	var bird := flock[state.meal]
	var body: Node3D = hawk.body
	bird.body.position = body.position+body.basis.x.normalized()*.024-body.basis.y.normalized()*.069
	bird.body.rotation = Vector3(1.27,body.rotation.y,0.)

func finish_meal() -> void:
	flock[state.meal].body.visible = false
	state.remaining = 0.
	state.meal = -1
	target = -1
	phase = Phase.WATCH
	return_path.clear_points()
	hawk.body.rotation = Vector3(0.,hawk.body.rotation.y,0.)

func animate(elapsed: float, dt: float, local_hour: float, absolute_hour: int, observer: Vector3) -> void:
	if absolute_hour>=0 and clock_hour!=absolute_hour: advance_clock(absolute_hour)
	var daylight := local_hour>=6. and local_hour<18.5
	var perched:=phase in [Phase.WATCH,Phase.EAT]
	perch.advance(elapsed,dt,perched)
	var landing:=PERCH+perch.high
	if perched:hawk.body.position=landing
	for sparrow in flock:
		sparrow.cover=sparrow.roost+perch.hedge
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
				if hawk.body.position.distance_to(grasp)<.095 and dt>0.:
					capture()
					hold_meal()
		Phase.CARRY:
			flying = fly_home(landing,dt)
			hawk_activity = "抓着猎物飞回枝头"
			hold_meal()
			if not flying: phase = Phase.EAT
		Phase.EAT:
			hold_meal()
			hawk_activity = "以爪按住树麻雀，低头取食"
			state.remaining = maxf(0.,state.remaining-dt)
			if state.remaining<=0.: finish_meal()
		Phase.RETURN:
			flying = fly_home(landing,dt)
			hawk_activity = "扑空后飞回栖枝"
			if not flying:
				phase = Phase.WATCH
				rest = 16.
	if phase==Phase.WATCH and not daylight: hawk.body.position = landing
	hawk.activity = hawk_activity
	var dip:=absf(sin(elapsed*4.8))*.92 if phase==Phase.EAT else 0.
	var spread_claws: bool = phase==Phase.CARRY or (phase==Phase.RETURN and hawk.body.position.distance_to(landing)<.65)
	if phase==Phase.PURSUIT:
		spread_claws = hawk.body.position.distance_to(flock[target].body.position)<1.
	var beat := sin(elapsed*14.)*.69* (1.-smoothstep(.43,.56,fposmod(elapsed,.85))+smoothstep(.74,.85,fposmod(elapsed,.85)))
	hawk.rig.pose(elapsed,dt,beat,flying,dip,.73*sin(elapsed*1.84+.42*sin(elapsed*3.7)),spread_claws)

# Popup entries may outlive the bird that occupied a nest slot.
static func live_slot(records: Dictionary, id: int) -> int:
	if id<0 or records.is_empty(): return -1
	var index := id%COUNT
	var slot: Dictionary = records.flock[index]
	return index if slot.id==id and slot.lost==-1 else -1

func subjects(prefix: String, place: String) -> Array[Dictionary]:
	var records: Array[Dictionary] = [Field.specimen(prefix,"animal","雀鹰",0,place,hawk_activity,position+hawk.body.position)]
	for i in COUNT:
		if state.flock[i].lost>=0: continue
		var bird := flock[i]
		records.append(Field.specimen(prefix,"animal","树麻雀",state.flock[i].id,place,bird.activity,position+bird.body.position))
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
