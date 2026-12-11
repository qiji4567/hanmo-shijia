extends Node3D

const Fauna = preload("res://atlas/field_fauna.gd")
const Builder = preload("res://atlas/animal_mesh_builder.gd")
const Population = preload("res://atlas/herbivore_population.gd")
const MeadowRaptors = preload("res://atlas/meadow_raptors.gd")
var avian: MeadowRaptors
const FIRST_HOMES := [Vector3(12,0,53),Vector3(16.4,0,55.4),Vector3(17.4,0,59),Vector3(-46,0,86),Vector3(-49,0,90)]
const REMAINS_DAYS := 3
# Several days of food for two wolves at an adult deer; fawns yield smaller meals.
# https://wolf.org/wolf-info/basic-wolf-info/biology-and-behavior/hunting-feeding-behavior/
const FULL_MEAL_HOURS := 120.
var population: Dictionary = {}
var deer_coat := ShaderMaterial.new()
var limb_coat := ShaderMaterial.new()
var deer_body: Mesh
var heads: Array[Mesh] = []
var ups: Array[Mesh] = []
var lows: Array[Mesh] = []
const COAT=Color("#957148")
const BELLY=Color("#c6ab80")
const HOOF=Color("#38322c")
const BONE=Color("#b19b79")
const WOLF_DEN=Vector3(-37,0,85)
var quarry: Dictionary = {}
var carcass: Dictionary = {}
var chase_time := 0.
var recover_time := 0.
var pack_fullness := 0.
var last_hour := -1.
var history := preload("res://atlas/wildlife_history.gd").new()
var last_feeding_clock := -1
var animals:Array=[]
var birds:Array=[]
var wolves:Array=[]
var hour:=10.0
var coat_material:=StandardMaterial3D.new()
var rng:=RandomNumberGenerator.new()

func bind_avian(state: Dictionary, absolute_hour: int) -> void:
	if avian == null:
		avian = MeadowRaptors.new()
		add_child(avian)
	avian.bind(state,absolute_hour)
	avian.animate(0.,0.,hour,absolute_hour,Vector3.INF)

func avian_subjects(prefix: String, place: String) -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	if avian != null: records = avian.subjects(prefix,place)
	return records

func avian_brief() -> String:
	return avian.brief() if avian != null else ""

func bind_life_history(town_history: Dictionary) -> void:
	history.entries = town_history
	var fallen: Dictionary = town_history.get("fallen",{})
	for index: int in fallen:
		if index < 0 or index >= animals.size(): continue
		var deer: Dictionary = animals[index]
		if not population.is_empty() and population.animals[index].alive:
			Population.kill(population,index,population.day,"被狼捕食")
		if not deer.has("body"): continue
		deer.alive = false
		deer.fallen_at = fallen[index]
		deer.activity = "已倒地"
		deer.roll = 1.43
		pose_fallen_deer(deer,0.)
	var saved: Dictionary = town_history.get("pack",{})
	if not saved.is_empty():
		pack_fullness = saved.fullness
		last_feeding_clock = saved.hour
		last_hour = -1.
		if saved.prey >= 0 and saved.prey < animals.size() and animals[saved.prey].has("body"):
			carcass = animals[saved.prey]
			carcass.meat_left = saved.meat

func _remember_pack() -> void:
	if history.hour < 0: return
	if pack_fullness <= 0. and carcass.is_empty():
		history.entries.erase("pack")
		return
	history.entries["pack"] = {"prey":animals.find(carcass) if not carcass.is_empty() else -1,
		"meat":float(carcass.get("meat_left",0.)), "fullness":pack_fullness, "hour":history.hour}

func model(parent:Node3D,mesh:Mesh) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=coat_material
	parent.add_child(part)
	return part

func torso()->ArrayMesh:
	var b=Builder.new()
	# The croup, tucked flank and deeper brisket form one continuous hide.
	b.loft([Vector4(-.695,.90,.012,.014),Vector4(-.664,.90,.125,.095),
		Vector4(-.568,.904,.218,.164),Vector4(-.425,.905,.259,.191),
		Vector4(-.29,.889,.236,.172),Vector4(-.15,.875,.218,.151),
		Vector4(.005,.865,.249,.18),Vector4(.155,.857,.279,.196),
		Vector4(.282,.886,.30,.185),Vector4(.39,.925,.263,.156),
		Vector4(.456,.961,.191,.122),Vector4(.49,.984,.075,.061),Vector4(.498,.991,.003,.003)],COAT,BELLY,24)
	b.loft([Vector4(-.786,.874,.009,.012),Vector4(-.748,.900,.040,.039),
		Vector4(-.69,.947,.059,.054),Vector4(-.615,.976,.028,.034)],
		COAT.darkened(.2),Color("#e5d8bb"),16)
	return b.finish()

