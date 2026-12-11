extends Node3D

const Places = preload("res://atlas/settlement_catalog.gd")
var cuts: RefCounted
var village_world
var residents := {}
var village_street = preload("res://atlas/village_street.gd").new()
var public_sites := {}
var people:Array=[]
var ball:=SphereMesh.new()
var box:=BoxMesh.new()
var coat:ArrayMesh
var skirt:ArrayMesh
var sleeve:ArrayMesh
var mats:Dictionary={}
var hat:=CylinderMesh.new()
var supper_bowl := CylinderMesh.new()
var land
var duty_lantern:MeshInstance3D
var porch_paths = preload("res://atlas/porch_paths.gd").new()
var street_evening = preload("res://atlas/street_evening.gd").new()

const SHIFTS = {"摊主":[7,18],"农人":[5,18],"脚夫":[6,20],"渡工":[6,19],"书吏":[8,17],"更夫":[20,5]}

static func family_label(actor: Node3D) -> String:
	var label := "%s · %s" % [actor.get_meta("family_member"),actor.get_meta("household")]
	if actor.has_meta("family_age"):
		label += " · %d岁%s" % [actor.get_meta("family_age"),actor.get_meta("family_role")]
	return label

static func on_shift(role:String,hour:float)->bool:
	var shift:Array=SHIFTS.get(role,[6,19])
	if shift[0] > shift[1]: return hour >= shift[0] or hour < shift[1]
	return hour>=shift[0] and hour<shift[1]

func profile(rings:Array)->ArrayMesh:
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(rings.size()-1):
		for i in 20:
			var points=[]
			for pair in [[row,i],[row,i+1],[row+1,i],[row+1,i+1]]:
				var ring:Vector3=rings[pair[0]]
				var a:float=TAU*pair[1]/20.
				var fold=1.+.035*cos(a*7.)
				points.append(Vector3(cos(a)*ring.x*fold,ring.y,sin(a)*ring.z*fold))
			for j in [0,1,2,1,3,2]:tool.add_vertex(points[j])
	tool.generate_normals()
	return tool.commit()

func piece(actor:Node3D,mesh:Mesh,material:String,p:Vector3,size3:Vector3)->MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=mats[material]
	part.scale=size3
	part.position=p
	actor.add_child(part)
	return part

func field_tools(hand: Node3D) -> Node3D:
	var tools := Node3D.new()
	hand.add_child(tools)
	tools.position = Vector3(0,-.49,-.02)
	var hoe := Node3D.new()
	hoe.name = "Hoe"
	tools.add_child(hoe)
	piece(hoe,box,"reed",Vector3(0,0,-.34),Vector3(.035,.035,1.18))
	var blade := piece(hoe,box,"trim",Vector3(0,-.09,-.90),Vector3(.19,.18,.04))
	blade.rotation.x = -.33
	var sickle := Node3D.new()
	sickle.name = "Sickle"
	tools.add_child(sickle)
	piece(sickle,box,"reed",Vector3(0,0,-.08),Vector3(.045,.045,.36))
	piece(sickle,box,"trim",Vector3(.09,0,-.25),Vector3(.21,.024,.065))
	var tip := piece(sickle,box,"trim",Vector3(.21,0,-.21),Vector3(.10,.02,.045))
	tip.rotation.y = -.75
	sickle.hide()
	tools.hide()
	return tools

func resident_forms() -> Dictionary:
	if cuts == null: cuts = preload("res://atlas/resident_cuts.gd").new()
	return cuts.forms

