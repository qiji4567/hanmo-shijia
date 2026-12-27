extends Node3D

# Shared by the national-route drilldown and the district gate. Forward is +Z.
const People = preload("res://atlas/country_life.gd")
const Builder = preload("res://atlas/local_mesh_builder.gd")
const DraftRig = preload("res://atlas/draft_rig.gd")
const WOOD := Color("#755635")
const LEATHER := Color("#473528")
static var shapes := {}
static var cargo_shapes := {}
var person_legs: Array[MeshInstance3D] = []
var person_arms: Array[MeshInstance3D] = []
var hooves: Array[MeshInstance3D] = []
var wheels: Array[MeshInstance3D] = []
var load_bags: MeshInstance3D
var capacity := 12
var neck: Node3D
var driver: Node3D
var detailed: Node3D
var clock:=0.
var stride_angle:=0.
var walking:=false
var draft: DraftRig
var far_animal: MeshInstance3D
var donkey := false
var draft_metres := 0.
var last_location:=Vector3.INF
var last_route_mark:=INF
var ground_metres:=0.
var draft_activity := ""
var coat_season:=0
var coat_wetness:=0.

func exposure(season:int,weather:Dictionary) -> void:
	coat_season=clampi(weather.get("foliage_season",season),0,3)
	coat_wetness=clampf(weather.get("wetness",0.),0.,1.)
	if draft and draft.visible:draft.weather_coat(coat_season,coat_wetness)

func _update_equid(dt:float, distance_squared:float) -> void:
	var cutoff := 39. if draft and draft.visible else 35.
	var near := distance_squared<cutoff*cutoff
	if near and not draft:
		draft = DraftRig.new()
		far_animal.get_parent().add_child(draft)
		draft.fit(donkey,fposmod(position.x*.47+position.z*1.83,TAU))
		draft.hide()
	if not draft: return
	var entering := near and not draft.visible
	if near!=draft.visible:
		draft.visible = near
		far_animal.visible = not near
		neck.visible = not near
		for hoof in hooves: hoof.visible = not near
	if near:
		if entering:draft.weather_coat(coat_season,coat_wetness)
		var travelled:=global_position.distance_to(last_location)
		var jump:=entering or travelled>4. or absf(draft_metres-last_route_mark)>4.
		if jump:
			ground_metres=draft_metres
		elif walking:
			# Regional projection and calendar kilometres have different
			# scales. A planted foot follows the displacement of the cart.
			ground_metres+=travelled if travelled>.00001 else draft_metres-last_route_mark
		last_route_mark=draft_metres
		last_location=global_position
		draft.pull(0. if jump else dt,ground_metres,walking,draft_activity,road_height)

func road_height(x:float,z:float)->float:
	var network=get_parent()
	if network.has_method("surface_y"):return network.surface_y(Vector2(x,z))
	if network.get("land")!=null:return network.land.height_at(x,z)+.05
	return global_position.y

func _process(dt:float):
	if not driver or not is_visible_in_tree(): return
	var camera=get_viewport().get_camera_3d()
	if camera==null:return
	if neck: _update_equid(dt,global_position.distance_squared_to(camera.global_position))
	var close=global_position.distance_squared_to(camera.global_position)<28.*28.
	if close and detailed==null:
		detailed=preload("res://luoyang/person.gd").new()
		add_child(detailed)
		var style=0 if neck else [1,3,4][posmod(roundi(position.z),3)]
		detailed.build(style,roundi(position.x*111.+position.z),false)
		detailed.position=driver.position
		detailed.ground_height=road_height
	driver.visible=not close
	if detailed==null:return
	detailed.visible=close
	if close:
		clock+=dt
		if neck:
			var here=detailed.global_position
			detailed.position.y=clampf(road_height(here.x,here.z)-global_position.y,-.3,.3)
		var step_angle=stride_angle/maxf(.1,detailed.global_basis.z.length())
		detailed.pose(clock,step_angle,1. if walking else 0.,0.,0.,Vector2(.57,0.) if neck else Vector2.ZERO)