func deer_ear(b,side:float)->void:
	var base := Vector3(.262,.50,side*.060)
	var tip := Vector3(.134,.656,side*.211)
	var previous: Array[Vector3] = []
	for i in 9:
		var t := i/8.
		var arch := sin(PI*t)
		var mid := base.lerp(tip,t)+Vector3(.012*arch,.021*arch,0)
		var width := (.003+.057*pow(maxf(0.,arch),.76))*(1.-.15*t)
		var rim := Vector3(0,.72,-side*.66)*width
		var ring: Array[Vector3] = [mid+rim,mid+Vector3(-width*.44,0,0),mid-rim,mid+Vector3(-width*.72,0,0)]
		if i>0:
			for j in 4:
				var next := (j+1)%4
				var tint := Color("#9e7962").lerp(BELLY,.28*t) if j<2 else COAT
				b.tri(previous[j],ring[j],previous[next],tint)
				b.tri(previous[next],ring[j],ring[next],tint)
		previous = ring

func head(has_antlers:bool)->ArrayMesh:
	var b=Builder.new()
	b.loft([Vector4(-.119,.066,.115,.111),Vector4(-.063,.092,.177,.139),
		Vector4(.018,.161,.192,.137),Vector4(.107,.265,.165,.111),
		Vector4(.174,.373,.131,.095),Vector4(.224,.431,.113,.083),
		Vector4(.276,.462,.122,.091),Vector4(.327,.471,.124,.10),
		Vector4(.38,.461,.113,.096),Vector4(.423,.444,.095,.085),
		Vector4(.471,.427,.082,.070),Vector4(.523,.412,.067,.060),
		Vector4(.582,.400,.053,.054),Vector4(.624,.40,.031,.046)],COAT,BELLY,24)
	b.ellipsoid(Vector3(.609,.42,0),Vector3(.037,.028,.055),HOOF,16)
	for side in [-1.,1.]:
		deer_ear(b,side)
		var eye := Vector3(.388,.487,side*.092)
		b.ellipsoid(eye,Vector3(.032,.023,.009),COAT.darkened(.40),14)
		b.ellipsoid(eye+Vector3(.002,.001,side*.004),Vector3(.021,.016,.011),Color("#30241f"),16)
		b.ellipsoid(eye+Vector3(.008,.006,side*.013),Vector3(.003,.003,.002),Color("#ddd4bd"),8)
		b.ellipsoid(Vector3(.625,.427,side*.047),Vector3(.013,.008,.004),Color("#211f1d"),12)
		b.tube(Vector3(.52,.386,side*.057),Vector3(.613,.391,side*.046),.0028,.0017,HOOF,6)
		if has_antlers:
			var base := Vector3(.274,.55,side*.055)
			var brow := base+Vector3(-.024,.102,side*.046)
			var fork := brow+Vector3(-.101,.127,side*.077)
			var crown := fork+Vector3(-.117,.110,side*.055)
			var beam := [base,brow,fork,crown,crown+Vector3(-.012,.104,side*.039),
				crown+Vector3(.035,.193,side*.06)]
			for k in range(beam.size()-1):
				b.tube(beam[k],beam[k+1],.026-.0048*k,.0212-.0048*k,BONE,10)
			b.ellipsoid(base,Vector3(.040,.028,.034),BONE.darkened(.23),12)
			b.tube(brow,brow+Vector3(.072,.065,side*.017),.017,.010,BONE,9)
			b.tube(brow+Vector3(.072,.065,side*.017),brow+Vector3(.119,.15,side*.026),.010,.002,BONE,8)
			b.tube(crown,crown+Vector3(-.102,.12,side*.044),.014,.002,BONE,9)
	return b.finish()

func upper_leg(hind:bool)->ArrayMesh:
	var b=Builder.new()
	var knee := Vector3(-.092 if hind else .028,-.36,0)
	var joint := Vector3(.073 if hind else -.025,-.172,0)
	b.ellipsoid(Vector3(.006,-.018,0),Vector3(.116 if hind else .079,.147,.063),COAT,16)
	b.tube(Vector3.ZERO,joint,.097 if hind else .066,.058,COAT,14)
	b.ellipsoid(joint,Vector3(.065,.066,.051),COAT,14)
	b.tube(joint,knee,.058,.030,COAT,14)
	b.ellipsoid(knee,Vector3(.039,.055,.032),COAT,12)
	return b.finish()

