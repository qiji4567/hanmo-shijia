extends Node3D

const Fauna = preload("res://atlas/field_fauna.gd")
const Builder = preload("res://atlas/animal_mesh_builder.gd")
const WoodlandRig = preload("res://atlas/woodland_rig.gd")
const Cervids=preload("res://atlas/country_cervids.gd")
var cervid:=Cervids.SIKA
const Wader = preload("res://atlas/wader_rig.gd")
const Population = preload("res://atlas/herbivore_population.gd")
const MeadowRaptors = preload("res://atlas/meadow_raptors.gd")
var avian: MeadowRaptors
const PawShade=preload("res://atlas/paw_shade.gd")
var shade_batch:PawShade
var pasture_stones:Array[Rect2]=[]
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
var clearance:=preload("res://atlas/herd_clearance.gd").new()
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
var last_seen:=Vector3.INF
var hidden_for:=0.
const LOST_TRAIL:=1.35
var recover_time := 0.
var pack_fullness := 0.
# A returning adult can give part of its latest meal to the litter once.
# Den reserves already include the kill in the ten-day population model.
const DEN_TABLE:=WOLF_DEN+Vector3(0.,0.,-.82)
var provided_day:=-1
var sharing:=0.
var den_ready:=false
var watch:=preload("res://atlas/den_watch.gd").new()
var morsel:MeshInstance3D
var release:=Vector3.INF
var release_axes:=Basis.IDENTITY
var drop_age:=0.
var step_away:=-1.
var last_hour := -1.
var history := preload("res://atlas/wildlife_history.gd").new()
var last_feeding_clock := -1
var animals:Array=[]
var birds:Array=[]
var wolves:Array=[]
var hour:=10.0
var roost_material:=ShaderMaterial.new()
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
	step_away=-1.
	release=Vector3.INF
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

func head(has_antlers:bool,breed:=0)->ArrayMesh:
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
			var a=Vector3(.29,.55,side*.05)
			if breed==1:
				b.tube(a,a+Vector3(-.055,.32,.052*side),.022,.004,BONE)
				b.tube(a+Vector3(-.026,.13,.026*side),a+Vector3(.052,.24,.055*side),.014,.002,BONE)
				continue
			if breed==2:
				var top=a+Vector3(-.38,.59,.36*side)
				b.tube(a,top,.038,.021,BONE)
				for node in [.26,.54,.83,1.]:
					var joint:Vector3=a.lerp(top,node)
					b.tube(joint,joint+Vector3(.145,.18,.025*side),.021,.002,BONE)
				b.tube(top,top+Vector3(-.12,.13,.038*side),.019,.002,BONE)
				continue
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

func build(seed_value:int,town:="")->void:
	cervid=Cervids.settlement(town)
	rng.seed=seed_value
	coat_material.vertex_color_use_as_albedo=true
	coat_material.vertex_color_is_srgb=true
	coat_material.roughness=.93
	coat_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	for i in FIRST_HOMES.size():
		animals.append(make_deer(FIRST_HOMES[i],i==0,[1.08,.9,.64,.95,.72][i]))
	# A weathered snag at each meadow provides real supports at the overnight poses.
	var branches=preload("res://atlas/meadow_snag.gd").new()
	roost_material.shader=preload("res://atlas/meadow_snag.gdshader")
	roost_material.set_shader_parameter("bark_map",preload("res://luoyang/bark_willow_Diffuse.jpg"))
	for flock in 2:
		var trunk=Vector3(-24,0,74) if flock==0 else Vector3(32,0,84)
		var crotch=trunk+Vector3(.34,2.6,-.12)
		branches.stem(trunk,crotch)
		for rank in 6:
			var azimuth=rank*TAU/6.+.4
			var direction=Vector3(cos(azimuth),0,sin(azimuth))
			var shoulder=crotch+Vector3.UP*(rank*.13-.40)
			var limb=direction.rotated(Vector3.UP,.19*sin(rank*4.2+flock))
			var seat=branches.arm(shoulder,limb,rank)
			var forward=Vector3(-limb.z,0,limb.x)*(1. if rank%3!=1 else -1.)
			var body=Node3D.new()
			add_child(body)
			var bird_rig := Wader.new()
			body.add_child(bird_rig)
			var meadow=Vector3(-13,0,56) if flock==0 else Vector3(14,0,68)
			var patch=meadow+direction*(2.+.30*rank)
			birds.append({"body":body,"rig":bird_rig,
				"seat":seat,"perch_yaw":atan2(-forward.z,forward.x),
				"perch":seat+forward*.053+Vector3.UP*.35,"patch":patch+Vector3.UP*.31,
				"phase":rng.randf()*TAU,"offset":rng.randf_range(-.42,.42),"activity":"",
				"refuge":0.0,"quiet_time":0.0})
			bird_rig.build(birds.back().phase)
	model(self,branches.finish()).material_override=roost_material
	build_wolves()

# A deer can swing its whole lowered head outside the footprint of
# its hooves. The two tangent lines at each corner keep this boundary
# continuous when a deer skirts a projecting gate tower.
func pasture_edge(x:float,size:float)->float:
	var edge:=50.9
	var reach:=1.64*size+.11
	for stone in pasture_stones:
		var gap:=maxf(stone.position.x-x,x-stone.end.x)
		edge=maxf(edge,stone.end.y+minf(reach,1.415*reach-gap))
	return edge