func prepare_meshes() -> void:
	if not mats.is_empty(): return
	ball.radial_segments=12
	ball.rings=8
	hat.top_radius=.07
	hat.bottom_radius=.37
	hat.height=.24
	hat.radial_segments=14
	supper_bowl.radial_segments=12
	supper_bowl.top_radius=.125
	supper_bowl.bottom_radius=.057
	supper_bowl.height=.092
	var colors={"indigo":"#3d5360","reed":"#87735c","madder":"#744d40","hemp":"#9c8c70",
		"linen":"#dbcdb1","quilt":"#774d3d","straw":"#97834e","skin":"#ba9173","hair":"#302c28","sash":"#584a3a","shoe":"#524734","edge":"#a6a091","trim":"#334451","quilt_edge":"#523a32","quilt_lapel":"#b09a7e","lip":"#975e54","trouser":"#596267","ankle":"#777a70",
		"straw_upper":"#78623f","straw_cord":"#3c3528","ramie":"#b8ad95","shirt_edge":"#938975","grey_hair":"#aaa498"}
	for k in colors:
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(colors[k])
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.roughness=.92
		mats[k]=m
	coat=profile([Vector3(.21,.79,.15),Vector3(.166,.99,.127),Vector3(.20,1.18,.14),Vector3(.215,1.34,.13),Vector3(.082,1.39,.08)])
	skirt=profile([Vector3(.255,.49,.185),Vector3(.233,.62,.164),Vector3(.18,.94,.133),Vector3(.16,1.00,.12)])
	sleeve=profile([Vector3(.102,-.51,.106),Vector3(.096,-.4,.093),Vector3(.085,-.17,.082),Vector3(.09,0,.083)])