static func _equid(donkey:bool) -> ArrayMesh:
	var b = Builder.new()
	var hide := Color("#9b917c") if donkey else Color("#8b5440")
	var dark := Color("#544c42") if donkey else Color("#4b342d")
	b.ellipsoid(Vector3(0,1.175,-.03),Vector3(.329,.398,.79),hide,24)
	b.ellipsoid(Vector3(0,1.283,-.474),Vector3(.326,.354,.351),hide,22)
	for side in [-1.,1.]:
		var x=side*.211
		b.ellipsoid(Vector3(x,1.094,-.476),Vector3(.137,.302,.238),hide,16)
		b.ellipsoid(Vector3(x,1.136,.436),Vector3(.132,.317,.194),hide,16)
		b.tube(Vector3(x,1.08,-.51),Vector3(x,.803,-.52),.116,.088,hide,14)
		b.tube(Vector3(x,1.12,.451),Vector3(x,.792,.486),.114,.081,hide,14)
		b.tube(Vector3(x*1.25,1.51,.475),Vector3(x*1.66,1.09,.253),.046,.05,LEATHER,12)
		b.tube(Vector3(x*1.66,1.09,.253),Vector3(x*1.32,.895,.48),.05,.034,LEATHER,12)
		b.ellipsoid(Vector3(x*1.71,1.10,.27),Vector3(.026,.038,.039),Color("#cea768"))
		for j in 3:
			b.tube(Vector3(x*1.54,1.31-j*.045,.343),Vector3(x*1.63,1.275-j*.045,.317),.014,.013,Color("#c49a55"))
	for i in 21:
		var dx=.055*sin(i*7.)
		b.tube(Vector3(dx,1.461,-.72),Vector3(dx*1.31,.48+.16*cos(i),-.94+.066*sin(i*.71)),.019,.005,dark)
	b.ellipsoid(Vector3(0,1.27,.45),Vector3(.29,.41,.40),hide)
	b.tube(Vector3(-.28,1.31,.60),Vector3(.28,1.31,.60),.036,.036,LEATHER)
	b.tube(Vector3(0,1.42,-.69),Vector3(0,.57,-.88),.081,.046,dark)
	return b.finish()

static func _head(donkey: bool) -> ArrayMesh:
	var b = Builder.new()
	var hide := Color("#9b917c") if donkey else Color("#8b5440")
	var dark := Color("#544c42") if donkey else Color("#4b342d")
	b.tube(Vector3(0,1.25,.42),Vector3(0,1.91,.79),.28,.13,hide)
	b.tube(Vector3(0,1.53,.42),Vector3(0,1.98,.78),.12,.078,dark)
	b.ellipsoid(Vector3(0,1.91,.83),Vector3(.145,.20,.20),hide)
	b.tube(Vector3(0,1.89,.90),Vector3(0,1.73,1.22),.14,.105,hide)
	b.ellipsoid(Vector3(0,1.73,1.22),Vector3(.117,.102,.10),dark)
	for j in 28:
		var u=j/27.
		var a=Vector3(0,1.519+.486*u,.377+.387*u)
		b.tube(a,a+Vector3(.071+.026*sin(5.*j),-.111-.078*sin(3.2*j),-.094),.047,.005,dark)
	b.tube(Vector3(-.114,1.771,1.142),Vector3(.114,1.771,1.142),.018,.018,LEATHER)
	for x in [-.085,.085]:
		b.ellipsoid(Vector3(x,1.749,1.282),Vector3(.027,.022,.019),Color("#281916"))
		b.ellipsoid(Vector3(x*1.717,1.961,.925),Vector3(.009,.009,.009),Color("#e8c891"))
		b.tube(Vector3(x*1.22,1.77,1.15),Vector3(x*3.01,1.29,.5),.011,.011,LEATHER)
		b.ellipsoid(Vector3(x*1.32,1.77,1.15),Vector3(.022,.025,.026),Color("#c89a57"))
		b.tube(Vector3(x,2.01,.78),Vector3(x*1.5,2.47 if donkey else 2.27,.72),.071,.011,hide)
		b.ellipsoid(Vector3(x*1.50,1.96,.91),Vector3(.026,.030,.030),LEATHER)
		b.tube(Vector3(x*1.3,1.97,.78),Vector3(x*1.20,1.77,1.15),.015,.018,LEATHER)
	return b.finish()