func make_deer(home: Vector3, antlers: bool, size: float) -> Dictionary:
	var body := Node3D.new()
	add_child(body)
	if not pasture_stones.is_empty() and home.z<63.:
		# Leave a full feeding stride in front of the initial resting point.
		home.z=maxf(home.z,pasture_edge(home.x,1.10*Cervids.SCALE[cervid])+1.26)
	body.position = home
	body.rotation.y = rng.randf_range(-1.5,1.5)
	body.scale = Vector3.ONE*size*float(Cervids.SCALE[cervid])
	var rig := WoodlandRig.new()
	body.add_child(rig)
	var phase := rng.randf_range(0,TAU)
	rig.build(false,antlers,phase,size<.8,cervid)
	return {"body":body,"rig":rig,"home":home,"phase":phase,"condition":1.,
		"shift":Vector3.ZERO,"shift_left":0.,"spacing":Vector3.ZERO,"warning":0.,"warn_from":Vector3.INF,"flight_at":Vector3.INF,"kin":-1,"meeting":0.,"return_after":0.,"regroup":0.,"quiet":0.,"sniff":0.,
		"activity":"低头啃草","alive":true,"roll":0.,"sick":false,"stage":"","mother":-1,"escort":-1,"arrived":0.}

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
	var year:=floori(pop.day/360.)
	for i in wolves.size():lineage.dress_pack(wolves[i],i,year)
	for i in pups.size():
		lineage.dress_pack(pups[i],i+2,year)
		pups[i].rig.set_litter_age(litter_growth())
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
		deer.body.scale = Vector3.ONE*size*float(Cervids.SCALE[cervid])
		deer.rig.set_appearance(antlers,stage=="幼年")
		if deer.get("lineage_seed")!=lineage.seed_value or deer.get("habitat")!=lineage.region:
			lineage.apply(deer.rig,id)
			deer.lineage_seed=lineage.seed_value
			deer.habitat=lineage.region
		deer.condition = float(record.get("condition",100))/100.
		deer.stage = stage
		deer.sick = record.sick
		deer.mother = record.mother if stage=="幼年" else -1
		if deer.mother<0 or not record.alive:deer.escort=-1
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

func set_den_food(dt:float) -> bool:
	if not delivering():
		release=Vector3.INF
		sharing=0.
		if morsel!=null:morsel.hide()
		return false
	if morsel==null:
		var b:=Builder.new()
		# Soft ends hang below the compressed centre of the bite.
		b.loft([Vector4(-.103,.009,.001,.001),Vector4(-.090,.016,.010,.023),
			Vector4(-.074,.022,.016,.029),Vector4(-.052,.032,.021,.028),
			Vector4(-.025,.035,.019,.027),Vector4(.015,.035,.018,.026),
			Vector4(.052,.033,.022,.032),Vector4(.076,.030,.030,.039),
			Vector4(.092,.025,.023,.027),Vector4(.105,.012,.001,.001)],
			Color("#844334"),Color("#4d281f"),18)
		morsel=model(self,b.finish())
		var surface:=ShaderMaterial.new()
		surface.shader=preload("res://atlas/den_food.gdshader")
		morsel.material_override=surface
	morsel.show()
	var parent:Dictionary=wolves[0]
	if not release.is_finite():
		morsel.transform=parent.body.transform*parent.rig.food_grip()
		if den_ready and dt>0.:
			release=morsel.position
			release_axes=morsel.basis.orthonormalized()
			drop_age=0.
	else:
		drop_age+=dt
		var u:=clampf(drop_age/sqrt(maxf(.002,2.*release.y/9.81)),0.,1.)
		# Remove pitch and roll during the fall without snapping the yaw.
		var span:=Vector3(release_axes.x.x,0.,release_axes.x.z).normalized()
		var landed:=Basis(span,Vector3.UP,span.cross(Vector3.UP))
		morsel.basis=release_axes.slerp(landed,smoothstep(0.,1.,u))
		morsel.position=release.lerp(DEN_TABLE,u)
		morsel.position.y=release.y*(1.-u*u)
	var remaining:=sharing/5.4 if sharing>0. else 1.
	morsel.scale=Vector3.ONE*maxf(.03,pow(remaining,.55))
	return release.is_finite()

# Keep the same support fraction for spine, paws and motion. A calendar
# jump has no previous pose, while a live animal needs time to stand up.
static func settle(member:Dictionary, target:float, dt:float, rate:float) -> float:
	var rest:float=member.get("crouch",target)
	rest=move_toward(rest,target,rate*dt) if dt>0. else target
	member.crouch=rest
	return rest

func litter_growth()->float:
	return clampf((posmod(population.day,360)-40.)/210.,0.,1.)

# Last mouths to reach the strip finish chewing in place. Others can
# start backing out while the circle is still tight. Use the pup's
# stable identity for timing, without advancing the simulation RNG.
func finish_bites()->void:
	step_away=0.
	for i in pups.size():
		var pup:=pups[i]
		if not pup.get("fed_here",false):continue
		var key:=hash([population.get("seed_value",0),provided_day,i,"退步"])
		var pause:=float(key&255)/255.
		var last:bool=pup.activity=="低头接食"
		var near:=1.-smoothstep(.01,.115,(pup.body.transform*pup.rig.pup_lip()).distance_to(DEN_TABLE))
		pup.swallow=.085*float(last)+.059*near+.041*pause
		pup.back_span=.46+.13*float((key>>8)&255)/255.
		pup.look_time=.26+.26*float((key>>16)&255)/255.