func lower_leg(hind:bool)->ArrayMesh:
	var b=Builder.new()
	var ankle=Vector3(.067 if hind else -.017,-.36,0)
	var toe=ankle+Vector3(.043,-.074,0)
	b.tube(Vector3.ZERO,ankle,.031,.016,BELLY,12)
	b.ellipsoid(ankle,Vector3(.025,.032,.022),COAT,12)
	b.tube(ankle,toe,.022,.020,COAT.darkened(.18),12)
	for side in [-1.,1.]:
		b.ellipsoid(toe+Vector3(.016,-.004,side*.012),Vector3(.042,.023,.0115),HOOF,12)
	return b.finish()

func bird_body()->ArrayMesh:
	var b=Builder.new()
	var back=Color("#8b9a96")
	var breast=Color("#dddccf")
	b.loft([Vector4(-.32,.02,.018,.022),Vector4(-.20,.04,.078,.085),
		Vector4(-.04,.02,.109,.088),Vector4(.12,.03,.10,.073),Vector4(.22,.04,.041,.045)],back,breast)
	var throat=Vector3(.20,.03,0)
	b.tube(throat,Vector3(.26,.085,0),.06,.043,breast)
	b.tube(Vector3(.26,.085,0),Vector3(.36,.095,0),.044,.035,breast)
	b.ellipsoid(Vector3(.36,.102,0),Vector3(.081,.045,.043),back)
	b.tube(Vector3(.397,.106,0),Vector3(.57,.091,0),.029,.002,Color("#be9a55"))
	for side in [-1,1]:
		b.ellipsoid(Vector3(.387,.115,side*.039),Vector3(.009,.008,.005),HOOF,6)
	return b.finish()

func wing(side:int)->ArrayMesh:
	var b=Builder.new()
	var root=Vector3(.12,0,0)
	var front=Vector3(.09,.075,side*.47)
	var tip=Vector3(-.12,-.02,side*.88)
	var back=Vector3(-.225,0,side*.40)
	var slate=Color("#626f73")
	b.tri(root,front,back,slate)
	b.tri(root,back,Vector3(-.14,0,0),slate)
	for i in 9:
		var t=i/8.
		var a=front.lerp(back,t*.80)
		var end=tip+Vector3(-.24*t,-.036*sin(PI*t),-side*.29*pow(t,1.35))
		Fauna.flight_feather(b,a,end,.041,Color("#414d50").lerp(slate,t))
	return b.finish()

func build(seed_value:int)->void:
	rng.seed=seed_value
	coat_material.vertex_color_use_as_albedo=true
	coat_material.vertex_color_is_srgb=true
	coat_material.roughness=.93
	coat_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	deer_coat.shader = preload("res://atlas/local_pelt.gdshader")
	limb_coat.shader = preload("res://atlas/country_pelt.gdshader")
	deer_body = torso()
	heads.assign([head(false),head(true)])
	ups.assign([upper_leg(false),upper_leg(true)])
	lows.assign([lower_leg(false),lower_leg(true)])
	for i in FIRST_HOMES.size():
		animals.append(make_deer(FIRST_HOMES[i],i==0,[1.08,.9,.64,.95,.72][i]))
	var torso_mesh=bird_body()
	var wings=[wing(-1),wing(1)]
	var leg_builder=Builder.new()
	for side in [-1,1]:
		var shin=Vector3(-.025,-.26,side*.055)
		leg_builder.tube(Vector3(0,0,side*.055),shin,.015,.009,HOOF)
		for toe in [-1,1]:
			leg_builder.tube(shin,shin+Vector3(.09,0,toe*.036),.009,.003,HOOF)
	var feet_mesh=leg_builder.finish()
	# A weathered snag at each meadow provides real supports at the overnight poses.
	var bark=Color("#716456")
	var branches=Builder.new()
	for flock in 2:
		var trunk=Vector3(-24,0,74) if flock==0 else Vector3(32,0,84)
		var crotch=trunk+Vector3(.34,2.6,-.12)
		branches.tube(trunk,crotch,.22,.13,bark)
		branches.tube(crotch,crotch+Vector3(-.25,1.8,-.4),.13,.035,bark)
		for rank in 6:
			var azimuth=rank*TAU/6.+.4
			var direction=Vector3(cos(azimuth),0,sin(azimuth))
			var shoulder=crotch+Vector3.UP*(rank*.13-.40)
			var elbow=shoulder+direction*.95+Vector3.UP*.41
			var perch=elbow+direction*.57
			branches.tube(shoulder,elbow,.077,.049,bark)
			branches.tube(elbow,perch+direction*.32,.051,.023,bark)
			var body=Node3D.new()
			add_child(body)
			model(body,torso_mesh)
			var feet=model(body,feet_mesh)
			feet.position=Vector3(-.07,-.05,0)
			var left=model(body,wings[0])
			var right=model(body,wings[1])
			var meadow=Vector3(-13,0,56) if flock==0 else Vector3(14,0,68)
			var patch=meadow+direction*(2.+.30*rank)
			birds.append({"body":body,"wings":[left,right],"feet":feet,
				"perch":perch+Vector3.UP*.35,"patch":patch+Vector3.UP*.31,
				"phase":rng.randf()*TAU,"offset":rng.randf_range(-.42,.42),"activity":"",
				"refuge":0.0,"quiet_time":0.0})
	model(self,branches.finish())
	build_wolves()

