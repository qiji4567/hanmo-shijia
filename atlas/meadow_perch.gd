extends RefCounted
## The same displacement drives the visible perch and the talons on it.
var bark:=ShaderMaterial.new()
var leaves:=ShaderMaterial.new()
var hinge:=0.
var speed:=0.
var wind:=Vector2.ZERO
var snow:=0.
var high:=Vector3.ZERO
var hedge:=Vector3.ZERO
var sprays:=SurfaceTool.new()

func _init():
	bark.shader=preload("res://atlas/perch_branch.gdshader")
	bark.set_shader_parameter("bark",preload("res://luoyang/bark_willow_Diffuse.jpg"))
	leaves=bark.duplicate()
	leaves.set_shader_parameter("foliage",true)
	sprays.begin(Mesh.PRIMITIVE_TRIANGLES)

func weather(air:Vector2,wet:float,load_snow:float,tint:Color):
	wind=air
	snow=load_snow
	for mat in [bark,leaves]:
		mat.set_shader_parameter("wind",air)
		mat.set_shader_parameter("moisture",wet)
		mat.set_shader_parameter("frost",snow)
	leaves.set_shader_parameter("canopy",tint)

func advance(t:float,dt:float,occupied:bool):
	var target:=-.034 if occupied else 0.
	target-=snow*.013
	# Integrate in short steps even at low rendering rates.
	if dt<=0. or dt>.5:
		hinge=target
		speed=0.
	else:
		var steps:=ceili(dt*120.)
		var h:=dt/steps
		for i in steps:
			speed+=((target-hinge)*271.-speed*9.8)*h
			hinge+=speed*h
	var gust:=.70+.37*sin(1.85*t+.47*sin(.87*t))+.16*sin(3.5*t)
	var air:=Vector3(wind.x,0.,wind.y).limit_length(9.)
	high=air*(.0038*gust)+Vector3.UP*hinge
	hedge=air*(.006*gust+.002*sin(t*3.1))*(1.-.55*snow)
	for mat in [bark,leaves]:
		mat.set_shader_parameter("perch_move",high)
		mat.set_shader_parameter("hedge_move",hedge)

func point(p:Vector3,u:float,v:float,tint:Color):
	sprays.set_uv(Vector2(u,v))
	sprays.set_color(tint)
	sprays.add_vertex(p)

func leaf(root:Vector3,blade:Vector3,width:Vector3,tint:Color):
	var prev:=root
	var w:=width*.04
	var last:=0.
	for t:float in [.31,.65,.86,1.]:
		var centre:=root+blade*t+Vector3.UP*.014*sin(t*PI)
		var span:=width*(.02+.84*sin(PI*t))
		point(prev-w,last,-1.,tint)
		point(prev+w,last,1.,tint)
		point(centre-span,t,-1.,tint)
		point(centre-span,t,-1.,tint)
		point(prev+w,last,1.,tint)
		point(centre+span,t,1.,tint)
		prev=centre
		w=span
		last=t

func crown(wood,perch:Vector3):
	# Curve the branch around the foot contact, keeping its height under
	# the two claws consistent across the central six centimetres.
	var start:=perch-Vector3.UP*.115
	var last:=start
	var thick:=.023
	for i in range(1,11):
		var u:=i/10.
		var p:=start+Vector3(.44*u,.041*u*u+.007*sin(9.*u),.042*u*u)
		var radius:=lerpf(.023,.004,u)
		wood.tube(last,p,thick,radius,12)
		if i in [5,8,10]:
			var end:=p+Vector3(.05,.06+.011*i,-.20+.009*i)
			wood.tube(p,end,.007,.0018,7)
			for k in 7:
				var a:=k*2.4+i
				var blade:=Vector3(.06*cos(a),.011+.025*sin(a+.83),.044*sin(a))
				leaf(p.lerp(end,(k+.9)/8.),blade,blade.cross(Vector3.UP).normalized()*.018,Color("#728647"))
		thick=radius
		last=p