func animate_den(elapsed:float,dt:float) -> void:
	var danger:=watch.remaining>0.
	var gather:=set_den_food(dt)
	if gather or danger or dt<=0.:
		step_away=-1.
	elif step_away>=0.:
		step_away+=dt
		if step_away>2.:step_away=-1.
	if danger:watch.age+=dt
	if pups.is_empty(): return
	var age:=litter_growth()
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
		# Keep the two inner lanes clear until the outer pair can fall in
		# behind. A four-pup litter should not funnel back shoulder to shoulder.
		if danger:
			pup.rejoin=.55*floorf(absf(i-.5*(pups.size()-1)))
		elif pup.get("rejoin",0.)>0.:
			pup.rejoin=maxf(0.,pup.rejoin-dt)
		var alert:bool=(watch.age>=watch.delay(i,pups.size()) if danger else pup.get("rejoin",0.)>0.)
		var pace:=1.1
		var reaction:=""
		# A close circle leaves no room to pivot. Back down each pup's
		# approach lane before turning the head and shoulders towards home.
		var withdraw:bool=step_away>=0. and not alert and pup.get("fed_here",false)
		var since_bite:float=step_away-pup.swallow if withdraw else 0.
		if withdraw and since_bite>=pup.back_span+pup.look_time:
			# Wait for a littermate occupying the first body length of
			# the play route. Once released, never pull that pup back.
			withdraw=false
			var ahead:=foot.direction_to(goal)
			for j in pups.size():
				if i==j:continue
				var other:Vector3=pups[j].body.position-foot
				var depth:=other.dot(ahead)
				if depth>0. and depth<2.25*scale_y and absf(other.cross(ahead).y)<1.04*scale_y:
					withdraw=true
					break
			pup.fed_here=withdraw
		var chewing:=withdraw and since_bite<0.
		var reverse:bool=withdraw and not chewing and since_bite<pup.back_span
		pup.rig.backing=reverse
		if withdraw:
			sleep=0.
			if chewing:
				goal=foot
				wish=DEN_TABLE-foot
			elif reverse:
				var ray:=DEN_TABLE.direction_to(foot)
				goal=DEN_TABLE+ray*maxf(foot.distance_to(DEN_TABLE),1.68*scale_y+.008)
				wish=-ray
				# Integrate a smooth exit over this frame, including the
				# fraction just after the final swallow at low frame rates.
				var u:=clampf(since_bite/pup.back_span,0.,1.)
				var prior:=clampf((since_bite-dt)/pup.back_span,0.,1.)
				var travel:=1.-pow(1.-u,1.64)
				var past:=1.-pow(1.-prior,1.64)
				pace=scale_y*.89*(travel-past)/dt
			else:
				goal=foot
		elif alert:
			sleep=0.
			var hide:=watch.refuge(WOLF_DEN,i,pups.size(),scale_y)
			if watch.age<watch.delay(i,pups.size())+.36:
				reaction="竖耳听动静"
				goal=foot
				wish=watch.bearing
			elif foot.distance_squared_to(hide)>.025:
				reaction="退回窝后"
				goal=trunks.detour(foot,hide,.33*scale_y)
				wish=goal-foot
				pace=2.55
			else:
				reaction="躲在窝后张望"
				goal=foot
				wish=watch.bearing
		elif gather and not danger:
			sleep=0.
			var angle:=(.5*(pups.size()-1)-float(i))*(2.48 if pups.size()==2 else (1.56 if pups.size()==3 else 1.18))
			var fan:=Vector3.FORWARD.rotated(Vector3.UP,angle)
			goal=DEN_TABLE+fan*(.819*scale_y+.002+.030*morsel.scale.x)
			close=foot.distance_to(goal)<.048
			wish=DEN_TABLE-foot if close else goal-foot
		var passing:=alert or (not close and gather)
		if passing and goal!=foot:
			goal=watch.avoid(foot,goal,wolves,i,pups.size(),scale_y)
			wish=goal-foot
		sleep=settle(pup,sleep,dt,1.92+.11*i)
		var aligned:float=pup.rig.steer(wish,dt,alert,sleep)
		var step := foot.move_toward(goal,dt*(1.-smoothstep(0.,.49,sleep))*pace*aligned)
		if passing:
			step=watch.separate(foot,step,wolves,scale_y)
			step=trunks.slide(foot,step,.33*scale_y)
		if reverse:step=trunks.slide(foot,step,.33*scale_y)
		body.position = step - Vector3.UP*sleep*.39*scale_y
		pup.activity = "偎在窝边打盹" if sleep>.6 else "在窝口追逐嬉闹"
		var biting:=close and body.basis.x.normalized().dot(foot.direction_to(DEN_TABLE))>.93
		if alert:pup.activity=reaction
		if withdraw:
			pup.activity="吃完后退" if reverse else "回头望向窝口"
			if chewing:pup.activity="咽下最后一口"
		# Neighbours alternate dipping and swallowing. Opposite pairs in a
		# large litter can share the strip without all lowering at once.
		var food_height:float=.041*morsel.scale.x if gather else 0.
		var lower:=float(biting)
		if biting:
			var cycle:=sin(3.18*drop_age+PI*(i%2)+.14*floorf(i*.5))
			var start:=-.86 if pups.size()==1 else -.15
			lower=lerpf(.77,1.,smoothstep(start,start+.49,cycle))
		if chewing:lower=.81
		elif reverse:lower=.79*(1.-smoothstep(.09,pup.back_span,since_bite))
		if gather:pup.fed_here=close
		else:pup.erase("last_bite")
		var target:=food_height/scale_y if gather or pup.rig.graze>.0 else -1.
		pup.rig.pose(elapsed,dt,step.distance_to(foot)/dt if dt>0. else 0.,sleep,lower,1. if alert else .28*(1.-sleep),false,Callable(),0.,target)
		if gather and not danger and not alert:
			var lip:Vector3=body.transform*pup.rig.pup_lip()
			var delta:=lip-morsel.position
			var reach:=.048*scale_y+.022+.041*morsel.scale.x
			if biting and absf(delta.y-food_height)<.026 and Vector2(delta.x,delta.z).length()<reach:
				feeding_count+=1
				pup.last_bite=drop_age
				pup.activity="低头接食"
			elif biting and pup.has("last_bite") and drop_age-pup.last_bite<1.2:
				pup.activity="抬头咀嚼"
			else:
				pup.activity="凑向归窝的成狼"
	if dt>0. and gather and feeding_count>0 and sharing<=0.:
		provided_day=population.range_state.last_hunt
		pack_fullness=maxf(0.,pack_fullness-.034*pups.size())
		sharing=5.4
		history.record("狼",0,"它回到窝口，俯身给窝里的 %d 只幼狼分食。"%pups.size())
	if not danger and feeding_count>0:
		sharing=maxf(0.,sharing-dt)
		if sharing==0. and dt>0.:finish_bites()

# Short-lived exertion measures actual ground covered at speed. It never
# debits the herd's long-term food supply or changes saved body condition.
static func exert(member:Dictionary,dt:float,pace:float,capacity:float,sprinting:bool) -> float:
	var load:float=member.get("exertion",0.)
	if dt<=0.:
		load=0.
	elif sprinting and pace>1.:
		load=minf(1.,load+dt*pace/capacity)
	else:
		load=maxf(0.,load-dt*(.062 if pace>1. else .12))
	member.exertion=load
	return load

# Registered deer have an age class. Only use relative body size for
# initial placement before the campaign register has been attached.
static func is_young(deer:Dictionary) -> bool:
	if not deer.stage.is_empty(): return deer.stage=="幼年"
	return deer.body.scale.y<.8*Cervids.SCALE[deer.rig.cervid]

static func endurance(deer:Dictionary) -> float:
	var metres:=78.
	if is_young(deer): metres=27.
	elif deer.stage=="老年": metres=48.
	elif deer.stage=="亚成体": metres=62.
	if deer.sick: metres*=.57
	return metres*lerpf(.5,1.,deer.condition)*float(Cervids.STAMINA[deer.rig.cervid])

