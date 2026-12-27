extends Skeleton3D
## Small passerines and the sparrowhawk use the same topology. Their wing
## spans and elbow and wrist leverage differ. Positions are in sparrow metres.
const Builder=preload("res://atlas/local_mesh_builder.gd")
enum {BREAST,NECK,HEAD,TAIL,LEFT,WRIST_L,OUTER_L,RIGHT,WRIST_R,OUTER_R,FEET}
static var library:={}
var hawk:=false
var tuck:=0.
var spread:=0.
var mesh_node:=MeshInstance3D.new()
var strike:=0.
var wrist:=.047
var hand:=.067
var anchors:=PackedVector3Array()

func joint(label:String,parent:int,at:Vector3):
	var idx:=add_bone(label)
	anchors.append(at)
	if parent>=0:
		set_bone_parent(idx,parent)
		at-=anchors[parent]
	set_bone_rest(idx,Transform3D(Basis.IDENTITY,at))

func build(raptor:bool,mat:Material,parts:Callable):
	hawk=raptor
	if hawk:
		wrist=.058
		hand=.094
	joint("Breast",-1,Vector3(0,.001,0))
	joint("Neck",BREAST,Vector3(.002,.012,0))
	joint("Skull",NECK,Vector3(.027,.032,0))
	joint("Tail",BREAST,Vector3(-.031,.012,0))
	for side:float in [-1.,1.]:
		var label:="Left" if side<0. else "Right"
		joint(label+"Shoulder",BREAST,Vector3(.009,.025,.022*side))
		joint(label+"Wrist",get_bone_count()-1,Vector3(.012,.023,wrist*side))
		joint(label+"Primaries",get_bone_count()-1,Vector3(.002,.018,hand*side))
	joint("Feet",-1,Vector3(.002,-.005,0))
	reset_bone_poses()
	if not library.has(hawk):
		var combined:=SurfaceTool.new()
		combined.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sections:Array=parts.call(hawk)
		for i in sections.size():
			add_section(combined,sections[i].finish(),[BREAST,HEAD,TAIL,FEET][i])
		for side in [-1,1]:
			add_section(combined,wing(side),LEFT if side<0 else RIGHT)
		combined.index()
		library[hawk]=[combined.commit(),create_skin_from_rest_transforms()]
	mesh_node.mesh=library[hawk][0]
	mesh_node.skin=library[hawk][1]
	mesh_node.material_override=mat
	mesh_node.skeleton=NodePath("..")
	mesh_node.custom_aabb=AABB(Vector3(-.17,-.18,-.19),Vector3(.29,.38,.38))
	add_child(mesh_node)
	pose(0.,0.,0.,false,0.,0.)

func add_section(all:SurfaceTool,mesh:ArrayMesh,bone:int):
	var data:=mesh.surface_get_arrays(0)
	for index:int in data[Mesh.ARRAY_INDEX]:
		var p:Vector3=data[Mesh.ARRAY_VERTEX][index]
		var a:=bone
		var b:=bone
		var w:=0.
		if bone==BREAST:
			b=NECK
			w=smoothstep(.001,.034,p.x)*smoothstep(-.009,.017,p.y)*.86
		elif bone in [LEFT,RIGHT]:
			var z:=absf(p.z)
			if z<.027:
				a=BREAST
				b=bone
				w=smoothstep(.009,.022,z)
			elif z<=(hand+wrist)*.5:
				b=bone+1
				w=smoothstep(wrist-.012,wrist+.009,z)
			else:
				a=bone+1
				b=bone+2
				w=smoothstep(hand-.009,hand+.014,z)
		elif bone==FEET:
			b=BREAST
			w=smoothstep(-.023,-.005,p.y)*.79
		all.set_bones(PackedInt32Array([a,b,0,0]))
		all.set_weights(PackedFloat32Array([1.-w,w,0.,0.]))
		all.set_uv(Vector2(p.x,p.y))
		all.set_uv2(Vector2(p.z,0.))
		all.set_normal(data[Mesh.ARRAY_NORMAL][index])
		all.set_color(data[Mesh.ARRAY_COLOR][index])
		all.add_vertex(p)