func make_deer(home: Vector3, antlers: bool, size: float) -> Dictionary:
	var body := Node3D.new()
	add_child(body)
	body.position = home
	body.rotation.y = rng.randf_range(-1.5,1.5)
	body.scale = Vector3.ONE*size
	model(body,deer_body).material_override = deer_coat
	var neck := model(body,heads[int(antlers)])
	neck.material_override = limb_coat
	neck.position = Vector3(.34,.93,0)
	var legs := []
	for hind in [0,1]:
		for side in [-1,1]:
			var hip := model(body,ups[hind])
			hip.material_override = limb_coat
			hip.position = Vector3(-.43 if hind else .27,.82,side*.094)
			var ankle := model(hip,lows[hind])
			ankle.material_override = limb_coat
			ankle.position = Vector3(-.092 if hind else .028,-.36,0)
			legs.append([hip,ankle])
	return {"body":body,"home":home,"neck":neck,"legs":legs,"phase":rng.randf_range(0,TAU),
		"activity":"低头啃草","alive":true,"roll":0.,"sick":false,"stage":"","mother":-1}

func deer_home(record: Dictionary) -> Vector3:
	var id: int = record.id
	if id < FIRST_HOMES.size(): return FIRST_HOMES[id]
	if record.mother >= 0 and record.mother < animals.size() and Population.stage(population,record)=="幼年":
		var mother: Dictionary = animals[record.mother]
		if mother.has("body"):
			var p: Vector3 = mother.body.position
			return Vector3(p.x,0.,p.z) + Vector3(cos(id),0.,sin(id))*1.7
	# Two open glades beyond the town walls. A stable position keeps return visits coherent.
	var angle := id*2.39996
	var center := Vector3(-54.,0.,96.) if id%3 != 0 else Vector3(-56.,0.,83.)
	var radius := 3.+fposmod(id*3.9,11.)
	return center + Vector3(cos(angle),0.,sin(angle))*radius

func sync_population(pop: Dictionary) -> void:
	population = pop
	for record: Dictionary in pop.animals:
		var id: int = record.id
		if animals.size() == id: animals.append({})
		var deer: Dictionary = animals[id]
		if not record.alive and pop.day-record.died >= REMAINS_DAYS:
			if not deer.is_empty() and deer.has("body"):
				if is_same(deer,quarry): quarry = {}
				if is_same(deer,carcass): carcass = {}
				deer.body.queue_free()
				deer.erase("body")
				deer.erase("neck")
				deer.erase("legs")
			deer.alive = false
			deer.activity = str(record.cause)
			continue
		var stage := Population.stage(pop,record)
		var antlers: bool = record.sex=="M" and stage in ["成年","老年"]
		var size := Population.size_factor(pop,record)
		if not deer.has("body"):
			deer = make_deer(deer_home(record),antlers,size)
			animals[id] = deer
		deer.body.scale = Vector3.ONE*size
		deer.neck.mesh = heads[int(antlers)]
		deer.stage = stage
		deer.sick = record.sick
		deer.mother = record.mother if stage=="幼年" else -1
		if not record.alive and deer.alive:
			if is_same(deer,quarry): quarry = {}
			deer.alive = false
			deer.fallen_at = deer.body.position
			deer.fallen_at.y = 0.
			deer.activity = str(record.cause)
			deer.roll = 1.43
			pose_fallen_deer(deer,0.)