# Only the visible opening move uses current positions. The daily
# population model operates without individual trees or live poses.
func trail_visible(eye:Vector3,body:Node3D)->bool:
	var ray:=body.position-eye
	ray.y=0.
	if ray.length_squared()<3.2*3.2:return true
	var broadside:=absf(body.basis.z.normalized().dot(ray.normalized()))
	return not trunks.screened(eye,body.position,body.scale.y*(.16+.29*broadside))

func family_screen(eye:Vector3,deer:Dictionary)->float:
	var id:int=deer.get("mother",-1)
	if id<0 or id>=animals.size():return 0.
	# A companion is only a physical obstacle, not a second mother.
	# Keep the orphan's calendar risk and use each wolf's own approach.
	var orphan:bool=not animals[id].get("alive",false)
	if orphan:
		id=deer.get("escort",-1)
		if id<0 or id>=animals.size():return 0.
	var dam:Dictionary=animals[id]
	if not dam.get("alive",false) or not dam.has("body"):return 0.
	if orphan and (dam.sick or dam.stage!="成年" or dam.condition<.55):return 0.
	var calf:Vector3=deer.body.position
	var offset:Vector3=calf-dam.body.position
	offset.y=0.
	var path:=calf-eye
	path.y=0.
	var gap:=path.length()
	if gap<.1 or offset.length_squared()>9.:return 0.
	var along:=offset.dot(path/gap)
	if along<=0. or along>=gap:return 0.
	var across:float=(offset-path*(along/gap)).length()/dam.body.scale.y
	var shelter:float=(1.-smoothstep(.34,1.27,across))*(1.-smoothstep(1.48,3.,along))
	var strength:=.56 if orphan else (.48 if dam.sick else 1.)
	return shelter*smoothstep(.12,.61,along)*strength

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
			if gap>=reach or not trail_visible(wolf.body.position,body):continue
			var cost := gap * body.scale.y * body.scale.y * lerpf(.59,1.,deer.condition)
			if registered:
				var weight:=Population.RangeLife.prey_weight(population,population.animals[i])
				cost/=sqrt(float(weight))
			elif deer.sick or deer.stage=="幼年":
				cost*=.55
			cost*=1.-.30*float(deer.get("exertion",0.))
			cost*=1.+1.15*family_screen(wolf.body.position,deer)
			if cost < best:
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
	last_seen=target
	hidden_for=0.

func follow_trail(dt:float)->void:
	var body:Node3D=quarry.body
	for wolf:Dictionary in wolves:
		if trail_visible(wolf.body.position,body):
			last_seen=body.position
			hidden_for=0.
			var motion:Vector3=quarry.get("velocity",Vector3.ZERO)
			prey_velocity=prey_velocity.lerp(motion.limit_length(8.1),1.-exp(-dt*7.))
			return
	hidden_for+=dt

func trail_point()->Vector3:
	if hidden_for<=0. or not last_seen.is_finite():return quarry.body.position
	# Dead reckoning saturates quickly. A hidden turn cannot steer the wolves.
	return last_seen+prey_velocity*(.39*(1.-exp(-hidden_for/.39)))

func pursuit_goal(i:int, origin:Vector3) -> Vector3:
	var target:=trail_point()
	target.y=0.
	var reach:=origin.distance_to(target)
	if i==lead_wolf: return target
	# Estimate a short intercept, then close the arc as the deer slows or
	# the wolves reach its shoulder. Both still have to reach the actual deer.
	var horizon:=minf(.74,reach*.085)
	var predict:=prey_velocity*horizon*exp(-hidden_for*4.)
	var flank:=second_side*clampf(reach*.38,1.7,4.6)
	return target+(predict+flank)*smoothstep(1.5,6.,reach)

# Capsule in the live deer's frame, fitted from its hip and chest rings.
# The lip centre is just below the nose. Account for the taller vertical
# cross-section, and taper the lateral radius for roe and juveniles.
static func bite_gap(wolf:Dictionary,deer:Dictionary,offset:=Vector3.ZERO)->float:
	var hunter:Node3D=wolf.body
	var prey:Node3D=deer.body
	var lip:Vector3=hunter.transform*(wolf.rig.muzzle_point()-Vector3(.027,.044,0.))
	var at:=prey.transform.affine_inverse()*(lip+offset)
	var nearest:=Geometry3D.get_closest_point_to_segment(at,Vector3(-.49,.923,0.),Vector3(.25,.864,0.))
	var delta:=at-nearest
	delta.y*=.76
	var radius:=lerpf(.186,.202,smoothstep(-.49,.23,nearest.x))
	if deer.rig.cervid==Cervids.ROE:radius*=.91
	if deer.rig.cervid==Cervids.RED:radius*=1.07
	if deer.rig.last_style==2:radius*=.91
	return (delta.length()-radius)*prey.scale.y-.057*hunter.scale.y

# Reference two sections of the actual deer skin, in the tilted body's
# local frame. The negative lateral side faces up when the animal falls.
func meal_point(i:int) -> Vector3:
	var rig:WoodlandRig=carcass.rig
	var chest:=i==0
	var radius:=.202 if chest else .17
	if rig.cervid==Cervids.ROE:radius*=.91
	if rig.cervid==Cervids.RED:radius*=1.11 if chest else 1.06
	if rig.last_style==2:radius*=.91
	var spot:=Vector3(.166,.878,-radius) if chest else Vector3(-.29,.850,-radius)
	return carcass.body.transform*spot

func _meal_options(i:int,point:Vector3,side:Vector3) -> Array[Vector3]:
	var drop:=.747-point.y-.025
	var reach:=.31+sqrt(maxf(.12,.72*.72-drop*drop))
	point.y=0.
	var options:Array[Vector3]=[]
	# Sample the reach circle, favouring the original flank first and
	# rotating away from the other wolf's shoulders on equal angles.
	for j in 19:
		var turn:=ceilf(.5*j)*PI/18.*(1. if j%2==1 else -1.)
		var forward:Vector3=carcass.body.basis.x.normalized()
		var dir:=side*cos(turn)+forward*sin(turn)*(1. if i==0 else -1.)
		var at:=point+dir*reach
		if trunks.table_clear(point,at):options.append(at)
		if j==0 and not options.is_empty():break
	return options

