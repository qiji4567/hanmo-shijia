extends Node3D
## The two suspended baskets follow separate moving ends of a shoulder pole.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const REST=Vector3(-.16,1.38,0.)
const ARM=.476
const TWINE=Color("#865431")
const WICKER=Color("#b1814b")
static var basket:ArrayMesh
static var textile_basket:ArrayMesh
static var shaft:ArrayMesh
static var material:StandardMaterial3D
var hooks=[]
var ends=[Vector3.INF,Vector3.INF]
var last=[Vector3.INF,Vector3.INF]
var velocity=[Vector3.ZERO,Vector3.ZERO]
var time:=-INF

static func ring(b,h,r,rim,tint):
	for k in 28:
		var u=Vector3.RIGHT.rotated(Vector3.UP,k*TAU/28.)
		var v=Vector3.RIGHT.rotated(Vector3.UP,(k+1)*TAU/28.)
		b.tube(Vector3.UP*h+r*u,Vector3.UP*h+r*v,rim,rim,tint,5)

static func prepare():
	if shaft:return
	material=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.roughness=.86
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var b=Builder.new()
	b.tube(Vector3.FORWARD*.695,Vector3.BACK*.695,.021,.020,Color("#bc8e55"),14)
	for side in [-1.,1.]:
		var tip=Vector3.BACK*side
		b.ellipsoid(tip*.694,Vector3(.021,.021,.006),TWINE)
		for t in [.11,.49,.624]:
			b.tube(tip*(t-.004),tip*(t+.004),.022,.023,Color("#755634"),12)
		for i in 6:
			var z=.573+.007*i
			b.tube(tip*z,tip*(z+.006),.028,.026,TWINE.lightened(.04*(i%2)),12)
	shaft=b.finish()
	basket=woven(false)

static func woven(textile:bool):
	var b=Builder.new()
	for j in 4:
		var u=Vector3.RIGHT.rotated(Vector3.UP,(j+.5)*TAU/4.)
		b.tube(Vector3.ZERO,u*.188-Vector3.UP*.355,.006,.006,TWINE)
		b.tube(u*.188-Vector3.UP*.355,u*.168-Vector3.UP*.447,.006,.006,TWINE)
	for k in 28:
		var a=Vector3.RIGHT.rotated(Vector3.UP,k*TAU/28.)
		var v=Vector3.RIGHT.rotated(Vector3.UP,(k+1)*TAU/28.)
		b.tube(a*.119-Vector3.UP*.615,a*.18-Vector3.UP*.355,.005,.006,TWINE,5)
		for j in 14:
			var bottom=-.611+.018*j
			var r=.12+.0043*j
			var p=Vector3.UP*bottom
			var q=p+Vector3.UP*.018
			var shade=WICKER.lightened(.055+.048*cos(2.*j)).darkened(.112*((j+k)%2))
			var shift=.003 if (j+k)%2 else -.003
			var lo=p+a*(r+shift)
			var hi=q+a*(r+.0043+shift)
			var far_lo=p+v*(r-shift)
			var far_hi=q+v*(r+.0043-shift)
			b.tri(lo,hi,far_lo,shade)
			b.tri(hi,far_hi,far_lo,shade)
	ring(b,-.61,.12,.009,TWINE)
	ring(b,-.364,.181,.01,TWINE)
	ring(b,-.35,.182,.007,WICKER)
	b.ellipsoid(Vector3(0.,-.608,0.),Vector3(.122,.014,.122),TWINE)
	if textile:
		# Four tied bolts per basket. The roll ends, selvedges and twine
		# share one batched mesh with the wicker under the cargo.
		for i in 4:
			var a=TAU*i/4.
			var radial=Vector3(cos(a),0.,sin(a))
			var foot=radial*.072+Vector3.DOWN*.56
			var top=radial*.077+Vector3.DOWN*[.218,.246,.23,.263][i]
			var axis=(top-foot).normalized()
			var dye=[Color("#365e71"),Color("#af6144"),Color("#e3cba1"),Color("#597868")][i]
			b.tube(foot,top,.048,.049,dye,18)
			for distance in [.011,.020,.113]:
				var line=top-axis*distance
				b.tube(line,line+axis*.004,.050,.050,Color("#debf80") if distance<.03 else TWINE,18)
			for j in 8:
				var center=top+axis*(.0005*j)
				b.tube(center,center+.0005*axis,.049-.006*j,.043-.006*j,dye.darkened(.23*(j%2)),18)
			b.ellipsoid(top,Vector3.ONE*.009,TWINE)
		return b.finish()
	b.ellipsoid(Vector3(0.,-.401,0.),Vector3(.159,.119,.159),Color("#af9b76"),16)
	b.tube(Vector3.UP*-.32,Vector3.UP*-.24,.051,.039,Color("#b39e77"),12)
	ring(b,-.277,.046,.006,TWINE)
	b.ellipsoid(Vector3(0.,-.242,0.),Vector3(.042,.014,.041),Color("#968263"))
	return b.finish()

func cargo(product:String):
	if product==get_meta("product",""):return
	set_meta("product",product)
	var cloth=product in ["布匹","绢帛","麻布","布帛","绸缎"]
	if cloth and not textile_basket:textile_basket=woven(true)
	for hook in hooks:hook.mesh=textile_basket if cloth else basket

func part(shape,at):
	var m=MeshInstance3D.new()
	m.mesh=shape
	m.material_override=material
	m.position=at
	add_child(m)
	return m

func _ready():
	prepare()
	position=REST
	part(shaft,Vector3.ZERO)
	for side in [-1.,1.]:
		hooks.append(part(basket,Vector3.BACK*side*.59))

func update(t:float,unload_time:float=-1.):
	var dt=t-time
	time=t
	if dt==0.:return
	var length=ARM*global_basis.y.length()
	var forward=global_basis.z.normalized()
	for j in 2:
		var root:Vector3=hooks[j].global_position
		if dt<=0. or dt>.16 or not last[j].is_finite() or last[j].distance_to(root)>.43:
			ends[j]=root+Vector3.DOWN*length
			velocity[j]=Vector3.ZERO
		else:
			var steps=ceili(dt*120.)
			var h=dt/steps
			var rate=(root-last[j])/dt
			for k in steps:
				var anchor=last[j]+rate*(k+1)*h
				var v=rate+(velocity[j]-rate)*exp(-3.9*h)+Vector3.DOWN*9.81*h
				var delta=ends[j]+v*h-anchor
				var radial=delta.normalized()*length
				var tilt=Vector3(radial.x,0.,radial.z).limit_length(length*.34)
				var dir=(tilt-Vector3.UP*sqrt(maxf(.0001,length*length-tilt.length_squared()))).normalized()
				var next=anchor+length*dir
				velocity[j]=(next-ends[j])/h
				ends[j]=next
		if unload_time>2.22:
			var weight=smoothstep(2.22,2.49,unload_time)
			var swing:Vector3=(ends[j]-root).normalized().slerp(Vector3.DOWN,weight)
			ends[j]=root+swing*length
			velocity[j]*=1.-weight
		var up:Vector3=ends[j].direction_to(root)
		var right=up.cross(forward).normalized()
		hooks[j].global_basis=Basis(right,up,right.cross(up))*global_basis.y.length()
		last[j]=root