static func _make_shapes() -> void:
	if not shapes.is_empty(): return
	shapes["马车"] = _equid(false)
	shapes["驴车"] = _equid(true)
	shapes.horse_head = _head(false)
	shapes.donkey_head = _head(true)
	var b = Builder.new()
	b.tube(Vector3.ZERO,Vector3(0,-.45,-.025),.093,.058,Color("#72594b"))
	b.tube(Vector3(0,-.45,-.025),Vector3(0,-.82,.014),.060,.047,Color("#655044"))
	b.ellipsoid(Vector3(0,-.84,.035),Vector3(.073,.064,.095),LEATHER)
	shapes.leg = b.finish()
	b = Builder.new()
	for side in [-1.,1.]:
		b.tube(Vector3(side*.36,.99,.47),Vector3(side*.52,.53,-2.49),.037,.051,WOOD)
		for z in [-2.5,-1.25]:
			b.tube(Vector3(side*.52,.56,z),Vector3(side*.52,1.04,z),.034,.032,WOOD)
		b.tube(Vector3(side*.52,1.01,-2.51),Vector3(side*.52,1.01,-1.23),.031,.031,WOOD)
	for i in 9:
		var x := (i-4)*.121
		b.tube(Vector3(x,.59,-2.57),Vector3(x,.59,-1.18),.087,.087,WOOD,4)
	b.tube(Vector3(-.67,.39,-1.92),Vector3(.67,.39,-1.92),.058,.058,LEATHER)
	shapes.cart = b.finish()
	b = Builder.new()
	for z in [-1.49,-2.10]:
		for x in [-.23,.23]:
			b.ellipsoid(Vector3(x,.82,z),Vector3(.23,.21,.30),Color("#baa16d"))
			b.tube(Vector3(x,.94,z),Vector3(x,1.07,z),.073,.042,Color("#9c8457"))
	shapes.bags = b.finish()

# Packed goods share the cart bed, lash points and draw rig.
static func _freight_mesh(item: String,level: int) -> Mesh:
	if item not in ["竹材","陶器","麻布","生丝","干鱼"]: item = "袋装货"
	if item=="袋装货" and level==4: return shapes.bags
	var key := item+str(level)
	if cargo_shapes.has(key): return cargo_shapes[key]
	var b := Builder.new()
	match item:
		"竹材":
			for i in ceili(level*3.):
				var x := float(i%5-2)*.14
				var y := .74+floorf(i/5.)*.125
				b.tube(Vector3(x,y,-2.95),Vector3(x,y,-1.10),.074,.062,Color("#8d8d4c"))
				for z:float in [-2.65,-2.25,-1.85,-1.45]:
					b.tube(Vector3(x,y,z),Vector3(x,y,z+.025),.077,.077,Color("#625e35"))
		"陶器":
			for i in level:
				var x := -.24 if i%2==0 else .24
				var z := -2.21 if i<2 else -1.62
				var clay := Color("#9c6550")
				b.ellipsoid(Vector3(x,.90,z),Vector3(.21,.25,.22),clay)
				b.tube(Vector3(x,1.05,z),Vector3(x,1.19,z),.16,.10,clay)
				b.tube(Vector3(x,1.19,z),Vector3(x,1.21,z),.12,.12,clay)
				b.tube(Vector3(x,1.206,z),Vector3(x,1.215,z),.082,.082,Color("#45342a"))
		"麻布","生丝":
			var fiber := Color("#ba9c70") if item=="麻布" else Color("#e6d8a5")
			for i in ceili(level*1.5):
				var x := float(i%3-1)*.28
				var y := .79+floorf(i/3.)*.23
				b.tube(Vector3(x,y,-2.45),Vector3(x,y,-1.32),.145,.14,fiber,12)
				for z:float in [-2.22,-1.60]:
					b.tube(Vector3(x,y,z),Vector3(x,y,z+.04),.149,.146,Color("#775d43"))
		"干鱼":
			for i in ceili(level*2.75):
				var x := float(i%3-1)*.28
				var z := -2.37+floorf(i/3.)*.31
				b.ellipsoid(Vector3(x,.72,z),Vector3(.095,.052,.19),Color("#918169"))
				b.tube(Vector3(x,.72,z-.22),Vector3(x,.72,z-.13),.062,.023,Color("#79654d"))
		"袋装货":
			for i in level:
				var x := -.23 if i%2==0 else .23
				var z := -1.49 if i<2 else -2.10
				b.ellipsoid(Vector3(x,.82,z),Vector3(.23,.21,.30),Color("#baa16d"))
				b.tube(Vector3(x,.94,z),Vector3(x,1.07,z),.073,.042,Color("#9c8457"))
	cargo_shapes[key] = b.finish()
	return cargo_shapes[key]