func meal_station(i:int,point:Vector3) -> Vector3:
	var axis:Vector3=carcass.body.basis.x.normalized()
	var side:=axis.cross(Vector3.UP)
	if not carcass.has("meal_side"):
		var gap:Vector3=wolves[0].body.position-wolves[1].body.position
		carcass.meal_side=1. if gap.dot(side)>=0. else -1.
		carcass.erase("stations")
	if not carcass.has("stations"):
		# Resolve the pair together once. Do not move a feeding wolf when
		# the other takes a detour. These choices are local to this visit.
		var stations:=[Vector3.INF,Vector3.INF]
		for sign_side:float in [carcass.meal_side,-carcass.meal_side]:
			var front:=_meal_options(0,point if i==0 else meal_point(0),side*sign_side)
			var rear:=_meal_options(1,point if i==1 else meal_point(1),-side*sign_side)
			for a in front:
				for b in rear:
					if a.distance_squared_to(b)<.95*.95:continue
					carcass.stations=[a,b]
					return carcass.stations[i]
			if not stations[0].is_finite() and not stations[1].is_finite():
				if not front.is_empty():stations[0]=front[0]
				elif not rear.is_empty():stations[1]=rear[0]
		carcass.stations=stations
	return carcass.stations[i]

func pack_brief() -> String:
	var activity:String=wolves[0].activity
	if not carcass.is_empty():
		var eating:=0
		for wolf in wolves:
			if wolf.activity=="低头分食鹿肉":eating+=1
		activity=["走向猎物","一狼进食","双狼分食鹿肉"][eating]
		activity+=" · "+str(carcass.stage)+Cervids.LABEL[cervid]
	return "%s　饱腹 %d%%" % [activity,roundi(pack_fullness*100.)]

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
		if dt>0.:follow_trail(dt)
		if not night or hidden_for>=LOST_TRAIL or chase_time > 8. or WOLF_DEN.distance_to(quarry.body.position)>65.:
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
		var at_meal := false
		var eating_point:=Vector3.ZERO
		var guard:=i==1 and watch.remaining>0. and carcass.is_empty() and quarry.is_empty() and body.position.distance_squared_to(WOLF_DEN)<36.
		wolf.activity = "沿林缘巡行" if active>.3 else "伏在窝边"
		if not carcass.is_empty():
			wolf.activity = "走向猎物"
			speed = 2.6
			crouch = 0.
			if carcass.roll>=1.42:
				eating_point=meal_point(i)
				goal=meal_station(i,eating_point)
				if goal.is_finite():
					var remaining:=Vector3(body.position.x,0.,body.position.z).distance_to(goal)
					at_meal=remaining<.042
					# Shorten the last strides before the forepaws take
					# the load of turning towards the exposed flank.
					speed=minf(speed,.12+4.1*remaining)
				else:
					goal=body.position
					wolf.activity="在林边等候"
			else:
				goal=body.position
		elif not quarry.is_empty():
			goal=pursuit_goal(i,body.position)
			var sprint:=smoothstep(0.,.47,chase_time+dt)
			speed=lerpf(2.7,7.4,sprint)*(1.-.19*smoothstep(.63,1.,wolf.get("exertion",0.)))
			wolf.activity="追赶鹿群" if i==lead_wolf else "从侧面包抄"
			if hidden_for>.24:
				wolf.activity="循迹搜寻"
				speed*=1.-.55*smoothstep(.24,LOST_TRAIL,hidden_for)
			crouch = 0.
		elif guard:
			goal=watch.post(WOLF_DEN)
			speed=2.36
			crouch=0.
			wolf.activity="守在窝前"
		elif i==0 and delivering():
			goal=den
			speed=2.23
			crouch=0.
			at_meal=Vector2(body.position.x,body.position.z).distance_to(Vector2(den.x,den.z))<.058
			eating_point=DEN_TABLE
			wolf.activity="俯身喂幼狼" if at_meal else "带食归窝"
		elif pack_fullness>.55:
			goal = den
			crouch = 1. if Vector2(body.position.x-den.x,body.position.z-den.z).length_squared()<.056 else 0.
			wolf.activity = "饱食歇息" if crouch>0. else "吃饱归窝"
		var old := Vector3(body.position.x,0.,body.position.z)
		goal.y = 0.
		if at_meal: goal=old
		elif dt>0.: goal=trunks.detour(old,goal,.59)
		var next := old.move_toward(goal,dt*speed)
		if dt==0. and not guard and quarry.is_empty() and carcass.is_empty():
			# A direct calendar jump can start a visit at an existing patrol or rest site.
			next = goal
		var face := goal-old
		if at_meal: face = eating_point-next
		if guard and next.distance_squared_to(watch.post(WOLF_DEN))<.06:face=watch.bearing
		face.y=0.
		# When returning from a kill, finish the approach before folding the paws.
		if dt>0. and crouch>.69 and old.distance_to(goal)>.26 and active<.01:
			crouch=0.
		crouch=settle(wolf,crouch,dt,3.65 if not quarry.is_empty() else 1.75+.16*i)
		var aligned:float=wolf.rig.steer(face,dt,guard or not quarry.is_empty(),crouch)
		aligned*=1.-smoothstep(.04,.57,crouch)
		if dt>0. and not at_meal: next=trunks.slide(old,old.lerp(next,aligned),.49)
		body.position = next - Vector3.UP*.39*crouch
		wolf.patrolling = crouch < .8
		var pace := next.distance_to(old)/dt if dt>0. else 0.
		var dip:=float(at_meal and body.basis.x.dot(face.normalized())>.55)
		if i==0 and release.is_finite() and carcass.is_empty():
			# Withdraw the muzzle as the grip opens. Continuing down through
			# the first tenth of a second puts the nose inside the falling food.
			dip*=.77-.14*smoothstep(.2,.97,drop_age)
		var load:=exert(wolf,dt,pace,56.,not quarry.is_empty())
		var eating:=at_meal and not carcass.is_empty()
		var target_y:=eating_point.y if eating else -1.
		var grip:=-1.
		if i==0 and delivering():grip=drop_age+dt if release.is_finite() else 0.
		var focus:=0.
		if not quarry.is_empty() and hidden_for<=0.:
			focus=1.-smoothstep(1.6,3.55,next.distance_to(quarry.body.position))
			wolf.rig.pursuit_height=(quarry.body.position.y+.90*quarry.body.scale.y-body.position.y)/body.scale.y
		# A flanker runs towards an intercept, but its ears and eyes follow
		# the moving deer. At the den the guard tracks the visitor instead.
		var bearing:Vector3=watch.bearing if guard else Vector3.ZERO
		if not quarry.is_empty():bearing=trail_point()-body.position
		wolf.rig.listen(bearing,dt)
		wolf.rig.pursuit_focus=focus if focus>0. else move_toward(wolf.rig.pursuit_focus,0.,5.*dt)
		wolf.rig.pose(elapsed,dt,pace,crouch,dip,float(guard or not quarry.is_empty()),false,Callable(),load,target_y,grip)
		if eating:
			var nose:Vector3=body.transform*wolf.rig.muzzle_point()
			if wolf.rig.graze>.88 and nose.distance_to(eating_point)<.112:
				wolf.activity="低头分食鹿肉"
				eaters+=1
		if i==0 and at_meal and carcass.is_empty():
			var muzzle:Vector3=body.transform*wolf.rig.muzzle_point()
			den_ready=muzzle.distance_to(DEN_TABLE)<.245
		if dt > 0. and previous != wolf.activity:
			var prey: Dictionary = quarry if not quarry.is_empty() else carcass
			history.wolf_change(i,wolf,previous,animals.find(prey) if not prey.is_empty() else -1)
		if dt<=0. or quarry.is_empty() or next.distance_squared_to(quarry.body.position)>5.76:continue
		if body.basis.x.normalized().dot(old.direction_to(quarry.body.position))<=.7:continue
		if bite_gap(wolf,quarry)<=0.:
			# At low update rates one step can bury the whole snout.
			# Search this unobstructed stride for the first touching pose.
			var retreat:=old-next
			if bite_gap(wolf,quarry,retreat)>0.:
				var touching:=0.
				var clear:=1.
				for iteration in 8:
					var t:=(touching+clear)*.5
					if bite_gap(wolf,quarry,retreat*t)>0.:clear=t
					else:touching=t
				body.position+=retreat*touching
			for runner in wolves:runner.rig.brake_stride()
			carcass = quarry
			quarry = {}
			carcass.alive = false
			carcass.activity = "已倒地"
			carcass.fallen_at = carcass.body.position
			var fallen_id := animals.find(carcass)
			carcass.meat_left=1. if population.is_empty() else Population.deer_meal(population,population.animals[fallen_id],cervid)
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
	var rig:WoodlandRig=deer.rig
	if deer.roll>=1.43 and dt>0. and not deer.has("fall_pose"):return
	var progress:=1.
	if deer.roll<1.43:
		if not deer.has("fall_pose"):
			var stride:Array[Transform3D]=[]
			for bone in rig.get_bone_count():stride.append(rig.get_bone_pose(bone))
			deer.fall_pose=stride
			deer.fall_time=0.
		deer.fall_time+=dt
		progress=clampf(deer.fall_time/.54,0.,1.)
		deer.roll=1.43*smoothstep(.0,1.,progress)
	var tilt:=sin(float(deer.roll))
	var side:=Vector3.BACK.rotated(Vector3.UP,body.rotation.y)
	# Transfer weight to the near shoulder before the feet swing clear.
	var brace:=.17*sin(PI*progress)*sin(PI*progress)
	body.position=deer.fallen_at+(Vector3.UP*.17*tilt-side*(.86*tilt-brace))*body.scale.y
	body.rotation.x=deer.roll
	rig.pose(0.,dt,0.,0.,0.,0.,true)
	if progress<1.:
		rig.settle_fall(deer.fall_pose,progress)
	else:
		deer.erase("fall_pose")
		deer.erase("fall_time")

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
	body.rotation.y=lerp_angle(bird.perch_yaw if t<.5 else bird.phase,yaw,smoothstep(0.,.56,arc))
	body.rotation.z = .088 * span * (1. if returning else -1.) * cos(t*PI)
	bird.rig.pose(elapsed,dt,span,activity=="觅食",activity=="夜栖",arc,lerpf(.327,.31,t),Callable(),1.-smoothstep(.0,.038,t))
	bird.activity=activity

