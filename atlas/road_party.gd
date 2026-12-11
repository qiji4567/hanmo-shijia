extends Node3D

# Shared by the national-route drilldown and the district gate. Forward is +Z.
const People = preload("res://atlas/country_life.gd")
const Builder = preload("res://atlas/local_mesh_builder.gd")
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

static func _equid(donkey:bool) -> ArrayMesh:
	var b = Builder.new()
	var hide := Color("#9b917c") if donkey else Color("#8b5440")
	var dark := Color("#544c42") if donkey else Color("#4b342d")
	b.ellipsoid(Vector3(0,1.17,0),Vector3(.31,.38,.81),hide)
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
	for x in [-.085,.085]:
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
	_piece(tack,shapes[kind])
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
	if neck:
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
