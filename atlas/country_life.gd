extends Node3D
const MealBowl=preload("res://atlas/meal_bowl.gd")

# The routes use the same metre coordinates as the settlement paths. Only a
# nearby household instantiates people; streamed cells share the model library.
const Crop := preload("res://atlas/field_crop.gd")
const Builder = preload("res://atlas/local_mesh_builder.gd")
const Townsfolk = preload("res://atlas/townsfolk.gd")
const Wardrobe = preload("res://atlas/wardrobe.gd")
const CLOTH = [Color("#506770"), Color("#a89675"), Color("#91664d"), Color("#6e7765"), Color("#5f6573")]
const SKIN = Color("#bd9072")
const WOOD = Color("#7d5a39")
const DARK = Color("#383631")
enum Job { FARMER, SELLER, BUYER, CARTER, WATCH }
static var models := {}
static var fabric: StandardMaterial3D
static var lamp_material: StandardMaterial3D
static var window_material: StandardMaterial3D
static var smoke_billboard: QuadMesh
static var smoke_fade: Gradient
var land
var cloth_wind:=Vector3.ZERO
var origin := Vector3.ZERO
var resident_seed:=0
var routes: Array[Curve3D] = []
var people: Array[Dictionary] = []
var positions: Array[Dictionary] = []
var field_routes := {}
var farm_book
var farm_place := ""
var farmstead
var last_shift := -1
var farm_activity := ""
var farm_stage := ""
var phase := 0.0
var elapsed := 0.0
var needs_placement := true
var site := Vector3.ZERO
var view_range := 0.0
var hearth := Vector3.INF
var smoke: CPUParticles3D
var homes: Array[Dictionary] = []
var porches: Array[float] = []
var work_starts: Array[float] = []
const DAWN := [5.5,7.,6.,6.,19.5]
const CLOSING := [17.,18.,17.6,17.3,5.]
const BEDTIME := [21.1,22.,20.6,21.65,5.4]
const YARD_WORK := ["在檐下擦锄刃","灯下点收今日的钱串","端着陶碗吃晚饭","在院里收拢车绳","在门边拨亮灯芯"]
const HOMEWARD := ["扛锄沿田埂回家","收了摊，沿街回家","沿村道回家","推车回院","提灯收更"]
const DOOR_X := -1.44

func build(ground, cell:Vector2i, seed_value:int, settlement) -> void:
	if settlement.anchors.is_empty():
		return
	land = ground
	origin = Vector3(cell.x * 512., 0., cell.y * 512.)
	var anchors: Dictionary = settlement.anchors
	var home: Vector3 = anchors.home
	var road: Vector3 = anchors.road
	var market: Vector3 = anchors.market
	var field_track := PackedVector3Array(anchors.farm_path)
	if anchors.has("hearth"): hearth = anchors.hearth-origin
	for source: Dictionary in settlement.houses:
		homes.append({"facade":source.facade, "floor_y":source.get("floor_y",.24), "lane":source.lane, "door":source.door})
	if homes.is_empty(): return
	for job in 5:
		var house: Dictionary = homes[job % homes.size()]
		var facade: Transform3D = house.facade
		# Share a real threshold, then fan out to separate places under the eaves.
		var porch_x: float = [-2.6,.2,1.5,2.85,-.7][job]
		var track := Curve3D.new()
		track.bake_interval = .25
		add_stop(track,facade * Vector3(DOOR_X,0,1.62))
		add_stop(track,facade * Vector3(DOOR_X,0,3.35))
		add_stop(track,facade * Vector3(porch_x,0,3.82))
		porches.append(track.get_baked_length())
		add_stop(track,house.lane)
		add_stop(track,road-origin)
		if job == Job.CARTER: add_stop(track,market-origin)
		work_starts.append(track.get_baked_length() if job == Job.CARTER else porches.back())
		if job in [Job.FARMER, Job.CARTER]:
			for point in field_track: add_stop(track,point-origin)
			if job == Job.FARMER and anchors.has("field_work"):
				add_stop(track,anchors.field_work-origin)
		else:
			var end := market.move_toward(road,1.35) if job == Job.BUYER else market
			add_stop(track,end-origin)
		routes.append(track)
		positions.append({"job":job,"home":job%homes.size()})
	site = road - origin
	view_range = 230. + maxf(road.distance_to(home),maxf(road.distance_to(anchors.farm),road.distance_to(market)))
	var key := cell
	if "grid_offset" in land: key += land.grid_offset
	resident_seed=hash(Vector3i(key.x,key.y,seed_value))
	phase = fposmod(float(resident_seed % 4096),97.)