func build_wolves()->void:
	var b=Builder.new()
	var fur=Color("#766f62")
	var ruff=Color("#ac9e85")
	var dark=Color("#514e49")
	b.loft([Vector4(-.67,.66,.08,.09),Vector4(-.53,.70,.20,.16),
		Vector4(-.22,.69,.19,.14),Vector4(.09,.70,.245,.18),
		Vector4(.36,.79,.26,.17),Vector4(.52,.88,.19,.135),
		Vector4(.62,.96,.11,.10)],fur,ruff)
	var tail_base=Vector3(-.55,.76,.012)
	var tail_tip=Vector3(-.95,.41,.045)
	b.tube(tail_base,tail_tip,.085,.10,fur)
	b.tube(tail_tip,Vector3(-1.13,.32,.06),.10,.015,dark)
	var body_mesh=b.finish()
	b=Builder.new()
	b.loft([Vector4(-.12,0,.13,.13),Vector4(.02,.05,.16,.13),
		Vector4(.17,.032,.12,.10),Vector4(.32,-.02,.068,.075),
		Vector4(.42,-.03,.047,.052)],fur,ruff)
	b.ellipsoid(Vector3(.415,-.013,0),Vector3(.044,.04,.056),HOOF)
	for side in [-1,1]:
		var ear=Vector3(-.015,.14,side*.082)
		b.tube(ear,ear+Vector3(-.045,.16,side*.03),.072,.003,dark,5)
		b.ellipsoid(Vector3(.15,.069,side*.107),Vector3(.024,.015,.011),HOOF)
	var head_mesh=b.finish()
	var leg_meshes=[]
	for hind in [false,true]:
		b=Builder.new()
		var knee=Vector3(.08 if hind else -.03,-.27,0)
		var hock=Vector3(-.09 if hind else -.035,-.48,0)
		var paw=Vector3(-.04 if hind else .015,-.61,0)
		b.tube(Vector3.ZERO,knee,.096 if hind else .077,.045,fur)
		b.tube(knee,hock,.047,.029,ruff)
		b.tube(hock,paw,.032,.028,ruff)
		b.ellipsoid(paw+Vector3(.035,-.009,0),Vector3(.070,.032,.039),dark)
		leg_meshes.append(b.finish())
	for i in 2:
		var body=Node3D.new()
		add_child(body)
		model(body,body_mesh)
		var muzzle=model(body,head_mesh)
		muzzle.position=Vector3(.54,.94,0)
		var legs=[]
		for hind in [0,1]:
			for side in [-1,1]:
				var limb=model(body,leg_meshes[hind])
				limb.position=Vector3(-.43 if hind else .28,.65,side*.107)
				legs.append(limb)
		body.position = WOLF_DEN + Vector3(i*2.,-.39,i*1.15)
		wolves.append({"body":body,"head":muzzle,"legs":legs,"activity":"伏在窝边","patrolling":false})

func choose_quarry() -> Dictionary:
	var best := INF
	var nearest := {}
	var reach := 23.
	if not population.is_empty():
		# Fewer deer visiting this glade leave fewer opportunities to pick up a trail.
		var local_count := 0
		for member: Dictionary in animals:
			if member.alive and WOLF_DEN.distance_to(member.home)<=32.: local_count += 1
		reach = lerpf(9.,23.,minf(1.,local_count/12.))
	for deer: Dictionary in animals:
		if not deer.get("alive",false): continue
		# The woods around the den and the open pasture at the gate are separate ranges.
		if WOLF_DEN.distance_to(deer.home)>32.: continue
		var body: Node3D = deer.body
		for wolf: Dictionary in wolves:
			var gap: float = wolf.body.position.distance_to(body.position)
			var cost := gap * body.scale.y * body.scale.y
			if deer.sick or deer.stage=="幼年": cost *= .55
			if gap < reach and cost < best:
				best = cost
				nearest = deer
	return nearest