# Each deer beds down during the quiet middle of the day and part of the
# night. Individuals in the same herd settle several minutes apart.
# Braking finishes before the lower legs tuck under the chest. The same
# support window applies in reverse when the animal gets back up.
static func knee_load(rest:float)->float:
	return smoothstep(.025,.32,rest)

static func bedding(hour_of_day: float, phase: float) -> float:
	var h := fposmod(hour_of_day + .25 * sin(phase),24.)
	var midday := smoothstep(11.5,12.25,h) * (1.-smoothstep(14.,14.75,h))
	var night := (1.-smoothstep(3.5,4.5,h)) + smoothstep(21.,22.,h)
	return maxf(midday,night)

# Neighbours react to the same snapshot, independent of array iteration order.
func reunite_families(group:Array) -> void:
	for member:Dictionary in group:member.kin=-1
	if not quarry.is_empty():return
	var daytime:=hour>=6.5 and hour<17.5
	for i in animals.size():
		var calf:Dictionary=animals[i]
		if not calf.get("alive",false) or calf.get("mother",-1)<0:continue
		var dam:Dictionary=animals[calf.mother]
		if not dam.get("alive",false):
			calf.regroup=0.
			calf.meeting=0.
			continue
		if dam.kin>=0 or calf.sick or dam.sick:continue
		if dam.warning>0. or calf.warning>0.:continue
		if maxf(bedding(hour,dam.phase),bedding(hour,calf.phase))>.01:continue
		# A real flight leaves a short search window past the end of
		# daytime grazing. Both must have stopped scanning for danger.
		var searching:bool=calf.regroup>0.
		if searching:
			if minf(dam.quiet,calf.quiet)<.58:continue
		elif not daytime:continue
		if calf.meeting<=0.:
			var gap:float=dam.body.position.distance_to(calf.body.position)
			if searching:
				if gap>16.:continue
				calf.meeting=minf(14.,5.2+gap*.78)
				calf.regroup=calf.meeting
			else:
				if gap<2.6 or (calf.return_after>0. and gap<4.8):continue
				calf.meeting=minf(10.,3.3+gap*.77)
			calf.return_after=22.+calf.phase
		dam.kin=i
		calf.kin=calf.mother