func bind_farm(book, place: String, settlement) -> void:
	if farm_book==book and farm_place==place: return
	if book==null or routes.is_empty() or settlement.parcels.size()!=book.plot_count(place): return
	if farm_book!=null and farm_place==place and settlement==farmstead:
		farm_book = book
		last_shift = -1
		return
	farm_book = book
	farm_place = place
	farmstead = settlement
	var first := true
	for h in book.house_count(place):
		var home: Dictionary = book.house_info(place,h)
		for member: Dictionary in home.members:
			if member.role!="农人": continue
			if book.worker_plot(place,member.id,10)<0: continue
			var slot := 0 if first else positions.size()
			first = false
			var descriptor := {"job":Job.FARMER,"home":h,"id":member.id,"name":member.name,
				"household":home.name,"plot":-1}
			if slot==0:
				positions[0] = descriptor
			else:
				positions.append(descriptor)
				routes.append(Curve3D.new())
				porches.append(0.)
				work_starts.append(0.)
			for index: int in home.plot_indices:
				if book.plot_view(place,index).worker_id==member.id:
					field_routes[index] = _field_route(h,index)
			_set_assignment(slot,book.worker_plot(place,member.id,10))
			if not people.is_empty():
				if slot>=people.size(): _make_person(slot)
				else: _identify(people[slot],descriptor)
	last_shift = -1

func _field_route(house_index: int, index: int) -> Dictionary:
	var home: Dictionary = homes[house_index]
	var facade: Transform3D = home.facade
	var route := Curve3D.new()
	route.bake_interval = .25
	add_stop(route,facade*Vector3(DOOR_X,0,1.62))
	add_stop(route,facade*Vector3(DOOR_X,0,3.35))
	add_stop(route,facade*Vector3(-2.6,0,3.82))
	var porch := route.get_baked_length()
	add_stop(route,home.lane)
	for p: Vector3 in farmstead.anchors.farm_path: add_stop(route,p-origin)
	var parcel: Dictionary = farmstead.parcels[index]
	var center: Vector2 = parcel.center
	var edge := Vector2(center.x+float(parcel.size.x)*.5+.6,center.y)
	var entry := route.get_point_position(route.point_count-1)
	add_stop(route,Vector3(edge.x,0,entry.z))
	add_stop(route,Vector3(edge.x,0,edge.y))
	add_stop(route,Vector3(center.x+parcel.size.x*.32,0,center.y))
	return {"track":route,"porch":porch}

func _set_assignment(slot: int, index: int) -> void:
	var record := positions[slot]
	if record.plot == index: return
	var path: Dictionary = field_routes[index]
	record.plot = index
	routes[slot] = path.track
	porches[slot] = path.porch
	work_starts[slot] = path.porch
	if slot < people.size():
		var actor: Node3D = people[slot].actor
		record.transition = actor.visible
		actor.set_meta("household_plot",index)

func sync_farm(absolute_hour: float) -> void:
	if farm_book == null: return
	var solar := preload("res://atlas/map_geography.gd").local_hour(absolute_hour,farm_book.sites[farm_place].longitude)
	var shift := floori(absolute_hour/24.)*2 + int(solar>=13.)
	if shift==last_shift: return
	last_shift = shift
	for slot in positions.size():
		var record := positions[slot]
		if record.has("id"): _set_assignment(slot,farm_book.worker_plot(farm_place,record.id,absolute_hour))

func _identify(person: Dictionary, record: Dictionary) -> void:
	if not record.has("id"): return
	person.worker_id = record.id
	person.worker_name = record.name
	person.household_name = record.household
	person.actor.set_meta("person_id",record.id)
	person.actor.set_meta("household",record.household)
	person.actor.set_meta("household_plot",record.plot)

func add_stop(track: Curve3D, point: Vector3) -> void:
	point.y = 0
	if track.point_count == 0 or point.distance_squared_to(track.get_point_position(track.point_count-1)) > .01:
		track.add_point(point)