func build(place_name:String,ground,rank:int=-1,world=null, doors:Dictionary={}, porches:Array[Transform3D]=[], registered_workers: Array=[], dependents: Array=[])->void:
	land=ground
	porch_paths.setup(get_parent().get_node_or_null("WallsAndBuildings") if get_parent() else null,ground)
	if rank < 0: rank=Places.tier(place_name)
	prepare_meshes()
	if world != null and place_name == world.state.town:
		village_world = world
		public_sites = doors.duplicate()
		public_sites["market"] = Transform3D(Basis.IDENTITY,Vector3(9.9,0,2.45))
		var plot: Vector2 = preload("res://atlas/disaster_scenery.gd").MILLET_PLOT
		public_sites["field"] = Transform3D(Basis.IDENTITY,Vector3(plot.x-10.6,0,plot.y-7.))
		public_sites["well"] = Transform3D(Basis.IDENTITY,Vector3(-9.7,0,13.65))
		animate(0.)
		return
	street_evening.setup(porch_paths,porches)
	var outfits=["indigo","reed","madder","hemp"]
	var street_count: int = [7,9,12,14,16,18,21][rank]
	var worker_homes: Array[Transform3D] = porches.duplicate()
	var field := Vector3(-32.,0,429.)
	worker_homes.sort_custom(func(a: Transform3D,b: Transform3D): return a.origin.distance_squared_to(field)<b.origin.distance_squared_to(field))
	var worker_no := 0
	var adult_count := street_count + maxi(0,registered_workers.size()-2)
	for i in adult_count + dependents.size():
		var actor=Node3D.new()
		add_child(actor)
		actor.scale=Vector3.ONE*(.97+(i%4)*.023)
		var route=work_route(i,rank)
		var worker: Dictionary = {}
		var threshold: Variant = null
		var dependent: Dictionary = {}
		if i >= adult_count:
			dependent = dependents[i-adult_count]
			threshold = worker_homes[int(dependent.house)%worker_homes.size()]
			route = [dependent.role,threshold.origin,threshold.origin]
			actor.scale = Vector3.ONE*(lerpf(.60,.85,(dependent.age-4)/9.) if dependent.role=="孩童" else .94)
			actor.set_meta("family_member",dependent.name)
			actor.set_meta("household",dependent.home)
			actor.set_meta("family_age",dependent.age)
			actor.set_meta("family_role",dependent.role)
			actor.set_meta("person_id",dependent.id)
		elif not registered_workers.is_empty() and (i in [2,5] or i>=street_count):
			worker = registered_workers[worker_no]
			var plot := preload("res://atlas/district_farmsteads.gd").center_of(worker.plot)
			var lane := -2.6 if worker_no%2==0 else 2.6
			route = ["农人",Vector3(plot.x-8.,0,plot.y+lane),Vector3(plot.x+8.,0,plot.y+lane)]
			worker_no += 1
			if not worker_homes.is_empty(): threshold = worker_homes[int(worker.house)%worker_homes.size()]
			actor.set_meta("family_member",worker.name)
			actor.set_meta("household",worker.home)
			actor.set_meta("person_id",worker.id)
		var role:String=route[0]
		actor.name=role+str(i+1)
		var dye:String="indigo" if role=="书吏" else outfits[i%4]
		piece(actor,coat,dye,Vector3.ZERO,Vector3.ONE)
		piece(actor,skirt,dye,Vector3.ZERO,Vector3.ONE)
		piece(actor,ball,"sash",Vector3(0,.99,0),Vector3(.385,.105,.286))
		piece(actor,ball,"skin",Vector3(0,1.52,0),Vector3(.184,.238,.174))
		var hair := "grey_hair" if role=="长者" else "hair"
		piece(actor,ball,hair,Vector3(0,1.588,.012),Vector3(.195,.13,.179))
		piece(actor,ball,hair,Vector3(0,1.66,.024),Vector3(.11,.097,.11))
		piece(actor,ball,"skin",Vector3(0,1.511,-.078),Vector3(.043,.039,.039))
		var trim=piece(actor,box,"hemp",Vector3(.019,1.24,-.118),Vector3(.036,.306,.014))
		trim.rotation.z=-.55
		var legs=[]
		var arms=[]
		for side in [-1,1]:
			var leg=Node3D.new()
			actor.add_child(leg)
			leg.position=Vector3(side*.095,.65,0)
			piece(leg,ball,dye,Vector3(0,-.27,0),Vector3(.13,.62,.15))
			piece(leg,ball,"shoe",Vector3(0,-.59,-.045),Vector3(.132,.109,.242))
			legs.append(leg)
			var arm=Node3D.new()
			actor.add_child(arm)
			arm.position=Vector3(side*.188,1.322,0)
			piece(arm,sleeve,dye,Vector3.ZERO,Vector3.ONE)
			piece(arm,ball,"skin",Vector3(0,-.502,0),Vector3(.080,.111,.079))
			arm.rotation.z=side*.13
			arms.append(arm)
		var shoulder_load: Node3D
		if role=="农人" or role=="渡工":
			piece(actor,hat,"hemp",Vector3(0,1.72,.01),Vector3.ONE)
		elif role=="脚夫":
			shoulder_load = Node3D.new()
			actor.add_child(shoulder_load)
			var pole=piece(shoulder_load,box,"reed",Vector3(-.16,1.38,0),Vector3(.042,.042,1.38))
			for side in [-1.,1.]:
				piece(shoulder_load,box,"sash",pole.position+Vector3(0,-.20,side*.59),Vector3(.023,.40,.023))
				piece(shoulder_load,ball,"reed",pole.position+Vector3(0,-.48,side*.59),Vector3(.36,.32,.38))
		elif role=="书吏":
			piece(actor,box,"hair",Vector3(0,1.69,0),Vector3(.19,.16,.16))
			piece(arms[1],box,"reed",Vector3(.02,-.44,-.09),Vector3(.15,.22,.055))
		if role=="更夫":
			duty_lantern=piece(arms[0],box,"hemp",Vector3(0,-.62,-.08),Vector3(.16,.23,.16))
			var glow:=StandardMaterial3D.new()
			glow.emission_enabled=true
			glow.emission=Color("#ffa553")
			duty_lantern.material_override=glow
			var wick := OmniLight3D.new()
			wick.light_color = Color("#ffc379")
			wick.light_energy = 1.5
			wick.omni_range = 4.8
			wick.omni_attenuation = 1.3
			wick.distance_fade_enabled = true
			wick.distance_fade_begin = 35.
			wick.distance_fade_length = 12.
			duty_lantern.add_child(wick)
		var meal: MeshInstance3D
		var gets_seat := role=="长者" or (dependent.is_empty() and i%3==0)
		if gets_seat:
			meal = piece(arms[0],supper_bowl,"reed",Vector3(-.02,-.50,-.05),Vector3.ONE)
			piece(meal,ball,"hemp",Vector3(0,.048,0),Vector3(.21,.028,.21))
			meal.top_level = true
		var bundle: Node3D
		if dependent.is_empty() and (role == "摊主" or i%3 == 1):
			bundle = piece(arms[1],box,"hemp",Vector3(0,-.46,-.04),Vector3(.38,.15,.23))
			piece(bundle,box,"sash",Vector3.ZERO,Vector3(.10,1.035,1.035))
			bundle.top_level = true
		if role == "农人":
			actor.set_meta("field_tool",field_tools(arms[1]))
		people.append([actor,route[1],route[2],legs,arms,role])
		street_evening.add_person(people.back(),meal,bundle,shoulder_load,threshold)
		if not dependent.is_empty(): street_evening.set_family_day(street_evening.routines.back(),dependent)
		if not worker.is_empty():
			var routine: Dictionary = street_evening.routines.back()
			routine.worker_id = worker.id
			routine.field_lane = route[1].z - preload("res://atlas/district_farmsteads.gd").center_of(worker.plot).y
			routine.assigned_plot = worker.plot
		if gets_seat and not porches.is_empty():
			var routine: Dictionary = street_evening.routines.back()
			var stool := Node3D.new()
			add_child(stool)
			stool.transform = routine.home
			stool.position = routine.seat
			stool.position.y = land.height_at(stool.position.x,stool.position.z)
			piece(stool,box,"reed",Vector3(0,.34,0),Vector3(.53,.085,.35))
			for side in [-1.,1.]:
				piece(stool,box,"sash",Vector3(side*.17,.16,0),Vector3(.087,.32,.28))
	animate(0.)
	# The first real frame samples the clock of the district being entered.
	street_evening.last_time = -1.

