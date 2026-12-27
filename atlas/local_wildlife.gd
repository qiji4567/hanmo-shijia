extends Node3D

const Fauna = preload("res://atlas/field_fauna.gd")
const Builder = preload("res://atlas/animal_mesh_builder.gd")
const WoodlandRig = preload("res://atlas/woodland_rig.gd")
const Wader = preload("res://atlas/wader_rig.gd")
const Population = preload("res://atlas/herbivore_population.gd")
const MeadowRaptors = preload("res://atlas/meadow_raptors.gd")
var avian: MeadowRaptors
var trunks:=preload("res://atlas/trunk_clearance.gd").new()
const FIRST_HOMES := [Vector3(12,0,53),Vector3(16.4,0,55.4),Vector3(17.4,0,59),Vector3(-46,0,86),Vector3(-49,0,90)]
const REMAINS_DAYS := 3
# Several days of food for two wolves at an adult deer; fawns yield smaller meals.
# https://wolf.org/wolf-info/basic-wolf-info/biology-and-behavior/hunting-feeding-behavior/
const FULL_MEAL_HOURS := 120.
var population: Dictionary = {}
var lineage:=preload("res://atlas/coat_lineage.gd").new()
var pups: Array[Dictionary] = []
var herd_update := 0.
const COAT=Color("#957148")
const BELLY=Color("#c6ab80")
const HOOF=Color("#38322c")
const BONE=Color("#b19b79")
const WOLF_DEN=Vector3(-37,0,85)
var quarry: Dictionary = {}
var carcass: Dictionary = {}
var chase_time := 0.
var pursuit_axis := Vector3.ZERO
var second_side := Vector3.ZERO
var lead_wolf := 0
var prey_velocity := Vector3.ZERO
var recover_time := 0.
var pack_fullness := 0.
# A returning adult can give part of its latest meal to the litter once.
# Den reserves already include the kill in the ten-day population model.
const DEN_TABLE:=WOLF_DEN+Vector3(0.,0.,-.82)
var provided_day:=-1
var sharing:=0.
var den_ready:=false
var last_hour := -1.
var history := preload("res://atlas/wildlife_history.gd").new()
var last_feeding_clock := -1
var animals:Array=[]
var birds:Array=[]
var wolves:Array=[]
var hour:=10.0
var coat_material:=StandardMaterial3D.new()
var rng:=RandomNumberGenerator.new()

func bind_avian(state: Dictionary, absolute_hour: int, site:=Vector3.ZERO, seed_id:=0) -> void:
	if avian == null:
		avian = MeadowRaptors.new()
		add_child(avian)
	avian.position=site
	avian.site_seed=seed_id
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
	provided_day=saved.get("provided_day",-1)
	sharing=0.
	den_ready=false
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
	if provided_day>=0:history.entries.pack.provided_day=provided_day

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
	for i in FIRST_HOMES.size():
		animals.append(make_deer(FIRST_HOMES[i],i==0,[1.08,.9,.64,.95,.72][i]))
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
			var bird_rig := Wader.new()
			body.add_child(bird_rig)
			var meadow=Vector3(-13,0,56) if flock==0 else Vector3(14,0,68)
			var patch=meadow+direction*(2.+.30*rank)
			birds.append({"body":body,"rig":bird_rig,
				"perch":perch+Vector3.UP*.35,"patch":patch+Vector3.UP*.31,
				"phase":rng.randf()*TAU,"offset":rng.randf_range(-.42,.42),"activity":"",
				"refuge":0.0,"quiet_time":0.0})
			bird_rig.build(birds.back().phase)
	model(self,branches.finish())
	build_wolves()