# A lost calf can follow a visible adult. This is a local movement cue,
# never a change of dam in the population register.
func follow_herd(group:Array)->void:
	var occupied:={}
	var lost:Array[Dictionary]=[]
	for deer:Dictionary in group:
		if deer.mother<0:continue
		if animals[deer.mother].get("alive",false):
			occupied[deer.mother]=true
			deer.escort=-1
		else:lost.append(deer)
	for calf in lost:
		var former:int=calf.escort
		calf.escort=-1
		if calf.sick:continue
		var best:=INF
		for i in animals.size():
			var adult:Dictionary=animals[i]
			if occupied.has(i) or not adult.get("alive",false) or adult.stage!="成年":continue
			if adult.sick or adult.condition<.55:continue
			var gap:float=adult.body.position.distance_to(calf.body.position)
			if i==former and gap<15.:
				calf.escort=i
				break
			if not quarry.is_empty() or calf.warning>0. or adult.warning>0. or gap>12.:continue
			if adult.activity in ["躲狼奔逃","转身逃开","抬头警戒"]:continue
			var cost:=gap
			if not population.is_empty() and population.animals[i].sex=="M":cost+=2.
			if cost<best and not trunks.screened(calf.body.position,adult.body.position,.18*adult.body.scale.y):
				best=cost
				calf.escort=i
		if calf.escort!=former:calf.arrived=0.
		if calf.escort>=0:occupied[calf.escort]=true

func social_step(dt:float) -> void:
	herd_update -= dt
	if herd_update>0. or dt<=0.: return
	herd_update=.22
	var group := animals.filter(func(a:Dictionary): return a.get("alive",false) and a.has("body"))
	reunite_families(group)
	follow_herd(group)
	for member:Dictionary in group:
		var push := Vector3.ZERO
		var closest:=INF
		var witness:=Vector3.INF
		for neighbour:Dictionary in group:
			if is_same(neighbour,member): continue
			var away:Vector3 = member.body.position-neighbour.body.position
			away.y=0.
			var d2 := away.length_squared()
			# Keep the last place a fleeing herd mate was heard. Merely
			# looking up cannot relay a second warning or reveal the hunter.
			var point:Vector3=neighbour.flight_at
			if not point.is_finite() and neighbour.activity in ["躲狼奔逃","转身逃开"]:
				point=neighbour.body.position
			if point.is_finite():
				var delta:Vector3=point-member.body.position
				var heard:=delta.x*delta.x+delta.z*delta.z
				if heard>.0001 and heard<=64. and (heard<closest or (heard==closest and point<witness)):
					closest=heard
					witness=point
			if d2<1.9 and d2>.0001:
				push += away.normalized()*(1.38-sqrt(d2))
		if witness.is_finite():
			member.warn_from=witness
			member.warning=1.7
		member.spacing=push.limit_length(.93)
	# A short dash can end before the 0.22 s social sample. Consume the
	# onset only after every listener has seen the same snapshot.
	for member:Dictionary in group:member.flight_at=Vector3.INF