func work_route(i:int,rank:int)->Array:
	if i in [2,5]:
		var plot: Vector2 = preload("res://atlas/disaster_scenery.gd").MILLET_PLOT
		var row_z := plot.y + (-3. if i == 2 else 3.)
		return ["农人",Vector3(plot.x-8.,0,row_z),Vector3(plot.x+8.,0,row_z)]
	match i:
		0:
			return ["脚夫",Vector3(1.5,0,40),Vector3(1.5,0,3.5)]
		1:
			return ["摊主",Vector3(11.,0,-.65),Vector3(11.,0,-.65)]
		3:
			return ["行商",Vector3(5.2,0,4.5),Vector3(25.,0,4.5)]
		4:
			return ["更夫",Vector3(1.1,0,-22.),Vector3(1.1,0,39.)]
		6:
			var bank:float=land.river_x(-65.)-43.
			return ["渡工",Vector3(bank,0,-65.),Vector3(bank-27.,0,-65.)]
		7:
			if rank >= Places.Rank.COUNTY:
				return ["书吏",Vector3(1.1,0,-22.),Vector3(1.1,0,-2.6)]
	var lane := (i%4)*1.16-2.
	if i%3==0:
		return ["脚夫",Vector3(lane,0,47.),Vector3(lane,0,-12.)]
	if i%3==1:
		return ["行商",Vector3(-27.,0,4.1+lane*.52),Vector3(21.,0,4.1+lane*.52)]
	return ["乡人",Vector3(lane,0,-15.),Vector3(lane,0,27.)]

func animate(t:float,hour:float=10.)->void:
	if village_world != null:
		_present_village(t)
		return
	var camera:=get_viewport().get_camera_3d() if is_inside_tree() else null
	street_evening.present(t,hour,on_shift,land,camera,duty_lantern)


func _present_village(t: float) -> void:
	village_street.present(self,t)

func picked_resident(camera: Camera3D, screen: Vector2) -> String:
	if village_world == null: return ""
	var start := camera.project_ray_origin(screen)
	var end := start + camera.project_ray_normal(screen)*220.
	# A house wall intercepts the same ray, so a player cannot select through a building.
	var ray := PhysicsRayQueryParameters3D.create(start,end,1 | 8)
	ray.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not hit.collider.has_meta("person_id"):
		return ""
	return hit.collider.get_meta("person_id")