func make_deer(home: Vector3, antlers: bool, size: float) -> Dictionary:
	var body := Node3D.new()
	add_child(body)
	body.position = home
	body.rotation.y = rng.randf_range(-1.5,1.5)
	body.scale = Vector3.ONE*size
	var rig := WoodlandRig.new()
	body.add_child(rig)
	var phase := rng.randf_range(0,TAU)
	rig.build(false,antlers,phase,size<.8)
	return {"body":body,"rig":rig,"home":home,"phase":phase,"condition":1.,
		"shift":Vector3.ZERO,"shift_left":0.,"spacing":Vector3.ZERO,"warning":0.,"kin":-1,"meeting":0.,"return_after":0.,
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
	lineage.refresh(pop)
	sync_den(pop.get("range_state",{}).get("pups",0))
	# The campaign can tick for months with the district paused under the journal.
	var meal:Dictionary = history.entries.get("pack",{})
	if not meal.is_empty() and meal.prey == -1 and meal.hour > last_feeding_clock:
		pack_fullness = meal.fullness
		last_feeding_clock = meal.hour
		quarry = {}
		carcass = {}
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
				deer.erase("rig")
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
		deer.rig.set_appearance(antlers,stage=="幼年")
		if deer.get("lineage_seed")!=lineage.seed_value or deer.get("habitat")!=lineage.region:
			lineage.apply(deer.rig,id)
			deer.lineage_seed=lineage.seed_value
			deer.habitat=lineage.region
		deer.condition = float(record.get("condition",100))/100.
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

func canine(index:int, home:Vector3, size:float) -> Dictionary:
	var body := Node3D.new()
	add_child(body)
	body.position = home
	body.scale = Vector3.ONE * size
	var rig := WoodlandRig.new()
	body.add_child(rig)
	rig.build(true,false,1.72*index,index>=2)
	return {"body":body,"rig":rig,"home":home,"activity":"伏在窝边","patrolling":false}

func build_wolves()->void:
	for i in 2:
		wolves.append(canine(i,WOLF_DEN+Vector3(i*2.,-.39,i*1.15),1.))

# The den litter is bound to the campaign, separate from the two hunting adults.
func sync_den(count:int) -> void:
	while pups.size()>count:
		var pup:Dictionary = pups.pop_back()
		pup.body.queue_free()
	while pups.size()<count:
		var i := pups.size()
		var home := WOLF_DEN+Vector3(-.8+i*1.12,0.,-1.54-.47*(i%2))
		pups.append(canine(i+2,home,.42))

func delivering() -> bool:
	if pups.is_empty() or not carcass.is_empty() or not quarry.is_empty():return false
	if sharing>0.:return true
	if pack_fullness<.48 or not population.has("range_state"):return false
	var hunt:int=population.range_state.last_hunt
	return hunt>provided_day and hunt>=0 and population.day-hunt<=3

func animate_den(elapsed:float,dt:float) -> void:
	if pups.is_empty(): return
	var age := clampf((posmod(population.day,360)-40.)/210.,0.,1.)
	var gather:=delivering() and den_ready
	var feeding_count:=0
	for i in pups.size():
		var pup := pups[i]
		var body:Node3D = pup.body
		var scale_y := .39+.38*age+.022*i
		body.scale = Vector3.ONE*scale_y
		var t := elapsed*(.82+i*.057)+i*2.
		var sleep := maxf(bedding(hour,i),smoothstep(.65,.96,sin(t*.32)))
		var goal:Vector3 = pup.home+Vector3(.44*cos(t),0.,.86*sin(t*.81))
		var foot := Vector3(body.position.x,0.,body.position.z)
		var wish:=goal-foot
		var close:=false
		if gather:
			sleep=0.
			var angle:=(float(i)-.5*(pups.size()-1))*.73
			var fan:=Vector3.FORWARD.rotated(Vector3.UP,angle)
			goal=DEN_TABLE+fan*(.72*scale_y+.054)
			close=foot.distance_to(goal)<.048
			wish=DEN_TABLE-foot if close else goal-foot
		var aligned:float=pup.rig.steer(wish,dt,false,sleep)
		var step := foot.move_toward(goal,dt*(1.-sleep)*1.1*aligned)
		body.position = step - Vector3.UP*sleep*.39*scale_y
		pup.activity = "偎在窝边打盹" if sleep>.6 else "在窝口追逐嬉闹"
		var biting:=close and body.basis.x.normalized().dot(foot.direction_to(DEN_TABLE))>.93
		pup.rig.pose(elapsed,dt,step.distance_to(foot)/dt if dt>0. else 0.,sleep,float(biting),.28*(1.-sleep))
		if gather:
			var tip:Vector3=body.transform*pup.rig.muzzle_point()
			if biting and tip.distance_to(DEN_TABLE)<.21:
				feeding_count+=1
				pup.activity="低头接食"
			else:
				pup.activity="凑向归窝的成狼"
	if dt>0. and gather and feeding_count>0 and sharing<=0.:
		provided_day=population.range_state.last_hunt
		pack_fullness=maxf(0.,pack_fullness-.034*pups.size())
		sharing=5.4
		history.record("狼",0,"它回到窝口，俯身给窝里的 %d 只幼狼分食。"%pups.size())
	sharing=maxf(0.,sharing-dt)

func choose_quarry() -> Dictionary:
	var registered := population.has("range_state")
	if registered and not Population.RangeLife.ready_to_hunt(population): return {}
	var best := INF
	var nearest := {}
	var reach := 23.
	if not population.is_empty():
		# Fewer deer visiting this glade leave fewer opportunities to pick up a trail.
		var local_count := 0
		for member: Dictionary in animals:
			if member.alive and WOLF_DEN.distance_to(member.home)<=32.: local_count += 1
		reach = lerpf(9.,23.,minf(1.,local_count/12.))
	for i in animals.size():
		var deer: Dictionary = animals[i]
		if not deer.get("alive",false): continue
		if registered and not Population.RangeLife.eligible_prey(population,population.animals[i]): continue
		# The woods around the den and the open pasture at the gate are separate ranges.
		if WOLF_DEN.distance_to(deer.home)>32.: continue
		var body: Node3D = deer.body
		for wolf: Dictionary in wolves:
			var gap: float = wolf.body.position.distance_to(body.position)
			var cost := gap * body.scale.y * body.scale.y * lerpf(.59,1.,deer.condition)
			if deer.sick or deer.stage=="幼年": cost *= .55
			if gap < reach and cost < best:
				best = cost
				nearest = deer
	return nearest

func begin_pursuit() -> void:
	# Commit to one side at the start of a chase, so a sudden turn by the
	# deer cannot make the trailing wolf weave through its partner.
	var target:Vector3=quarry.body.position
	var a:Vector3=wolves[0].body.position
	var b:Vector3=wolves[1].body.position
	lead_wolf=0 if a.distance_squared_to(target)<=b.distance_squared_to(target) else 1
	pursuit_axis=target-(a+b)*.5
	pursuit_axis.y=0.
	pursuit_axis=pursuit_axis.normalized()
	second_side=pursuit_axis.cross(Vector3.UP)
	var between:Vector3=b-a if lead_wolf==0 else a-b
	if second_side.dot(between)<0.: second_side=-second_side
	prey_velocity=Vector3.ZERO

func pursuit_goal(i:int, origin:Vector3) -> Vector3:
	var target:Vector3=quarry.body.position
	target.y=0.
	var reach:=origin.distance_to(target)
	if i==lead_wolf: return target
	# Estimate a short intercept, then close the arc as the deer slows or
	# the wolves reach its shoulder. Both still have to reach the actual deer.
	var horizon:=minf(.74,reach*.085)
	var predict:=prey_velocity*horizon
	var flank:=second_side*clampf(reach*.38,1.7,4.6)
	return target+(predict+flank)*smoothstep(1.5,6.,reach)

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
		else: begin_pursuit()
	if not quarry.is_empty() and dt>0.:
		var motion:Vector3=quarry.get("velocity",Vector3.ZERO)
		prey_velocity=prey_velocity.lerp(motion.limit_length(8.1),1.-exp(-dt*7.))
	var eaters := 0
	den_ready=false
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
		var at_meal := false
		var eating_point:=Vector3.ZERO
		wolf.activity = "沿林缘巡行" if active>.3 else "伏在窝边"
		if not carcass.is_empty():
			var sign_z := 1. if i==0 else -1.
			# Opposite sides, at different points along the ribs. Offset both
			# muzzles so two heads do not seek the same point at once.
			eating_point=carcass.fallen_at+Vector3(.21*sign_z,0.,0.)
			goal=eating_point+Vector3(0.,0.,.89*sign_z)
			at_meal = Vector2(body.position.x,body.position.z).distance_to(Vector2(goal.x,goal.z))<.18
			var muzzle_direction:Vector3=body.position.direction_to(eating_point)
			feeding=at_meal and body.basis.x.normalized().dot(muzzle_direction)>.92 and wolf.rig.graze>.71
			wolf.activity = "低头分食鹿肉" if feeding else "走向猎物"
			speed = 2.6
			crouch = 0.
			if feeding: eaters += 1
		elif not quarry.is_empty():
			goal=pursuit_goal(i,body.position)
			var sprint:=smoothstep(0.,.47,chase_time+dt)
			speed=lerpf(2.7,7.4,sprint)*(1.-.19*smoothstep(5.5,8.,chase_time))
			wolf.activity="追赶鹿群" if i==lead_wolf else "从侧面包抄"
			crouch = 0.
		elif i==0 and delivering():
			goal=den
			speed=2.23
			crouch=0.
			at_meal=Vector2(body.position.x,body.position.z).distance_to(Vector2(den.x,den.z))<.058
			eating_point=DEN_TABLE
			wolf.activity="俯身喂幼狼" if at_meal else "带食归窝"
		elif pack_fullness>.55:
			goal = den
			crouch = 1. if body.position.distance_squared_to(den)<1. else 0.
			wolf.activity = "饱食歇息" if crouch>0. else "吃饱归窝"
		var old := Vector3(body.position.x,0.,body.position.z)
		goal.y = 0.
		if at_meal: goal=old
		elif dt>0.: goal=trunks.detour(old,goal,.59)
		var next := old.move_toward(goal,dt*speed)
		if dt==0. and quarry.is_empty() and carcass.is_empty():
			# A direct calendar jump can start a visit at an existing patrol or rest site.
			next = goal
		var face := goal-old
		if at_meal: face = eating_point-next
		var aligned:float=wolf.rig.steer(face,dt,not quarry.is_empty(),crouch)
		if dt>0. and not feeding: next=trunks.slide(old,old.lerp(next,aligned),.49)
		if i==0:
			var posture:float=wolf.get("crouch",crouch)
			crouch=move_toward(posture,crouch,dt*1.75) if dt>0. else crouch
			wolf.crouch=crouch
		body.position = next - Vector3.UP*.39*crouch
		wolf.patrolling = crouch < .8
		var pace := next.distance_to(old)/dt if dt>0. else 0.
		wolf.rig.pose(elapsed,dt,pace,crouch,float(at_meal and body.basis.x.dot(face.normalized())>.55),float(not quarry.is_empty()))
		if i==0 and at_meal and carcass.is_empty():
			var muzzle:Vector3=body.transform*wolf.rig.muzzle_point()
			den_ready=muzzle.distance_to(DEN_TABLE)<.245
		if dt > 0. and previous != wolf.activity:
			var prey: Dictionary = quarry if not quarry.is_empty() else carcass
			history.wolf_change(i,wolf,previous,animals.find(prey) if not prey.is_empty() else -1)
		if dt > 0. and not quarry.is_empty() and next.distance_to(quarry.body.position)<.85 and body.basis.x.normalized().dot(old.direction_to(quarry.body.position))>.7:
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
	deer.rig.pose(0.,dt,0.,0.,0.,0.,true)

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
	# Bend the route around the mature roadside willow, then turn onto the perch.
	var detour := Vector3(5.7,0,1.6) if patch.x<0. else Vector3(2.2,0,-3.9)
	body.position=perch.lerp(patch,smoothstep(0.,1.,t))+Vector3.UP*arc*4.8+arc*detour
	var tangent:Vector3 = (patch-perch)*(6.*t*(1.-t))+detour*PI*cos(PI*t)
	var yaw=atan2(-tangent.z,tangent.x) + (PI if returning else 0.)
	body.rotation.y=lerp_angle(bird.phase,yaw,span)
	body.rotation.z = .088 * span * (1. if returning else -1.) * cos(t*PI)
	bird.rig.pose(elapsed,dt,span,activity=="觅食",activity=="夜栖")
	bird.activity=activity

# Each deer beds down during the quiet middle of the day and part of the
# night. Individuals in the same herd settle several minutes apart.
static func bedding(hour_of_day: float, phase: float) -> float:
	var h := fposmod(hour_of_day + .25 * sin(phase),24.)
	var midday := smoothstep(11.5,12.25,h) * (1.-smoothstep(14.,14.75,h))
	var night := (1.-smoothstep(3.5,4.5,h)) + smoothstep(21.,22.,h)
	return maxf(midday,night)

# Neighbours react to the same snapshot, independent of array iteration order.
func reunite_families(group:Array) -> void:
	for member:Dictionary in group: member.kin=-1
	if hour<6.5 or hour>=17.5 or not quarry.is_empty(): return
	for i in animals.size():
		var calf:Dictionary=animals[i]
		if not calf.get("alive",false) or calf.get("mother",-1)<0: continue
		var dam:Dictionary=animals[calf.mother]
		if not dam.get("alive",false) or dam.kin>=0 or calf.sick or dam.sick: continue
		if dam.warning>0. or calf.warning>0.: continue
		if maxf(bedding(hour,dam.phase),bedding(hour,calf.phase))>.01: continue
		if calf.meeting<=0.:
			var gap:float=dam.body.position.distance_to(calf.body.position)
			if gap<2.6 or (calf.return_after>0. and gap<4.8): continue
			calf.meeting=minf(10.,3.3+gap*.77)
			calf.return_after=22.+calf.phase
		dam.kin=i
		calf.kin=calf.mother

func social_step(dt:float) -> void:
	herd_update -= dt
	if herd_update>0. or dt<=0.: return
	herd_update=.22
	var group := animals.filter(func(a:Dictionary): return a.get("alive",false) and a.has("body"))
	reunite_families(group)
	for member:Dictionary in group:
		var push := Vector3.ZERO
		for neighbour:Dictionary in group:
			if is_same(neighbour,member): continue
			var away:Vector3 = member.body.position-neighbour.body.position
			away.y=0.
			var d2 := away.length_squared()
			if d2>64.: continue
			if neighbour.activity in ["躲狼奔逃","转身逃开"]: member.warning=1.7
			if d2<1.9 and d2>.0001:
				push += away.normalized()*(1.38-sqrt(d2))
		member.spacing=push.limit_length(.93)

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
	target += deer.spacing
	deer.warning = maxf(0.,deer.warning-dt)
	deer.shift_left = maxf(0.,deer.shift_left-dt)
	var speed := 0.35 + walk * 0.4
	# Crop a patch, chew in place, then step again. Offsets stagger the herd.
	var chew := smoothstep(.33,.77,sin(1.49*elapsed+phase*3.17))*(1.-walk)
	speed *= 1.-chew
	var head_pitch := lerpf(-1.68, 0.09, walk)
	deer.activity = "低头啃草" if head_pitch < -0.8 else "抬头走动"
	if deer.sick: deer.activity = "垂头缓行"
	var rest := bedding(hour,phase)
	if deer.shift_left>0. and rest<=.01:
		var onward:Vector3 = body.position+deer.shift
		onward.y = 0.
		target = home+(onward-home).limit_length(3.7)
		speed = .44 if not deer.sick else .25
		head_pitch = -.96
		chew = 0.
		if not deer.sick: deer.activity = "换一丛草"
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
	deer.meeting=maxf(0.,deer.meeting-dt)
	deer.return_after=maxf(0.,deer.return_after-dt)
	if deer.kin>=0 and deer.kin<animals.size() and rest<.01 and quarry.is_empty():
		var other:Dictionary=animals[deer.kin]
		if other.get("alive",false) and other.warning<=0. and not deer.sick:
			var calf:bool=deer.mother>=0
			var partner:Vector3=other.body.position
			partner.y=0.
			var gap:=foot.distance_to(partner)
			var dam_size:float=other.body.scale.y if calf else body.scale.y
			var young_size:float=body.scale.y if calf else other.body.scale.y
			var stop:=1.19*dam_size+.99*young_size
			var near:=clampf(1.-smoothstep(stop+.02,stop+.65,gap),0.,1.)
			var reach:=clampf(.93*(1.-young_size/dam_size),.12,.47)
			direction=partner-foot
			target=partner+(foot-partner).normalized()*stop if calf else foot
			speed=clampf((gap-stop)*2.2,.23,1.93)
			head_pitch=lerpf(.08,-.06 if calf else -1.68*reach,near)
			chew=0.
			deer.activity=("贴近母鹿" if near>.89 else "小跑寻母") if calf else ("低头嗅幼鹿" if near>.89 else "回头等幼鹿")
	if deer.warning>0. and rest<.5:
		head_pitch=.13
		target=foot
		direction=Vector3.ZERO
		deer.activity="抬头警戒"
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
	speed *= lerpf(.72,1.,deer.condition)
	# Keep grazing animals on their side of the wall even on a turn.
	if home.z>50.: target.z=maxf(50.9,target.z)
	var urgent:bool=deer.activity in ["躲狼奔逃","转身逃开"]
	if dt>0. and speed>0. and foot.distance_squared_to(target)>.01:
		var detour:=trunks.detour(foot,target,1.18 if urgent else .58)
		if detour!=target:
			target=detour
			direction=target-foot
	var aligned:float=deer.rig.steer(direction,dt,urgent,rest)
	var next := foot.move_toward(target,dt*speed*aligned)
	if dt>0.:next=trunks.slide(foot,next,.53)
	deer.velocity=(next-foot)/dt if dt>0. else Vector3.ZERO
	var stride:float=deer.velocity.length()
	body.position = next - Vector3.UP*.51*body.scale.y*rest
	var feed := clampf(-head_pitch/1.68,0.,1.)*(1.-rest)*(1.-.17*chew)
	var alert := float(deer.activity in ["躲狼奔逃","转身逃开","抬头警戒"])
	deer.rig.pose(elapsed,dt,stride,rest,feed,alert)

func animate(elapsed:float, dt:float, observer:Vector3 = Vector3.INF)->void:
	animate_wolves(elapsed,dt)
	animate_den(elapsed,dt)
	social_step(dt)
	if avian != null: avian.animate(elapsed,dt,hour,history.hour,observer-avian.position)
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