func animate_deer(deer:Dictionary, elapsed:float, dt:float, observer:Vector3, index:=-1)->void:
	if not deer.alive:
		pose_fallen_deer(deer,dt)
		return
	var body:Node3D = deer.body
	var home:Vector3 = deer.home
	var phase:float = deer.phase
	var guide:int=deer.mother
	var company:=Vector3.INF
	if deer.mother >= 0:
		var mother: Dictionary = animals[deer.mother]
		if mother.get("alive",false):
			var p: Vector3 = mother.body.position
			home = Vector3(p.x,0.,p.z)+Vector3(cos(phase),0.,sin(phase))*1.8
		elif deer.escort>=0 and animals[deer.escort].get("alive",false):
			guide=deer.escort
			company=animals[guide].body.position
			company.y=0.
			home=company+Vector3(cos(phase),0.,sin(phase))*2.1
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
	var partner_cue:=Vector3.ZERO
	var reverse:=false
	deer.meeting=maxf(0.,deer.meeting-dt)
	deer.regroup=maxf(0.,deer.regroup-dt)
	deer.return_after=maxf(0.,deer.return_after-dt)
	if company.is_finite() and rest<.01 and quarry.is_empty() and not deer.sick:
		var gap:=foot.distance_to(company)
		var toward:=company-foot
		var follow:=smoothstep(1.85,3.75,gap)
		target=company+(target-company).limit_length(2.4)
		if gap>(2.85 if deer.arrived>0. else 2.35):
			deer.arrived=0.
			target=company-toward.normalized()*1.95+deer.spacing*.32
			partner_cue=toward
			speed=lerpf(.48,1.95,follow)
			head_pitch=lerpf(-.81,.08,follow)
			chew=0.
			deer.activity="小跑跟群"
		elif deer.arrived<3.65 and deer.shift_left<=0.:
			deer.arrived+=dt
			target=foot
			partner_cue=toward
			var nibble:=smoothstep(.56,1.28,deer.arrived)
			head_pitch=lerpf(.11,-1.68,nibble)
			chew=nibble*(.5+.5*sin(4.6*elapsed+phase))
			deer.activity="随群觅食" if nibble>.6 else "驻足听群"
		elif head_pitch<-.8:deer.activity="随群觅食"
		direction=target-foot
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
			var near:=1.-smoothstep(.02,.65,absf(gap-stop))
			var reach:=clampf(.93*(1.-young_size/dam_size),.12,.47)
			direction=partner-foot
			target=partner+(foot-partner).normalized()*stop if calf else foot
			partner_cue=direction
			speed=clampf((gap-stop)*2.2,.23,1.93)
			# When the pair halted shoulder to shoulder, open space for
			# the muzzles with short backward steps before lowering the neck.
			if gap<stop-.006:
				reverse=true
				target=foot-direction.normalized()*(stop-gap)*.55
				speed=minf(.64,.16+1.6*(stop-gap))
			head_pitch=lerpf(.08,-.06 if calf else -1.68*reach,near)
			chew=0.
			deer.activity=("贴近母鹿" if near>.89 else "小跑寻母") if calf else ("低头嗅幼鹿" if near>.89 else "回头等幼鹿")
	if deer.warning>0. and rest<.5:
		head_pitch=.13
		target=foot
		direction=Vector3.ZERO
		deer.activity="抬头警戒"
	var direct:bool=distance < (25. if wolf_nearby else 3.+Cervids.ALERT[cervid])
	if direct:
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
			speed = 4.65 if is_young(deer) else Cervids.SPRINT[cervid]
			deer.activity = "躲狼奔逃"
		elif not wolf_nearby and distance < Cervids.ALERT[cervid]-3.:
			# Keep the flight within the meadow on the safe side of the town wall.
			target = home + (foot + away * (Cervids.ALERT[cervid]-2.-distance) - home).limit_length(7.0)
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
	if deer.activity=="躲狼奔逃":
		speed*=1.-.29*smoothstep(.48,1.,deer.get("exertion",0.))
	# Keep grazing animals on their side of the wall even on a turn.
	if home.z>50. and target.z<63.:
		var border:=pasture_edge(target.x,body.scale.y)
		if target.z<border:
			target.z=border
			if direction.length_squared()>.0001:direction=target-foot
	var urgent:bool=deer.activity in ["躲狼奔逃","转身逃开"]
	if dt>0.:
		deer.quiet=0. if direct or deer.warning>0. else minf(1.,deer.quiet+dt)
		if urgent:
			if not deer.flight_at.is_finite():deer.flight_at=foot
			if deer.mother>=0:
				deer.regroup=24.
				deer.meeting=0.
	if direct or deer.warning>0.:
		deer.arrived=0.
		reverse=false
		partner_cue=Vector3.ZERO
	deer.rig.backing=reverse
	if dt>0. and speed>0. and foot.distance_squared_to(target)>.01:
		if index>=0 and not reverse:
			var route:=clearance.steer(index,target-foot,speed,urgent,guide,-1 if urgent else deer.kin)
			target=foot+route
			direction=route
		var detour:=trunks.detour(foot,target,1.18 if urgent else .58)
		if detour!=target:
			target=detour
			direction=target-foot
	var load_on_knees:=knee_load(rest)
	var aligned:float=deer.rig.steer(direction,dt,urgent,load_on_knees)*(1.-load_on_knees)
	var next := foot.move_toward(target,dt*speed*aligned)
	if dt>0. and load_on_knees<1.:
		next=trunks.slide(foot,next,.53)
		if not pasture_stones.is_empty() and next.z<63.:
			# A tree detour can push the final step back towards the wall.
			# Slide along the tangent without gaining any travel speed.
			var travel:=foot.distance_to(next)
			next.z=maxf(next.z,pasture_edge(next.x,body.scale.y))
			next=foot.move_toward(next,travel)
		if index>=0:next=clearance.limit_step(index,foot,next)
	deer.velocity=(next-foot)/dt if dt>0. else Vector3.ZERO
	var stride:float=deer.velocity.length()
	body.position = next - Vector3.UP*.51*body.scale.y*rest
	var feed := clampf(-head_pitch/1.68,0.,1.)*(1.-rest)*(1.-.17*chew)
	var alert := float(deer.activity in ["躲狼奔逃","转身逃开","抬头警戒"])
	var load:=exert(deer,dt,stride,endurance(deer),urgent)
	var sound:=partner_cue
	if alert>0.:
		if direct:sound=threat-foot
		elif deer.warning>0. and deer.warn_from.is_finite():sound=deer.warn_from-foot
	deer.rig.listen(sound,dt)
	deer.rig.pose(elapsed,dt,stride,rest,feed,alert,false,Callable(),load)

# Solve after both skeletons have advanced, regardless of their order.
func settle_family(i:int,dt:float)->void:
	var calf:Dictionary=animals[i]
	if not calf.get("alive",false) or calf.get("mother",-1)<0:return
	var dam:Dictionary=animals[calf.mother]
	if not dam.get("alive",false) or calf.kin!=calf.mother or dam.kin!=i or \
			calf.activity!="贴近母鹿" or dam.activity!="低头嗅幼鹿" or dt<=0.:
		calf.sniff=0.
		return
	var parent:Node3D=dam.body
	var nose:Vector3=parent.transform.affine_inverse()*(calf.body.transform*calf.rig.muzzle_point())
	var gap:=nose.distance_to(dam.rig.muzzle_point())
	if gap>.36:
		calf.sniff=0.
		return
	calf.sniff+=dt
	var weight:=smoothstep(0.,.38,calf.sniff)*smoothstep(0.,.45,calf.meeting)*(1.-smoothstep(.19,.36,gap))
	dam.rig.sniff_calf(nose,calf.sniff,weight)
	if calf.regroup>0. and calf.sniff>=.4 and calf.sniff-dt<.4:
		history.record("鹿",i,"慌乱过后，它认出了母鹿的气味，两只鼻尖又凑到了一起。")
		history.record("鹿",calf.mother,"它迎向刚才受惊的小鹿，俯下头，在小鹿鼻端嗅了嗅。")

func animate(elapsed:float, dt:float, observer:Vector3 = Vector3.INF)->void:
	watch.update(dt,observer,WOLF_DEN,pups)
	animate_wolves(elapsed,dt)
	animate_den(elapsed,dt)
	social_step(dt)
	if dt>0.:clearance.sample(animals)
	if avian != null: avian.animate(elapsed,dt,hour,history.hour,observer-avian.position)
	for i in animals.size():
		var deer: Dictionary = animals[i]
		if not deer.has("body"): continue
		var previous: String = deer.activity
		animate_deer(deer,elapsed,dt,observer,i)
		if dt > 0. and previous != deer.activity:
			history.deer_change(i,deer,previous)
	for i in animals.size():settle_family(i,dt)
	for i in birds.size():
		var bird: Dictionary = birds[i]
		var previous: String = bird.activity
		animate_bird(bird,elapsed,dt,observer)
		if dt > 0. and previous != bird.activity:
			history.bird_change(i,bird,previous)
	if is_inside_tree():
		var eye:=get_viewport().get_camera_3d()
		if eye:
			if not shade_batch:
				shade_batch=PawShade.new()
				add_child(shade_batch)
			shade_batch.refresh([animals,wolves,pups],to_local(eye.global_position),Callable(),birds)
	if dt > 0.: _remember_pack()