static func make_torso(job:int) -> ArrayMesh:
	var b = Builder.new()
	var dye: Color = CLOTH[job]
	var rings := [Vector3(.245,-.28,.19),Vector3(.214,-.03,.153),Vector3(.168,.11,.134),
		Vector3(.21,.36,.14),Vector3(.213,.48,.123),Vector3(.097,.52,.094)]
	for r in rings.size()-1:
		for i in 16:
			var p := PackedVector3Array()
			for row in [r,r+1]:
				var ring: Vector3 = rings[row]
				for angle in [i*TAU/16.,(i+1)*TAU/16.]:
					var fold := 1. + .035 * cos(6. * angle)
					p.append(Vector3(ring.x*cos(angle)*fold,ring.y,ring.z*sin(angle)*fold))
			b.tri(p[0],p[1],p[2],dye)
			b.tri(p[2],p[1],p[3],dye)
	b.ellipsoid(Vector3(0,.102,0),Vector3(.174,.035,.14),DARK)
	b.tube(Vector3(-.08,.51,-.085),Vector3(.134,.27,-.116),.023,.018,dye.lightened(.24))
	b.tube(Vector3(.076,.51,-.09),Vector3(-.028,.387,-.14),.023,.018,dye.lightened(.24))
	b.ellipsoid(Vector3(0,.552,0),Vector3(.064,.087,.068),SKIN)
	b.ellipsoid(Vector3(0,.663,-.006),Vector3(.102,.135,.094),SKIN)
	b.ellipsoid(Vector3(0,.719,.004),Vector3(.104,.09,.097),DARK)
	b.ellipsoid(Vector3(0,.810,.031),Vector3(.051,.052,.053),DARK)
	b.ellipsoid(Vector3(0,.66,-.094),Vector3(.023,.024,.024),SKIN)
	for x in [-.043,.043]:
		b.tube(Vector3(x-.014,.683,-.089),Vector3(x+.013,.684,-.09),.006,.006,DARK)
	if job == Job.FARMER or job == Job.CARTER:
		b.tube(Vector3(0,.742,0),Vector3(0,.893,.012),.287,.055,Color("#b39a64"),18)
	return b.finish()

static func make_cart() -> ArrayMesh:
	var b = Builder.new()
	for side in [-1.,1.]:
		b.tube(Vector3(.34*side,.78,-.44),Vector3(.40*side,.43,-2.07),.034,.044,WOOD)
		for z in [-1.07,-1.9]:
			b.tube(Vector3(.41*side,.48,z),Vector3(.43*side,.89,z),.029,.025,WOOD)
		b.tube(Vector3(.43*side,.86,-.99),Vector3(.43*side,.86,-1.96),.027,.027,WOOD)
	for i in 7:
		var x := (i-3)*.124
		b.tube(Vector3(x,.55,-.94),Vector3(x,.55,-2.02),.078,.078,WOOD,4)
	for i in 3:
		var pos := Vector3(sin(i*3.6)*.16,.71,-1.13-i*.31)
		b.ellipsoid(pos,Vector3(.29,.19,.20),Color("#b09a70"))
		b.tube(pos+Vector3(0,.11,0),pos+Vector3(.024,.23,0),.092,.05,Color("#a28c67"))
	b.tube(Vector3(-.51,.37,-1.49),Vector3(.51,.37,-1.49),.056,.056,DARK)
	return b.finish()

