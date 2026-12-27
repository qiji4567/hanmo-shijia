extends RefCounted
## Two reusable, bevelled meshes. Dimensions match the foot of MealBowl
## and the existing navigation clearance around an occupied place.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const Timber=preload("res://atlas/cart_running_gear.gd")
const LACQUER=Color("#682e20")
const FOOT=Color("#492e22")
const HARDWOOD=Color("#784127")
const GRAIN=Color("#a86a3b")
const BRASS=Color("#c3934f")
const REED=Color("#c69c5f")
const HEIGHT=.656
const CUSHION=.387
static var stool_mesh:ArrayMesh
static var table_mesh:ArrayMesh
static var material:ShaderMaterial

static func plank(b,p,size,dye):
	Timber.board(b,p,size,dye)

static func frame(b,w:float,d:float,h:float,table:bool):
	var body=LACQUER if table else HARDWOOD
	var x=w*.5-.046
	var z=d*.5-.043
	for side in [-1.,1.]:
		plank(b,Vector3(side*x,.021,0.),Vector3(.053,.042,d-.029),FOOT)
		plank(b,Vector3(side*x,.047,0.),Vector3(.041,.012,d-.057),body)
		plank(b,Vector3(side*x,h-.032,0.),Vector3(.026,.055,d-.055),body)
		plank(b,Vector3(0.,h-.029,z*side),Vector3(x*2.,.057,.024),body)
		plank(b,Vector3(0.,h-.05,z*side),Vector3(x*2.-.04,.006,.027),GRAIN)
		for end in [-1.,1.]:
			var corner=Vector3(side*x,0.,end*z)
			plank(b,corner+Vector3.UP*(h+.04)*.5,Vector3(.041,h-.037,.042),body)
			plank(b,corner+Vector3.UP*.062,Vector3(.043,.012,.044),GRAIN)
			var pin=corner+Vector3.UP*(h-.025)+Vector3.BACK*.021*end
			b.ellipsoid(pin,Vector3(.005,.005,.002),BRASS,6)
		plank(b,Vector3(side*x,h*.35,0.),Vector3(.029,.033,2.*z),HARDWOOD)
	plank(b,Vector3(0.,h*.35,0.),Vector3(2.*x+.05,.027,.028),body)

static func prepare():
	if table_mesh:return
	material=ShaderMaterial.new()
	material.shader=preload("res://atlas/cart_wood.gdshader")
	material.set_shader_parameter("wood",preload("res://atlas/surfaces/brown_planks_03.jpg"))
	var b=Builder.new()
	frame(b,.432,.302,.617,true)
	plank(b,Vector3(0.,.63,0.),Vector3(.432,.026,.302),LACQUER)
	for i in 3:
		plank(b,Vector3(0.,.6495,(i-1)*.087),Vector3(.39,.013,.086),GRAIN.lightened(.025*i))
	for side in [-1.,1.]:
		plank(b,Vector3(0.,.651,side*.14),Vector3(.432,.018,.022),LACQUER)
		plank(b,Vector3(side*.205,.651,0.),Vector3(.022,.018,.259),LACQUER)
		plank(b,Vector3(0.,.628,side*.151),Vector3(.42,.004,.002),BRASS)
	table_mesh=b.finish()
	b=Builder.new()
	frame(b,.49,.325,.335,false)
	plank(b,Vector3(0.,.351,0.),Vector3(.49,.032,.325),HARDWOOD)
	for side in [-1.,1.]:
		plank(b,Vector3(side*.22,.373,0.),Vector3(.05,.016,.325),GRAIN)
		plank(b,Vector3(0.,.373,side*.141),Vector3(.394,.016,.043),GRAIN)
	# Bound reed slats turn over the edges of the seat rails.
	for i in 18:
		var x=(i-8.5)*.0215
		plank(b,Vector3(x,.377,0.),Vector3(.0205,.02,.239),REED.darkened(.068*(i%3)))
	for side in [-1.,1.]:
		b.tube(Vector3(-.195,.386,side*.104),Vector3(.195,.386,side*.104),.003,.003,FOOT,6)
	stool_mesh=b.finish()

static func attach(node:Node3D,table:bool):
	prepare()
	var wood=MeshInstance3D.new()
	wood.name="食案" if table else "矮凳"
	wood.mesh=table_mesh if table else stool_mesh
	wood.material_override=material
	wood.visibility_range_end=112.
	node.add_child(wood)

static func set_place(parent,r:Dictionary,land,angle:float,height:float,table:bool):
	var base:Transform3D=r.home.rotated_local(Vector3.UP,angle)
	base.origin=r.seat
	var stool=Node3D.new()
	parent.add_child(stool)
	stool.transform=base.translated_local(Vector3(0.,0.,-.223))
	stool.position.y=land.height_at(stool.position.x,stool.position.z)
	stool.scale=Vector3(1.,height,1.)
	attach(stool,false)
	r.stool=stool
	if not table:return
	var stand=Node3D.new()
	parent.add_child(stand)
	stand.transform=base.translated_local(Vector3(0.,0.,.531))
	stand.position.y=land.height_at(stand.position.x,stand.position.z)
	stand.scale=Vector3(1.,height,1.)
	attach(stand,true)
	r.stand=stand
	r.dish_spot=stand.position+Vector3.UP*(HEIGHT*height+.039)