func animate_wolves(elapsed: float, dt: float) -> void:
	var elapsed_hours := 0.
	if last_feeding_clock >= 0 and history.hour >= 0:
		elapsed_hours = maxi(0,history.hour-last_feeding_clock)
	elif last_hour >= 0.:
		elapsed_hours = fposmod(hour-last_hour,24.)
	pack_fullness = maxf(0.,pack_fullness-elapsed_hours/FULL_MEAL_HOURS)
	if history.hour>=0: last_feeding_clock = history.hour
	last_hour = hour
	recover_time = maxf(0.,recover_time-dt)
	var night := hour >= 17.5 or hour < 6.5
	if not quarry.is_empty():
		chase_time += dt
		if not night or chase_time > 8. or WOLF_DEN.distance_to(quarry.body.position)>65.:
			if dt > 0.:
				var escaped := animals.find(quarry)
				history.record("鹿",escaped,"两匹狼收住脚。这一趟追逐结束时，它还站着。")
				for i in wolves.size():
					history.record("狼",i,"它放过了%s，这一趟空口而回。" % history.deer_name(escaped))
			quarry = {}
			recover_time = 20.
	if dt>0. and night and quarry.is_empty() and carcass.is_empty() and pack_fullness<.28 and recover_time<=0.:
		quarry = choose_quarry()
		chase_time = 0.
		if quarry.is_empty(): recover_time = 1.5
	var eaters := 0
	for i in wolves.size():
		var wolf: Dictionary = wolves[i]
		var previous: String = wolf.activity
		var body: Node3D = wolf.body
		var h := fposmod(hour+i*.4,24.)
		var patrol := clampf(fposmod(h-17.,24.)/14.,0.,1.)
		var active := smoothstep(0.,.055,patrol)*(1.-smoothstep(.945,1.,patrol))
		var theta := patrol*TAU*2.
		var den := WOLF_DEN+Vector3(i*2.,0,i*1.15)
		var goal := den + Vector3(7.5*sin(theta),0.,3.8*(1.-cos(theta)))
		var speed := 1.4
		var crouch := 1.-active
		var feeding := false
		wolf.activity = "沿林缘巡行" if active>.3 else "伏在窝边"
		if not carcass.is_empty():
			var sign_z := 1. if i==0 else -1.
			goal = carcass.fallen_at + Vector3(0.,0.,.72*sign_z)
			feeding = Vector2(body.position.x,body.position.z).distance_to(Vector2(goal.x,goal.z))<.24
			wolf.activity = "低头分食鹿肉" if feeding else "走向猎物"
			speed = 2.6
			crouch = .48 if feeding else 0.
			if feeding: eaters += 1
		elif not quarry.is_empty():
			goal = quarry.body.position
			speed = 7.4
			wolf.activity = "追赶鹿群"
			crouch = 0.
		elif pack_fullness>.55:
			goal = den
			crouch = 1. if body.position.distance_squared_to(den)<1. else 0.
			wolf.activity = "饱食歇息" if crouch>0. else "吃饱归窝"
		var old := Vector3(body.position.x,0.,body.position.z)
		var next := old.move_toward(goal,dt*speed)
		if dt==0. and quarry.is_empty() and carcass.is_empty():
			# A direct calendar jump can start a visit at an existing patrol or rest site.
			next = goal
		var face := goal-old
		if feeding: face = carcass.fallen_at-next
		if face.length_squared()>.001: body.rotation.y = rotate_toward(body.rotation.y,atan2(-face.z,face.x),dt*5.)
		body.position = next - Vector3.UP*.39*crouch
		wolf.patrolling = crouch < .8
		var moving := dt>0. and next.distance_squared_to(old)>.000001
		var gait := (sin(elapsed*(9. if speed>5. else 4.4)+i)*.49) if moving else 0.
		for j in 4:
			wolf.legs[j].rotation.z = lerpf(gait*(1. if j in [0,3] else -1.),1.23 if j<2 else -1.23,crouch)
		wolf.head.position.y = .54 if feeding else .94
		wolf.head.rotation.z = -.70+.19*sin(elapsed*5.+i) if feeding else lerpf(-.08,-.48,crouch)
		if dt > 0. and previous != wolf.activity:
			var prey: Dictionary = quarry if not quarry.is_empty() else carcass
			history.wolf_change(i,wolf,previous,animals.find(prey) if not prey.is_empty() else -1)
		if dt > 0. and not quarry.is_empty() and next.distance_to(quarry.body.position)<.85 and body.basis.x.dot(face.normalized())>.7:
			carcass = quarry
			quarry = {}
			carcass.alive = false
			carcass.activity = "已倒地"
			carcass.fallen_at = carcass.body.position
			var size: float = carcass.body.scale.y
			carcass.meat_left = clampf(.6+(size-.5),.6,1.) if not population.is_empty() else 1.
			var fallen_id := animals.find(carcass)
			if not population.is_empty():
				Population.kill(population,fallen_id,population.day,"被狼捕食")
			var fallen: Dictionary = history.entries.get("fallen",{})
			fallen[fallen_id] = carcass.fallen_at
			history.entries["fallen"] = fallen
			history.record("鹿",fallen_id,"狼贴到身边，这只鹿在林缘倒下。")
			history.record("狼",i,"它追到%s身边。鹿倒在了它脚边。" % history.deer_name(fallen_id))
	if eaters > 0:
		var portion := minf(carcass.meat_left,eaters*dt*.046)
		carcass.meat_left -= portion
		pack_fullness = minf(1.,pack_fullness+portion)
		if carcass.meat_left <= .0001: carcass = {}

