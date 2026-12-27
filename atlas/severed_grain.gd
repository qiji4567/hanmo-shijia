extends MeshInstance3D
## Short-lived sheaf held at the gathering palm. The two ends are simulated
## in plot coordinates, so streaming or moving the parent keeps it grounded.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const STEP=1./90.
static var shapes:Dictionary={}
var worker
var base:=Vector3.ZERO
var tip:=Vector3.ZERO
var start:=Vector3.ZERO
var speed:=Vector3.ZERO
var spin:=Vector3.ZERO
var span:=.48
var soil:=0.
var age:=0.
var free_age:=0.
var resting:=false
var angle:=0.

static func shape(rice:bool)->ArrayMesh:
	if shapes.has(rice):return shapes[rice]
	var b=Builder.new()
	var straw=Color("b89950")
	b.tube(Vector3.ZERO,Vector3.UP,.005,.003,straw,6)
	var leaf=Vector3(0.,.41,.069)
	b.tri(Vector3.UP*.21,leaf-Vector3.RIGHT*.009,leaf+Vector3.RIGHT*.009,straw)
	b.tri(leaf-Vector3.RIGHT*.009,leaf+Vector3.RIGHT*.009,Vector3(-.012,.48,.143),straw)
	for j in (4 if rice else 1):
		var scale_y=.66 if rice else 1.
		var p=Vector3.UP*(1.-j*.046)
		var axis=Vector3.RIGHT.rotated(Vector3.UP,(j-1.5)*.69 if rice else 0.)
		for i in 10:
			var u=(i+1)/10.
			var q=Vector3.UP*(1.-j*.046+(.039*u-.365*u*u)*scale_y)+axis*.118*u*(2.-u)
			var radius=(.009 if rice else .017)*(.54+.46*sin(PI*u))
			b.tube(p,q,radius,radius*.74,Color("edc264") if i%2 else Color("c28e3d"),5)
			p=q
	var result=b.finish()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.87
	result.surface_set_material(0,mat)
	shapes[rice]=result
	return result

func begin(body,root:Vector3,cut:Vector3,height:float,rice:bool,seed_value:int):
	worker=body
	soil=root.y+.013
	span=clampf(height-(cut.y-root.y),.19,.79)
	angle=seed_value*2.39996
	start=Vector3(root.x,cut.y,root.z)
	base=start
	tip=base+Vector3.UP*span
	mesh=shape(rice)
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end=17.
	apply_pose()

func apply_pose():
	var axis=base.direction_to(tip)
	if axis.length_squared()<.99:return
	var orient=Basis(Quaternion(Vector3.UP,axis))*Basis(Vector3.UP,angle)
	transform=Transform3D(orient.scaled_local(Vector3(1.,span,1.)),base)

func _process(dt:float):
	if dt<=0.:return
	age+=dt
	if is_instance_valid(worker) and worker.is_visible_in_tree() and worker.activity=="reap" and worker.gather_grip>.47 and age<1.36:
		var hand=get_parent_node_3d().to_local(worker.palm(1))
		var axes=get_parent_node_3d().global_basis.inverse()*worker.global_basis.orthonormalized()
		var up=(axes*Vector3(.29+.12*cos(angle),1.,.59+.19*sin(angle))).normalized()
		var lift=smoothstep(0.,.207,age)
		var target=start.lerp(hand-up*span*.54,lift)
		speed=speed.lerp(((target-base)/dt).limit_length(1.36),1.-exp(-dt*16.))
		base=target
		tip=base+Vector3.UP.slerp(up,lift)*span
		spin=axes.x*1.72+Vector3(.12*cos(angle),0,.12*sin(angle))
	else:
		if worker!=null:
			speed=speed*.38+spin*.39
			worker=null
		free_age+=dt
		var remaining=minf(.12,dt)
		while remaining>.0001:
			var step=minf(STEP,remaining)
			fall(step)
			remaining-=step
		if free_age>1.15 and maxf(base.y,tip.y)<soil+.06:
			resting=true
			set_process(false)
	apply_pose()

func fall(dt:float):
	var a=base
	var b=tip
	speed.y-=9.81*dt
	speed*=exp(-dt*.68)
	spin*=exp(-dt*1.38)
	base+=(speed-spin*.5)*dt
	tip+=(speed+spin*.5)*dt
	for i in 4:
		var correction=(base.distance_to(tip)-span)*.5*base.direction_to(tip)
		base+=correction
		tip-=correction
		base.y=maxf(soil,base.y)
		tip.y=maxf(soil+.014,tip.y)
	var va=(base-a)/dt
	var vb=(tip-b)/dt
	if base.y<=soil+.0001:va*=.69
	if tip.y<=soil+.0141:vb*=.69
	speed=(va+vb)*.5
	spin=vb-va