func set_cargo(item: String,units := -1) -> void:
	if not load_bags: return
	load_bags.visible = not item.is_empty() and units!=0
	if load_bags.visible:
		var level := 4 if units<0 else clampi(ceili(4.*units/capacity),1,4)
		load_bags.mesh = _freight_mesh(item,level)

func _piece(parent:Node3D,mesh:Mesh,at:=Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = People.fabric
	parent.add_child(part)
	part.position = at
	return part

func build(kind:String) -> void:
	capacity = 24 if kind=="马车" else 12
	People.setup_models()
	_make_shapes()
	var human := Node3D.new()
	driver=human
	add_child(human)
	human.rotation.y = PI
	var job := People.Job.BUYER if kind=="行人" else People.Job.CARTER
	var torso := _piece(human,People.models[job],Vector3.UP*.84)
	for side in [-1.,1.]:
		person_legs.append(_piece(human,People.models.leg,Vector3(side*.091,.643,0)))
		person_arms.append(_piece(torso,People.models[job+5],Vector3(side*.205,.442,0)))
	if kind=="行人": return
	human.position = Vector3(.74,0,.43)
	var tack := Node3D.new()
	add_child(tack)
	if kind=="驴车": tack.scale = Vector3.ONE*.83
	donkey = kind=="驴车"
	far_animal = _piece(tack,shapes[kind])
	neck = Node3D.new()
	tack.add_child(neck)
	neck.position = Vector3(0,1.25,.42)
	_piece(neck,shapes.donkey_head if kind=="驴车" else shapes.horse_head,-neck.position)
	for z in [-.50,.49]:
		for x in [-.19,.19]:
			hooves.append(_piece(tack,shapes.leg,Vector3(x,.90,z)))
	_piece(tack,shapes.cart)
	load_bags = _piece(tack,shapes.bags)
	for side in [-1.,1.]:
		var wheel := _piece(tack,People.models.wheel,Vector3(side*.61,.39,-1.92))
		wheel.scale = Vector3.ONE*1.07
		wheels.append(wheel)

func pose(metres:float,moving:bool,loaded:bool,animal_activity: String = "") -> void:
	walking=moving
	stride_angle=metres*PI/.526
	if neck:
		draft_metres = metres
		draft_activity = animal_activity
		var dip := .90 if animal_activity in ["饮水","吃草料","嚼草歇脚","卸轭吃草"] else (.17 if animal_activity=="宿歇" else 0.)
		neck.rotation.x = dip
	var step := sin(metres*TAU/1.6)*.44 if moving else 0.
	for i in person_legs.size():
		person_legs[i].rotation.x = step if i==0 else -step
		person_arms[i].rotation.x = (-step if i==0 else step)*.65
	for i in hooves.size():
		hooves[i].rotation.x = step if i in [0,3] else -step
	for wheel in wheels: wheel.rotation.x = fmod(metres/.37,TAU)
	if load_bags: load_bags.visible = loaded