func pose_fallen_deer(deer: Dictionary, dt: float) -> void:
	var body: Node3D = deer.body
	deer.roll = move_toward(deer.roll,1.43,dt*3.6)
	var tilt := sin(float(deer.roll))
	var side := Vector3.BACK.rotated(Vector3.UP,body.rotation.y)
	body.position = deer.fallen_at + (Vector3.UP*.17-side*.86)*body.scale.y*tilt
	body.rotation.x = deer.roll
	deer.neck.rotation.z = -.62
	for pair in deer.legs:
		pair[0].rotation.z = -.35
		pair[1].rotation.z = .63

func animate_bird(bird:Dictionary, elapsed:float, dt:float, observer:Vector3)->void:
	var h=fposmod(hour+bird.offset,24.)
	var perch:Vector3=bird.perch
	var patch:Vector3=bird.patch
	var body:Node3D=bird.body
	var returning=false
	var t=0.
	var activity="夜栖"
	if h>=5.5 and h<7.:
		t=(h-5.5)/1.5
		activity="飞行"
	elif (h>=7. and h<11.) or (h>=15. and h<18.):
		t=1.
		activity="觅食"
	elif (h>=11. and h<12.5) or (h>=18. and h<19.5):
		returning=true
		t=1.-(h-(11. if h<12.5 else 18.))/1.5
		activity="飞行"
	elif h>=12.5 and h<13.5:
		activity="午歇"
	elif h>=13.5 and h<15.:
		t=(h-13.5)/1.5
		activity="飞行"
	# The feeding ground and its real roost share a single flight path. A
	# disturbance can cut a descent short or keep the birds on their branches.
	if t > 0.0 and observer.distance_squared_to(patch) < 10.0 * 10.0:
		bird.quiet_time = 3.0 + bird.phase * 0.25
	else:
		bird.quiet_time = maxf(0.0, bird.quiet_time - dt)
	var fleeing:bool = bird.quiet_time > 0.0
	bird.refuge = move_toward(bird.refuge, 1.0 if fleeing else 0.0, dt * (0.57 if fleeing else 0.31))
	var feeding_limit:float = 1.0 - bird.refuge
	if feeding_limit < t:
		t = feeding_limit
		returning = fleeing
		activity = "在枝上警戒" if t == 0.0 else ("受惊飞起" if fleeing else "飞回草甸")
	var arc=sin(PI*t)
	var span=smoothstep(0.,.22,arc)
	body.position=perch.lerp(patch,smoothstep(0.,1.,t))+Vector3.UP*arc*4.8
	var yaw=atan2(perch.z-patch.z,patch.x-perch.x) + (PI if returning else 0.)
	body.rotation.y=lerp_angle(bird.phase,yaw,span)
	var peck=pow(maxf(0.,sin(elapsed*2.8+bird.phase)),4.) if activity=="觅食" else 0.
	body.rotation.z=-.56*peck
	bird.feet.rotation.z=-1.3*span-body.rotation.z
	var flap=.07+.55*sin(elapsed*5.2+bird.phase)
	for side in [-1,1]:
		var feather:Node3D=bird.wings[0 if side<0 else 1]
		feather.rotation.y=-side*1.30*(1.-span)
		feather.rotation.x=side*lerpf(.07,flap,span)
		feather.scale.z=lerpf(.48,1.,span)
	bird.activity=activity

# Each deer beds down during the quiet middle of the day and part of the
# night. Individuals in the same herd settle several minutes apart.
static func bedding(hour_of_day: float, phase: float) -> float:
	var h := fposmod(hour_of_day + .25 * sin(phase),24.)
	var midday := smoothstep(11.5,12.25,h) * (1.-smoothstep(14.,14.75,h))
	var night := (1.-smoothstep(3.5,4.5,h)) + smoothstep(21.,22.,h)
	return maxf(midday,night)

