extends Node3D
## A market measuring tray, attached to the two palms of the registered
## shopkeeper. Its contents illustrate the work and never change stock.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const R=.2174
const PALM_SPAN=.446
const COUNT=52
static var tray_mesh:ArrayMesh
static var grain_mesh:ArrayMesh
var grain=MeshInstance3D.new()
var previous:=Vector3.INF
var speed:=Vector3.ZERO
var slide:=Vector3.ZERO
var drift:=Vector3.ZERO

static func rim(i:int,radius:float,h:float)->Vector3:
	var a=TAU*i/COUNT
	return Vector3(sin(a)*radius,h,cos(a)*radius)

static func prepare():
	if tray_mesh:return
	var b=Builder.new()
	for i in COUNT:
		for row in 6:
			var a=rim(i,.155+.0104*row,.009*row)
			var c=rim(i+1,.155+.0104*row,.009*row)
			var d=rim(i,.1654+.0104*row,.009*(row+1))
			var e=rim(i+1,.1654+.0104*row,.009*(row+1))
			var color=Color("#bd8342") if (i+row)%2==0 else Color("#967045")
			b.tri(a,c,d,color)
			b.tri(c,e,d,color)
			if row==0:b.tri(Vector3.ZERO,c,a,Color("#8d552a"))
			if row==5:b.tube(d,e,.006,.006,Color("#6a3f23"),6)
		if i%2==0:b.tube(rim(i,.156,-.002),rim(i,R,.059),.003,.003,Color("#e7b778"),4)
	tray_mesh=b.finish()
	b=Builder.new()
	b.ellipsoid(Vector3.UP*.016,Vector3(.16,.018,.16),Color("#c58836"),24)
	for i in 340:
		var a=i*2.399963
		var r=sqrt((i+.5)/340.)
		var p=Vector3(cos(a)*r*.155,.017+.017*sqrt(1.-r*r),sin(a)*r*.155)
		var shade=Color("#b77b27").lerp(Color("#ffdb89"),.5+.5*sin(i*71.3))
		b.ellipsoid(p,Vector3(.005,.0035,.007),shade,4)
	grain_mesh=b.finish()

func _ready():
	prepare()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.albedo_color=Color(.52,.44,.37)
	mat.roughness=.94
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var mesh=MeshInstance3D.new()
	mesh.mesh=tray_mesh
	mesh.material_override=mat
	add_child(mesh)
	grain.mesh=grain_mesh
	grain.material_override=mat
	add_child(grain)

func follow(body,dt:float):
	var l=body.to_local(body.palm(0))
	var r=body.to_local(body.palm(1))
	var span:Vector3=r-l
	var x=span.normalized()
	if span.length()<.24 or absf(x.y)>.85:
		body.release_tray()
		hide()
		previous=Vector3.INF
		return
	show()
	var z=x.cross(Vector3.UP).normalized()
	var axes=Basis(x,z.cross(x),z).rotated(x,body.tray_tilt)
	var center:Vector3=(l+r)*.5-axes.y*.022
	transform=Transform3D(axes.scaled_local(Vector3(clampf(span.length()/PALM_SPAN,.92,1.08),1.,1.)),center)
	body.cradle_tray(transform)
	if previous==Vector3.INF or dt>.14:
		previous=center
		speed=Vector3.ZERO
		slide=Vector3.ZERO
		drift=Vector3.ZERO
	if dt<=0. or dt>.14:return
	var v=(center-previous)/dt
	var accel=axes.inverse()*(Vector3.DOWN*9.81+(speed-v)/dt)
	speed=v
	previous=center
	accel.y=0.
	var steps=ceili(dt*90.)
	var h=dt/steps
	for i in steps:
		slide+=(accel.limit_length(5.)*.39-134.*drift-15.*slide)*h
		drift=(drift+slide*h).limit_length(.016)
	grain.position=drift
