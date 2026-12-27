extends MeshInstance3D
## A lidded carrier placed beside the field. The resting bowl is a child
## of this prop, independent of the departing worker's rendering range.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const Bowl=preload("res://atlas/meal_bowl.gd")
const SIDES=40
static var basket:ArrayMesh
static var wicker:StandardMaterial3D
var cup=MeshInstance3D.new()

static func edge(j:int,h:float,r:float)->Vector3:
	var a=TAU*j/SIDES
	return Vector3(r*cos(a),h,r*sin(a))

static func prepare():
	if basket!=null:return
	var b=Builder.new()
	for j in SIDES:
		for row in 16:
			var y=.012+row*.016
			var y1=y+.016
			var radius=.144+.016*sin(y*8.)
			var next=.144+.016*sin(y1*8.)
			var straw=Color("#b27a43").lerp(Color("#e6bb78"),.5+.38*sin(j*3.51+row*2.01))
			var over=.0028 if (j+row)%2==0 else 0.
			var p=edge(j,y,radius+over)
			var q=edge(j+1,y,radius+.0028-over)
			var r=edge(j,y1,next+over)
			var s=edge(j+1,y1,next+.0028-over)
			b.tri(p,q,r,straw)
			b.tri(q,s,r,straw)
		for h in [.019,.073,.212,.257,.275]:
			var radius=.146+.016*sin(h*8.)
			b.tube(edge(j,h,radius),edge(j+1,h,radius),.008,.008,Color("#623921"),6)
		var a=edge(j,.289,.164)
		var c=edge(j+1,.289,.164)
		b.tri(Vector3.UP*.289,a,c,Color("#c58149") if j%2==0 else Color("#bd804c"))
		b.tri(a,edge(j,.268,.164),c,Color("#8b4b2e"))
		b.tri(c,edge(j,.268,.164),edge(j+1,.268,.164),Color("#8b4b2e"))
		if j%5==0:
			for k in 5:
				var h=.012+.052*k
				b.tube(edge(j,h,.151+.016*sin(h*8.)),edge(j,h+.052,.151+.016*sin((h+.052)*8.)),.004,.004,Color("#734521"),5)
		if j%10==0:b.tube(edge(j,0.,.126),edge(j,.025,.126),.017,.017,Color("#603421"),6)
	basket=b.finish()
	wicker=StandardMaterial3D.new()
	wicker.cull_mode=BaseMaterial3D.CULL_DISABLED
	wicker.vertex_color_use_as_albedo=true
	wicker.albedo_color=Color(.54,.48,.42)
	wicker.roughness=.87

func _ready():
	prepare()
	mesh=basket
	material_override=wicker
	visibility_range_end=55.
	Bowl.prepare(false,true)
	cup.mesh=Bowl.models["empty"]
	cup.material_override=Bowl.glaze
	cup.position=Vector3.UP*.328
	cup.visibility_range_end=38.
	cup.hide()
	add_child(cup)