func animate_deer(deer:Dictionary, elapsed:float, dt:float, observer:Vector3)->void:
	if not deer.alive:
		pose_fallen_deer(deer,dt)
		return
	var body:Node3D = deer.body
	var home:Vector3 = deer.home
	var phase:float = deer.phase
	if deer.mother >= 0:
		var mother: Dictionary = animals[deer.mother]
		if mother.get("alive",false):
			var p: Vector3 = mother.body.position
			home = Vector3(p.x,0.,p.z)+Vector3(cos(phase),0.,sin(phase))*1.8
	var walk_t := elapsed * 0.072 + phase
	var walk := smoothstep(-0.26, 0.55, sin(walk_t * 0.91 + 0.45))
	var target := home + Vector3(cos(walk_t)*1.65, 0, sin(walk_t)*1.25)
	var speed := 0.35 + walk * 0.4
	var head_pitch := lerpf(-1.68, 0.09, walk)
	deer.activity = "低头啃草" if head_pitch < -0.8 else "抬头走动"
	if deer.sick: deer.activity = "垂头缓行"
	var rest := bedding(hour,phase)
	# Position and gait use the hoof plane. Lowering the body to fold its
	# legs must not cause a resting animal to slide towards its feeding spot.
	var foot := Vector3(body.position.x,home.y,body.position.z)
	target = target.lerp(foot,rest)
	head_pitch = lerpf(head_pitch,-.22,rest)
	if rest > .7: deer.activity = "卧息反刍"

	var threat := observer
	var wolf_nearby := false
	var nearest_wolf := Vector3.INF
	var nearest_wolf_d2 := INF
	for wolf: Dictionary in wolves:
		var pos: Vector3 = wolf.body.position
		var d2 := body.position.distance_squared_to(pos)
		if d2 < nearest_wolf_d2 and (wolf.patrolling or d2 < 36.):
			nearest_wolf = pos
			nearest_wolf_d2 = d2
	var being_chased := not quarry.is_empty() and nearest_wolf_d2 < 22.*22.
	if being_chased or nearest_wolf_d2 < body.position.distance_squared_to(observer):
		threat = nearest_wolf
		wolf_nearby = true
	var distance := foot.distance_to(threat)
	var direction := target - foot
	if distance < (25. if wolf_nearby else 16.):
		rest = 0.
		var away := foot - threat
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.0001 else body.basis.x.normalized()
		head_pitch = 0.16
		direction = -away
		target = foot
		deer.activity = "抬头警戒"
		if wolf_nearby and distance < (22. if not quarry.is_empty() else 13.):
			target = body.position + away*8.
			direction = away
			speed = 4.65 if (deer.stage=="幼年" or body.scale.y < .8) else 8.1
			deer.activity = "躲狼奔逃"
		elif not wolf_nearby and distance < 10.0:
			# Keep the flight within the meadow on the safe side of the town wall.
			target = home + (foot + away * (11.0 - distance) - home).limit_length(7.0)
			if target.distance_squared_to(foot) > 0.01:
				direction = target - foot
				speed = 3.4
				deer.activity = "转身逃开"

	if deer.sick:
		speed *= .6
		head_pitch -= .18
	elif deer.stage == "老年":
		speed *= .84
	var next := foot.move_toward(target, dt * speed)
	var stride := next.distance_to(foot) / dt if dt > 0.0 else 0.0
	body.position = next - Vector3.UP*.51*body.scale.y*rest
	if direction.length_squared() > 0.0001:
		body.rotation.y = rotate_toward(body.rotation.y, atan2(-direction.z, direction.x), dt * 5.0)
	deer.neck.rotation.z = move_toward(deer.neck.rotation.z, head_pitch + sin(elapsed*0.75+phase)*0.045, dt * 4.0)
	var amplitude := clampf(stride * 0.35, 0.0, 0.62)
	for j in 4:
		var leg_phase := elapsed * (6.6 if stride > 1.0 else 1.75) + phase + (PI if j in [1,2] else 0.0)
		var fold := 1.18 if j < 2 else -1.18
		deer.legs[j][0].rotation.z = lerpf(sin(leg_phase)*amplitude,fold,rest)
		deer.legs[j][1].rotation.z = lerpf(maxf(0.,-cos(leg_phase))*amplitude,-2.*fold,rest)

func animate(elapsed:float, dt:float, observer:Vector3 = Vector3.INF)->void:
	animate_wolves(elapsed,dt)
	if avian != null: avian.animate(elapsed,dt,hour,history.hour,observer)
	for i in animals.size():
		var deer: Dictionary = animals[i]
		if not deer.has("body"): continue
		var previous: String = deer.activity
		animate_deer(deer,elapsed,dt,observer)
		if dt > 0. and previous != deer.activity:
			history.deer_change(i,deer,previous)
	for i in birds.size():
		var bird: Dictionary = birds[i]
		var previous: String = bird.activity
		animate_bird(bird,elapsed,dt,observer)
		if dt > 0. and previous != bird.activity:
			history.bird_change(i,bird,previous)
	if dt > 0.: _remember_pack()