static func setup_models() -> void:
	if not models.is_empty(): return
	fabric = StandardMaterial3D.new()
	fabric.vertex_color_use_as_albedo = true
	fabric.vertex_color_is_srgb = true
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric.roughness = .94
	lamp_material = StandardMaterial3D.new()
	lamp_material.albedo_color = Color("#ffd090")
	lamp_material.emission_enabled = true
	lamp_material.emission = Color("#ef933f")
	window_material = lamp_material.duplicate()
	window_material.albedo_color = Color("#9b734e")
	window_material.emission_energy_multiplier = .48
	for job in 5:
		models[job] = make_torso(job)
		var arm = Builder.new()
		arm.tube(Vector3.ZERO,Vector3(0,-.30,-.012),.09,.095,CLOTH[job])
		arm.tube(Vector3(0,-.29,-.012),Vector3(0,-.48,-.075),.094,.067,CLOTH[job])
		arm.ellipsoid(Vector3(0,-.497,-.09),Vector3(.045,.065,.041),SKIN)
		models[job+5] = arm.finish()
	var b = Builder.new()
	b.tube(Vector3.ZERO,Vector3(0,-.30,-.014),.082,.070,Color("#655e53"))
	b.tube(Vector3(0,-.29,-.014),Vector3(0,-.58,.01),.068,.05,Color("#73695d"))
	b.ellipsoid(Vector3(0,-.59,-.042),Vector3(.068,.057,.123),DARK)
	models.leg = b.finish()
	b = Builder.new()
	b.tube(Vector3(0,-.49,.16),Vector3(0,-.49,-1.04),.022,.022,WOOD)
	b.tube(Vector3(0,-.49,-1.04),Vector3(0,-.67,-1.07),.046,.062,DARK,5)
	models.hoe = b.finish()
	models.sickle = preload("res://atlas/harvest_sickle.gd").mesh()
	b = Builder.new()
	for i in 16:
		var a := Vector3(0,cos(i*TAU/16.),sin(i*TAU/16.))*.34
		var c := a.rotated(Vector3.RIGHT,TAU/16.)
		b.tube(a,c,.032,.032,WOOD)
		if i%2==0: b.tube(Vector3.ZERO,a,.018,.023,WOOD)
	models.wheel = b.finish()
	models.cart = make_cart()
	var glow := CylinderMesh.new()
	glow.top_radius = .075
	glow.bottom_radius = .09
	glow.height = .18
	glow.radial_segments = 8
	models.glow = glow
	var panes := BoxMesh.new()
	panes.size = Vector3(.82,.71,.018)
	models.pane = panes
	var crock = Builder.new()
	crock.tube(Vector3(0,-.06,0),Vector3.ZERO,.055,.12,Color("#855131"))
	crock.ellipsoid(Vector3(0,.002,0),Vector3(.109,.016,.109),Color("#c2a573"))
	models.bowl = crock.finish()
	var stool = Builder.new()
	stool.tube(Vector3(0,.33,0),Vector3(0,.385,0),.20,.21,WOOD,8)
	for i in 3:
		var foot := Vector3(sin(i*TAU/3.)*.13,0.,cos(i*TAU/3.)*.13)
		stool.tube(foot*1.23,foot+Vector3.UP*.34,.032,.028,WOOD,5)
	models.stool = stool.finish()
	var stone = Builder.new()
	stone.ellipsoid(Vector3.ZERO,Vector3(.050,.035,.086),Color("#8b8c81"),8)
	models.whetstone = stone.finish()
	var stamp := GradientTexture2D.new()
	stamp.fill = GradientTexture2D.FILL_RADIAL
	stamp.fill_from = Vector2(.5,.5)
	stamp.fill_to = Vector2(1.,.5)
	stamp.gradient = Gradient.new()
	stamp.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	var plume := StandardMaterial3D.new()
	plume.albedo_texture = stamp
	plume.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	plume.vertex_color_use_as_albedo = true
	plume.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	plume.billboard_keep_scale = true
	smoke_billboard = QuadMesh.new()
	smoke_billboard.size = Vector2(1.3,1.3)
	smoke_billboard.material = plume
	smoke_fade = Gradient.new()
	smoke_fade.offsets = PackedFloat32Array([0.,.17,.55,1.])
	smoke_fade.colors = PackedColorArray([Color(.67,.63,.57,0),Color(.67,.63,.57,.30),Color(.80,.79,.75,.19),Color(.88,.88,.87,0)])