func wing(side:int)->ArrayMesh:
	var b:=Builder.new()
	var base:=Color("#5c7085") if hawk else Color("#755038")
	var length:=.143 if hawk else .095
	for j in 15:
		var t:=j/14.
		var root:=Vector3(.021-.048*t,.022-.010*t,side*(.014+.024*(1.-t)))
		var end:=Vector3(-.004-.042*t,.011-.014*t,side*length*(1.-.58*t*t))
		var edge:=Vector3(.0051,0.,side*(.001+.005*t))
		var tint:=base.darkened(.13*t+.065*sin(2.2*j))
		var prev:=root
		var width:=edge*.8
		for k in range(1,9):
			var u:=k/8.
			var next:=root.lerp(end,u)+Vector3(0.,.006*sin(u*PI),0.)
			var tip:=edge*(1.-smoothstep(.75,1.02,u))
			var shade:=tint.lightened(.15 if (hawk and k in [3,6]) or (not hawk and k==5) else .025)
			b.tri(prev-width,prev+width,next-tip,shade)
			b.tri(prev+width,next+tip,next-tip,shade.darkened(.054))
			prev=next
			width=tip
	# A second, shorter row of rounded coverts overlaps the flight feathers.
	for j in 10:
		var t:=j/9.
		var root:=Vector3(.020-.040*t,.026-.006*t,.023*side)
		var end:=Vector3(.011-.040*t,.029-.004*t,side*length*(.61-.22*t*t))
		var prev:=root
		var edge:=Vector3(.004,0.,.001*side)
		for k in range(1,7):
			var u:=k/6.
			var p:=root.lerp(end,u)+Vector3.UP*.003*sin(u*PI)
			var w:=Vector3(.0047,0.,.002*side)*sqrt(maxf(0.,1.-pow(u,7.)))
			var tint:=base.lightened(.20 if k==6 else .07+.045*sin(3.*j))
			b.tri(prev-edge,prev+edge,p-w,tint)
			if k<6:b.tri(prev+edge,p+w,p-w,tint.darkened(.11))
			prev=p
			edge=w
	return b.finish()

func pose(t:float,dt:float,beat:float,flying:bool,dip:float,look:float,carrying:=false):
	spread=move_toward(spread,float(flying),dt*(9. if flying else 6.)) if dt>0. else float(flying)
	strike=move_toward(strike,dip,dt*11.) if dt>0. else dip
	var air:=smoothstep(0.,1.,spread)
	var neck:=strike*(1.-air)
	var breath:=sin(t*5.3)*.016
	set_bone_pose_rotation(BREAST,Quaternion(Vector3.BACK,-.31*neck+breath+.066*beat*air))
	set_bone_pose_rotation(NECK,Quaternion(Vector3.BACK,-.72*neck-.12*air))
	set_bone_pose_rotation(HEAD,Quaternion(Vector3.UP,look*(1.-neck)*(1.-air))*Quaternion(Vector3.BACK,-.33*neck+.09*air))
	set_bone_pose_rotation(TAIL,Quaternion(Vector3.BACK,.125*neck+.1*sin(t*3.9)+.12*beat*air))
	var foot_target:=float(flying and not carrying)
	tuck=move_toward(tuck,foot_target,dt*9.) if dt>0. else foot_target
	set_bone_pose_rotation(FEET,Quaternion(Vector3.BACK,lerpf(.06,-1.27,smoothstep(0.,1.,tuck))*air))
	for i in 2:
		var arm:=LEFT if i==0 else RIGHT
		var s:float=-1. if i==0 else 1.
		var fold:=1.-air
		var sweep:=1.50*fold+.12*air
		var pitch:=s*beat*air
		set_bone_pose_rotation(arm,Quaternion(Vector3.UP,-s*sweep)*Quaternion(Vector3.RIGHT,pitch)*Quaternion(Vector3.BACK,1.36*fold))
		set_bone_pose_scale(arm,Vector3(1.-.62*fold,1.,1.-.31*fold))
		set_bone_pose_rotation(arm+1,Quaternion(Vector3.RIGHT,s*(-.115*fold+(.37*beat+.12)*air))*Quaternion(Vector3.UP,-s*.09*fold))
		set_bone_pose_rotation(arm+2,Quaternion(Vector3.RIGHT,s*(.23*beat-.11)*air))
