extends Node3D
## Hand-held shuttle and linen being drawn out for inspection.
## Only the household simulation consumes hemp or pays a wage.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const GRIP=Vector3(.032,-.09,0.)
const PINCH=Vector3(-.061,-.077,.027)
const EXIT=Vector3(.175,.008,0.)
const N=12
static var wood:ArrayMesh
var tool=MeshInstance3D.new()
var yarn=MultiMeshInstance3D.new()
var tip:=Vector3.ZERO
var end:=Vector3.ZERO
var sag:=.0
var velocity:=.0

static func make_tool():
	if wood:return wood
	var b=Builder.new()
	var lacquer=Color("72361b")
	var light=Color("c27b38")
	var gold=Color("e7b260")
	b.loft([Vector4(-.096,0.,.001,.001),Vector4(-.076,0.,.01,.012),
		Vector4(-.044,0.,.015,.017),Vector4(.044,0.,.015,.017),
		Vector4(.058,0.,.013,.019)],light,lacquer,14)
	b.loft([Vector4(.146,0.,.013,.019),Vector4(.167,0.,.013,.017),
		Vector4(.189,.003,.009,.012),Vector4(.211,.01,.001,.001)],light,lacquer,14)
	for side in [-1.,1.]:
		var z=side*.018
		b.tube(Vector3(.051,0.,z),Vector3(.157,0.,z),.005,.005,light,10)
		b.tube(Vector3(.052,.004,z),Vector3(.156,.004,z),.001,.001,gold)
	for x in [-.049,.043,.157]:
		b.tube(Vector3.RIGHT*x,Vector3.RIGHT*(x+.004),.0175,.0175,gold,16)
	b.tube(Vector3(.048,0.,0.),Vector3(.159,0.,0.),.004,.004,lacquer)
	for i in 29:
		var x=.061+i*.0028
		var r=.011+.003*sin(PI*i/28.)
		var tint=Color("e0c598").lerp(Color("fff0c9"),.5+.5*cos(i*2.3))
		b.tube(Vector3(x,0.,0.),Vector3(x+.00286,0.,0.),r,r*.968,tint,14)
	b.tube(Vector3(.13,.013,0.),EXIT,.0016,.0016,Color("fff0ce"))
	b.ellipsoid(EXIT,Vector3(.004,.004,.004),gold)
	wood=b.finish()
	return wood

func _ready():
	tool.mesh=make_tool()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.62
	tool.material_override=mat
	add_child(tool)
	var thread=CylinderMesh.new()
	thread.radial_segments=6
	thread.rings=0
	thread.height=1.
	thread.top_radius=.00155
	thread.bottom_radius=.00155
	var fiber=StandardMaterial3D.new()
	fiber.albedo_color=Color("ffe6b6")
	thread.material=fiber
	yarn.multimesh=MultiMesh.new()
	yarn.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	yarn.multimesh.mesh=thread
	yarn.multimesh.instance_count=N
	add_child(yarn)

static func draw(t:float):
	var u=fposmod(t,4.35)
	return smoothstep(.37,1.75,u)*(1.-smoothstep(2.6,3.91,u))

static func axes(j:int,t:float)->Basis:
	var pull=draw(t)
	if j==0:
		return Basis(Vector3.UP,Vector3.FORWARD,Vector3.LEFT).rotated(Vector3.BACK,.27-.38*pull).rotated(Vector3.RIGHT,.12*sin(t*TAU/4.35))
	return Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP).rotated(Vector3.UP,.48-.31*pull)

static func pinch(rig,blend:float):
	# Oppose thumb and index. Solve both phalanges in the palm plane.
	for i in [3,4]:
		var k=rig.digit_base(1,i)
		var base=rig.knuckle(i,1)
		var goal=PINCH+Vector3.UP*(.007 if i==4 else -.007)
		var d=Vector2(goal.x-base.x,goal.y-base.y)
		var a=rig.FINGER_LENGTH[i]*.52
		var b=rig.FINGER_LENGTH[i]*.48
		var elbow=acos(clampf((d.length_squared()-a*a-b*b)/(2.*a*b),-1.,1.))*(1. if i==4 else -1.)
		var first=atan2(d.x,-d.y)-atan2(b*sin(elbow),a+b*cos(elbow))
		for joint in 2:
			var q=Quaternion(Vector3.BACK,first if joint==0 else elbow)
			rig.set_bone_pose_rotation(k+joint,rig.get_bone_pose_rotation(k+joint).slerp(q,blend))

static func finger(rig,i:int)->Vector3:
	return rig.get_bone_global_pose(rig.digit_base(1,i)+1)*(Vector3.DOWN*rig.FINGER_LENGTH[i]*.48)

func follow(body,dt:float):
	var rig=body.rig
	var wrist=rig.get_bone_global_pose(body.limbs[0]+3)
	tool.transform=Transform3D(Basis(-wrist.basis.z,wrist.basis.x,-wrist.basis.y),wrist*GRIP)
	tip=tool.transform*EXIT
	end=(finger(rig,3)+finger(rig,4))*.5
	var slack=.006+.056*(1.-smoothstep(.074,.344,tip.distance_to(end)))
	if dt>.14 or dt<=0. or not visible:
		sag=slack
		velocity=0.
	else:
		var count=ceili(dt*90.)
		for i in count:
			velocity+=((slack-sag)*164.-velocity*16.)*dt/count
			sag+=velocity*dt/count
	show()
	var p=tip
	for i in N:
		var u=(i+1.)/N
		var q=tip.lerp(end,u)+Vector3.DOWN*sag*4.*u*(1.-u)
		var chord=q-p
		var y=chord.normalized()
		var x=y.cross(Vector3.BACK if absf(y.z)<.92 else Vector3.UP).normalized()
		yarn.multimesh.set_instance_transform(i,Transform3D(Basis(x,chord+y*.0004,x.cross(y)),(p+q)*.5))
		p=q