func piece(parent:Node3D, mesh:Mesh, at:=Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = fabric
	part.position = at
	parent.add_child(part)
	return part

func populate() -> void:
	setup_models()
	if hearth!=Vector3.INF:
		smoke = CPUParticles3D.new()
		smoke.emitting = false
		smoke.amount = 15
		smoke.lifetime = 4.5
		smoke.mesh = smoke_billboard
		smoke.color_ramp = smoke_fade
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smoke.direction = Vector3.UP
		smoke.spread = 12.
		smoke.initial_velocity_min = .58
		smoke.initial_velocity_max = .93
		smoke.scale_amount_min = .6
		smoke.scale_amount_max = 1.5
		smoke.position = hearth
		add_child(smoke)
	for house: Dictionary in homes:
		var facade: Transform3D = house.facade
		var lamps := Node3D.new()
		lamps.transform = facade.translated_local(Vector3.UP*(house.floor_y-.24))
		add_child(lamps)
		for x in [1.44,2.88]:
			var pane := piece(lamps,models.pane,Vector3(x,1.71,2.62))
			pane.material_override = window_material
		var flame := piece(lamps,models.glow,Vector3(-2.24,1.8,2.76))
		flame.material_override = lamp_material
		var light := OmniLight3D.new()
		light.position = flame.position + Vector3.BACK * .22
		light.light_color = Color("#ffb269")
		light.light_energy = 1.1
		light.omni_range = 5.4
		light.distance_fade_enabled = true
		light.distance_fade_begin = 45.
		lamps.add_child(light)
		house["lamps"] = lamps
	for slot in routes.size(): _make_person(slot)

func _make_person(slot: int) -> void:
	var job: int = positions[slot].job
	var factory:=Townsfolk.new()
	factory.prepare_figure_materials()
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(Vector2i(resident_seed,slot))
	var role:String=["农人","摊主","乡人","车夫","守夜乡人"][job]
	var sex:=rng.randi_range(0,1)
	var age:=rng.randi_range(19,67)
	var profile:=Townsfolk.make_profile(role,sex,age,rng.randi())
	var cut:int=[0,2,3,9][rng.randi_range(0,3)] if sex else [0,1,5,9][rng.randi_range(0,3)]
	var dye:int=[0,4,5,6,9][rng.randi_range(0,4)]
	var outfit:=Wardrobe.encode(PackedInt32Array([cut,dye,rng.randi_range(0,2),rng.randi_range(0,9),0]))
	var figure:=factory.make_resident(slot,role,outfit,profile)
	var actor:=Node3D.new()
	actor.name=["田间农人","摊贩","赶集乡人","运粮车夫","守夜乡人"][job]
	add_child(actor)
	var upper:Node3D=figure.actor
	actor.add_child(upper)
	var arms:Array=figure.arms
	var legs:Array=figure.legs
	factory.free()
	var silhouette=actor.find_children("*","MeshInstance3D",true,false)
	var wheels := []
	var cart: Node3D
	if job == Job.CARTER:
		cart = Node3D.new()
		add_child(cart)
		piece(cart,models.cart)
		for side in [-1.,1.]:
			wheels.append(piece(cart,models.wheel,Vector3(side*.49,.37,-1.49)))
	var hoe: MeshInstance3D
	var sickle: MeshInstance3D
	if job == Job.FARMER:
		var grip := Node3D.new()
		arms[1].get_meta("wrist").add_child(grip)
		grip.position = Vector3.UP*.40
		hoe = piece(grip,models.hoe)
		sickle = piece(arms[1],models.sickle,Vector3.DOWN*.49)
		sickle.material_override=null
	if job == Job.WATCH:
		piece(arms[0],models.glow,Vector3(0,-.66,-.1)).material_override = lamp_material
	var whetstone: MeshInstance3D
	if job == Job.FARMER:
		whetstone = piece(arms[0],models.whetstone,Vector3(0,-.50,-.14))
	if job in [Job.FARMER,Job.BUYER]:
		var seat := routes[slot].sample_baked(porches[slot])
		seat.y = land.height_at(origin.x+seat.x,origin.z+seat.z)
		piece(self,models.stool,seat)
	var bowl: MeshInstance3D
	if job in [Job.FARMER,Job.BUYER]:
		bowl = piece(arms[0],models.bowl,Vector3(0,-.50,-.13))
	people.append({"simple":silhouette,"job":job, "profile":profile, "whetstone":whetstone, "cart":cart, "bowl":bowl, "actor":actor, "upper":upper, "arms":arms, "legs":legs, "wheels":wheels,
		"hoe":hoe, "sickle":sickle, "seated":0., "distance":0., "facing":1., "activity":""})
	_identify(people[slot],positions[slot])

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		needs_placement = true

func present(dt:float,season_index:int,hour:float,weather:Dictionary) -> void:
	if routes.is_empty(): return
	elapsed += dt
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera != null and to_local(camera.global_position).distance_squared_to(site) > view_range*view_range:
		hide()
		if smoke: smoke.emitting = false
		for house: Dictionary in homes: house.door.rotation.y = 0.
		return
	show()
	if people.is_empty(): populate()
	var snap := needs_placement
	needs_placement = false
	var breeze:Vector2=weather.get("surface_wind",weather.get("wind",Vector2.ZERO))
	cloth_wind=Vector3(breeze.x,0.,breeze.y).limit_length(6.)
	var farm_phase := Crop.field_phase(hour,season_index,farm_stage if not farm_stage.is_empty() else "fallow",weather)
	var wet := float(weather.get("precip",0.)) >= .36 or int(weather.get("kind",0)) == 4
	Wardrobe.set_wind(breeze)
	Wardrobe.set_wet(clampf(float(weather.get("wetness", weather.get("precip", 0.))), 0., 1.))
	if smoke:
		smoke.emitting = (hour>=5. and hour<8.) or (hour>=16.5 and hour<20.)
		var wind:Vector2 = weather.get("wind",Vector2.ZERO)
		smoke.gravity = Vector3(wind.x*.11,.32,wind.y*.11)
	for slot in people.size():
		var activity := farm_activity
		var current_phase := farm_phase
		if positions[slot].has("plot"):
			var state: Dictionary = farmstead.parcels[positions[slot].plot].state
			activity = Crop.work(state)
			current_phase = Crop.field_phase(hour,season_index,state.stage,weather)
		update_person(slot,dt,season_index,hour,wet,snap,current_phase,activity)

	for i in homes.size():
		update_house(i,dt,hour,snap)

func update_house(index: int, dt: float, hour: float, snap: bool) -> void:
	var home: Dictionary = homes[index]
	var door_angle := 0.
	var lamplit := false
	for slot in people.size():
		if positions[slot].home != index: continue
		var job: int = positions[slot].job
		var resident := people[slot]
		var d: float = resident.distance
		if d > .002 and d < 1.65:
			door_angle = 1.48
		var ready_for_bed: float = BEDTIME[job]
		if job == Job.WATCH: ready_for_bed = 21.
		if hour >= 17.1 + fmod(index*.23+phase*.002,.8) and (hour < ready_for_bed+.3 or (job != Job.WATCH and resident.actor.visible)):
			lamplit = true
	home.lamps.visible = lamplit
	var door: MeshInstance3D = home.door
	door.rotation.y = door_angle if snap else move_toward(door.rotation.y,door_angle,dt*4.)

func shuttle(start: float, end: float, speed: float, job: int) -> float:
	var span := end-start
	var rest := 7. if job == Job.CARTER else 4.5
	var trip := span/speed
	var t := fposmod(elapsed+phase+job*7.,2.*(trip+rest))
	return start + (span-speed*clampf(t-trip-rest,0.,trip) if t > trip+rest else minf(span,speed*t))

func update_person(slot:int,dt:float,season:int,hour:float,wet:bool,snap:bool,farm_phase:String,field_activity:String) -> void:
	var record := positions[slot]
	var job: int = record.job
	var person := people[slot]
	var track := routes[slot]
	var length := track.get_baked_length()
	if length < .05: return
	var porch := porches[slot]
	var speed := .88 if job == Job.CARTER else 1.24
	speed *= lerpf(1.02,.82,smoothstep(38.,75.,int(person.profile.age)))
	var duty := hour >= float(DAWN[job]) and hour < float(CLOSING[job])
	if job == Job.WATCH: duty = hour >= float(DAWN[job]) or hour < float(CLOSING[job])
	var sheltered := (job == Job.FARMER and farm_phase == "shelter") or (job == Job.CARTER and wet)
	var yard_time := hour >= float(CLOSING[job]) and hour < float(BEDTIME[job])
	if job == Job.WATCH: yard_time = hour >= 18.8 and hour < float(DAWN[job])
	if job == Job.FARMER:
		duty = farm_phase in ["outward","field","meal","shelter"]
		yard_time = farm_phase in ["yard","homeward"]
	var destination := 0.
	var activity := "在屋内歇息"
	if duty and not sheltered:
		if job in [Job.BUYER,Job.CARTER,Job.WATCH]:
			destination = shuttle(work_starts[slot],length,speed,job)
		else: destination = length
		var field_work: String = field_activity if not field_activity.is_empty() else ["春耕","锄草","收割","冬歇"][season]
		activity = [field_work,"照看货摊","赶集","运粮","巡夜"][job]
	elif yard_time or (sheltered and duty):
		destination = porch
		activity = YARD_WORK[job]
		if sheltered and duty: activity = "檐下修整农具" if job == Job.FARMER else "在车旁理绳"
	if job == Job.FARMER and farm_phase == "meal": activity = Crop.shift_note("meal","")
	var old_distance: float = person.distance
	var distance := move_toward(old_distance,destination,dt*speed)
	if snap:
		distance = destination
		# When zooming in partway through sunset, catch the workers on their
		# walk home. At ordinary frame rates the same legs are traversed on foot.
		if yard_time and not sheltered and job != Job.WATCH and hour >= float(CLOSING[job]):
			var closing_distance := length if job in [Job.FARMER,Job.SELLER] else shuttle(work_starts[slot],length,speed,job)
			distance = maxf(porch,closing_distance-(hour-float(CLOSING[job]))*20.*speed)
	person.distance = distance
	var actor: Node3D = person.actor
	var house: Dictionary = homes[record.home]
	var entering: bool = not snap and house.door.rotation.y > .035
	actor.visible = distance > .04 or duty or yard_time or entering
	var walking := absf(distance-destination) > .04 or (not snap and absf(old_distance-distance) > .001)
	if walking: person.facing = signf(destination - (distance if snap else old_distance))
	var pos := track.sample_baked(distance)
	var direction := track.sample_baked(minf(length,distance+.12))-track.sample_baked(maxf(0.,distance-.12))
	if job == Job.BUYER:
		pos += Vector3(-direction.z,0,direction.x).normalized()*.36*smoothstep(porch,porch+2.,distance)
	pos.y = land.height_at(origin.x+pos.x,origin.z+pos.z)
	var facade: Transform3D = house.facade
	pos.y = lerpf(pos.y,facade.origin.y+house.floor_y,1.-smoothstep(.8,1.8,distance))
	if record.get("transition",false) and not snap:
		# Walk over to the next strip at the afternoon change of duty.
		var next := actor.position.move_toward(pos,dt*speed)
		record.transition = not next.is_equal_approx(pos)
		if record.transition:
			direction = next-actor.position
			walking = true
			next.y = land.height_at(origin.x+next.x,origin.z+next.z)
		pos = next
	else: record.transition = false
	actor.position = pos
	var facing: float = person.facing
	if job == Job.SELLER and distance > length-.2: facing = -1.
	actor.rotation.y = atan2(-direction.x*facing,-direction.z*facing)
	var at_yard := is_equal_approx(destination,porch) and absf(distance-porch)<.06
	if at_yard: actor.rotation.y = facade.basis.get_euler().y + [-2.03,2.2,2.76,1.76,2.5][job]
	if job == Job.CARTER:
		# The cart stays in the yard while its driver goes inside.
		var parking := track.sample_baked(porch+.5)
		var approach := track.sample_baked(porch+1.5)-parking
		parking.y = land.height_at(origin.x+parking.x,origin.z+parking.z)
		if distance <= porch+.5:
			person.cart.position = parking
			person.cart.rotation.y = atan2(approach.x,approach.z)
		else: person.cart.transform = actor.transform
		for wheel in person.wheels: wheel.rotation.x = -maxf(porch+.5,distance)*facing/.34
	if walking and destination == porch and facing > 0.:
		activity = "出门料理院里的活" if job != Job.WATCH else "出门点灯，预备巡更"
	elif walking and not duty:
		activity = HOMEWARD[job] if distance > porch+.1 else "走过门槛，进屋歇息"
	elif walking and job != Job.WATCH: activity = "步行"
	person.activity = activity
	if not actor.visible: return
	var wave := sin(elapsed*3.+phase+job)
	var meal := job == Job.FARMER and farm_phase == "meal" and distance > length-.18
	var farm := job == Job.FARMER and distance > length-.18 and farm_phase == "field"
	var vending := job == Job.SELLER and distance > length-.18 and duty
	person.upper.rotation.x = -.31-.22*wave if farm else (-.15 if job==Job.CARTER else 0.)
	if at_yard: person.upper.rotation.x = -.14 + .08*wave
	var seated := meal or (at_yard and job in [Job.FARMER,Job.BUYER])
	var sitting := 1. if seated else 0.
	person.seated = sitting if snap else move_toward(person.seated,sitting,dt*2.)
	actor.position.y -= .22 * person.seated
	if job == Job.FARMER: person.whetstone.visible = at_yard
	if job == Job.FARMER:
		var reaping := field_activity=="收割" and (farm or walking)
		person.sickle.visible = reaping
		person.hoe.visible = not reaping and (farm or walking or at_yard)
	if job == Job.BUYER: person.bowl.visible = at_yard
	if job == Job.FARMER: person.bowl.visible = meal
	person.upper.rotation.x -= float(person.upper.get_meta("elder_bend",0.))
	for j in 2:
		var stride := sin(distance*4.8+j*PI)*.39 if walking else 0.
		person.legs[j].rotation.x = lerpf(stride,.90,person.seated)
		var arm := -stride*.68
		if meal: arm = .95 if j == 0 else .22
		elif farm: arm = .58+.45*wave+float(j)*.15
		elif at_yard: arm = [.7,.52,1.0,.6,.38][job]+.28*sin(elapsed*(1.1+job*.13)+j)
		elif vending: arm = .55+.26*sin(elapsed*1.8+float(j)*1.4)
		elif job==Job.CARTER: arm = .73
		elif job==Job.WATCH and j==0: arm = .28
		person.arms[j].rotation.x = arm
		var elbow:Node3D=person.arms[j].get_meta("elbow")
		elbow.rotation.x=.31+.17*wave if farm else (.24 if vending or job==Job.CARTER else .13)
	Wardrobe.sync_sleeves(person.arms)
	Wardrobe.drive_cloth(person.upper,person.arms,1.1 if walking else 0.,elapsed+phase+job,.64 if farm or vending else .16,person.legs)
	person.upper.position.y = 0.
	var head:Node3D=person.upper.get_meta("head")
	var face:MeshInstance3D=head.get_node_or_null("Face") if head!=null else null
	if face!=null:
		preload("res://atlas/resident_head.gd").express(face,person.profile,false)

	# Keep the stop, shift and cart state of this exact household member.
	var camera=get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera==null:return
	var close=actor.global_position.distance_squared_to(camera.global_position)<29.*29.
	if close and not person.has("detail"):
		var detail=preload("res://luoyang/person.gd").new()
		actor.add_child(detail)
		detail.build([0,1,4,3,2][job],slot+roundi(origin.x+origin.z),false)
		detail.ground_height=land.height_at
		person.detail=detail
	if not person.has("detail"):return
	if person.get("detailed")!=close:
		person.detailed=close
		person.detail.visible=close
		if not close:
			if person.hoe!=null:person.hoe.transform=Transform3D.IDENTITY
			if person.sickle!=null:person.sickle.transform=Transform3D(Basis.IDENTITY,Vector3.DOWN*.49)
			MealBowl.restore(person.bowl)
			if person.bowl!=null:person.bowl.transform=Transform3D(Basis.IDENTITY,Vector3(0,-.50,-.13))
		for item in person.simple:item.layers=0 if close else 1
	if close:
		var body=person.detail
		body.position.y=.22*person.seated
		body.activity="reap" if farm else ("eat" if meal else ("sell" if vending else ("light" if job==Job.WATCH else "")))
		body.fabric.wind=cloth_wind
		if farm and person.hoe.visible:body.activity="hoe"
		elif walking and person.hoe!=null and person.hoe.visible:body.activity="carry_hoe"
		elif walking and person.sickle!=null and person.sickle.visible:body.activity="carry_sickle"
		if job==Job.BUYER and at_yard:body.activity="drink"
		if seated:person.on_ground=meal
		var ground_seat=person.get("on_ground",false)
		body.kneel=smoothstep(0.,1.,person.seated) if ground_seat else 0.
		body.follow(elapsed,pos,0. if ground_seat else person.seated,Vector2(person.arms[0].rotation.x,person.arms[1].rotation.x),walking)
		if person.hoe!=null and person.hoe.visible:
			if body.activity=="hoe":
				body.grip_hoe(person.hoe,Vector3(0,-.67,-1.07))
			elif body.activity=="carry_hoe":body.carry_hoe(person.hoe,true)
			else:
				person.hoe.global_transform=Transform3D(actor.global_basis,body.palm(1)+Vector3.UP*.49)
		if person.sickle!=null and person.sickle.visible:
			preload("res://atlas/harvest_sickle.gd").hold(body,person.sickle)
			if positions[slot].has("plot") and positions[slot].plot>=0:
				var stand=farmstead.parcels[positions[slot].plot].stand
				preload("res://atlas/cut_stalks.gd").sweep(stand,person.sickle,body)
		if job==Job.FARMER:
			if person.sickle.visible:body.sleeve_haft(person.sickle,true)
			elif person.hoe.visible:body.sleeve_haft(person.hoe,false,true)
			else:body.free_cuffs()
		if person.bowl!=null and person.bowl.visible:
			MealBowl.hold(person.bowl,body)
