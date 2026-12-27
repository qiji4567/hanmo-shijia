extends Skeleton3D
## Shared bind-space meshes. Pose data and the skeleton belong to each actor.
const HIPS=0
const WAIST=1
const CHEST=2
const NECK=3
const HEAD=4
const FIRST=5
const STEP=7
var rest_points:=PackedVector3Array()
var binding:=Skin.new()
var body_parts:=[]
static var weighted:Dictionary={}

func joint(label:String,parent:int,p:Vector3):
	var index=add_bone(label)
	if parent>=0: set_bone_parent(index,parent)
	var local=p-rest_points[parent] if parent>=0 else p
	rest_points.append(p)
	set_bone_rest(index,Transform3D(Basis.IDENTITY,local))
	reset_bone_pose(index)
	binding.add_bind(index,Transform3D(Basis.IDENTITY,-p))

func fit(female:bool):
	joint("Pelvis",-1,Vector3.UP*.901)
	joint("Spine",HIPS,Vector3.UP*1.01)
	joint("Ribcage",WAIST,Vector3.UP*1.218)
	joint("Neck",CHEST,Vector3.UP*1.408)
	joint("Head",NECK,Vector3.UP*1.48)
	for side in [-1,1]:
		var suffix="_L" if side<0 else "_R"
		var base=get_bone_count()
		var arm=Vector3(side*(.157 if female else .182),1.346,0)
		var hip=Vector3(side*.087,.901,0)
		joint("Clavicle"+suffix,CHEST,Vector3(.058*side,1.337,0))
		joint("UpperArm"+suffix,base,arm)
		joint("Elbow"+suffix,base+1,arm+Vector3.DOWN*.303)
		joint("Wrist"+suffix,base+2,arm+Vector3.DOWN*.566)
		joint("Thigh"+suffix,HIPS,hip)
		joint("Knee"+suffix,base+4,hip+Vector3.DOWN*.43)
		joint("Ankle"+suffix,base+5,hip+Vector3.DOWN*.855)

	for j in 2:
		var side=j*2-1
		var wrist=FIRST+STEP*j+3
		for digit in 5:
			var name_prefix=["Little","Ring","Middle","Index","Thumb"][digit]+("_L" if j==0 else "_R")
			var root=rest_points[wrist]+knuckle(digit,side)
			joint(name_prefix+"_base",wrist,root)
			joint(name_prefix+"_tip",get_bone_count()-1,root+Vector3.DOWN*FINGER_LENGTH[digit]*.52)

const BODY_COUNT=19
const FINGER_COUNT=5
const FINGERS_PER_HAND=10
const FINGER_LENGTH=[.059,.073,.08,.075,.065]
static func digit_base(j:int,digit:int)->int:
	return BODY_COUNT+FINGERS_PER_HAND*j+digit*2

static func knuckle(digit:int,side:int)->Vector3:
	if digit==4:return Vector3(-.015*side,-.028,.026)
	return Vector3(0,-.079+.004*absf(digit-2),.019*(digit-1.5))

func articulate(j:int,grip:float,spread:float):
	var side=j*2-1
	for i in 4:
		var b=digit_base(j,i)
		var flex=grip*(1.-.074*i)
		turn(b,Vector3((1.5-i)*spread*.09,0.,-side*(.09+.62*flex)))
		turn(b+1,Vector3(0.,0.,-side*(.13+.87*flex)))
	var thumb=digit_base(j,4)
	turn(thumb,Vector3(-.75+.95*grip,0.,-side*(.27+.69*grip)))
	turn(thumb+1,Vector3(.69*grip,0.,side*.23))

# In the tray frame the thumb crosses the binding from above while
# the four remaining fingers support the conical underside.
func cradle(j:int,blend:float):
	var side=j*2-1
	for digit in 5:
		var b=digit_base(j,digit)
		var angles=[[.16,.52],[.185,.552],[.234,.595],[.194,.551],[1.81,-1.65]][digit]
		for link in 2:
			var q=Quaternion(Vector3.BACK,-side*angles[link])
			set_bone_pose_rotation(b+link,get_bone_pose_rotation(b+link).slerp(q,blend))

# Flex each finger around a 40 mm shaft. The thumb crosses the front
# and the first knuckles stay open enough to clear the timber.
func wrap_handle(weight:float,cord:=false,hand:=0):
	for i in 5:
		var first=digit_base(hand,i)
		var flex:float=[.032,.08,.12,.08,.86][i]
		var distal:float=[.69,1.08,1.34,1.12,-.12][i]
		if cord:
			flex=[.36,.478,.535,.478,.63][i]
			distal=[1.28,1.48,1.55,1.48,-.38][i]
		for j in 2:
			var q=Quaternion(Vector3.BACK,(1.-2.*hand)*(flex if j==0 else distal))
			set_bone_pose_rotation(first+j,get_bone_pose_rotation(first+j).slerp(q,weight))

# Build joined rings with rounded fingertips and two blended joints per digit.
func hand_mesh(base:int,side:int)->ArrayMesh:
	var verts=PackedVector3Array()
	var normals=PackedVector3Array()
	var colors=PackedColorArray()
	var bones=PackedInt32Array()
	var weights=PackedFloat32Array()
	var triangles=PackedInt32Array()
	var hand=rest_points[base+3]
	var segments=16
	for digit in range(-1,FINGER_COUNT):
		var palm=digit<0
		var start=hand if palm else hand+knuckle(digit,side)
		# Continuous forearm and palm. The first ring is inside the sleeve,
		# well past the opening even when the hem lags behind the wrist.
		var rings=[[-.184,.039,.044],[-.122,.034,.04],[-.077,.028,.035],
			[-.045,.025,.032],[-.026,.024,.031],[-.012,.023,.032],
			[0.,.023,.033],[.012,.022,.035],[.023,.023,.039],
			[.034,.023,.042],[.059,.019,.042],[.076,.015,.039],[.086,.007,.036]]
		var digit_id=digit_base(0 if side<0 else 1,digit)
		if not palm:
			var r=.0116 if digit==4 else (.0083 if digit==0 else .0097)
			var l=FINGER_LENGTH[digit]
			rings=[[-.009,r,r],[.007,r*1.07,r],[.31*l,r*.92,r],
				[.415*l,r*.97,r],[.485*l,r*1.05,r],[.545*l,r*1.03,r],
				[.62*l,r*.92,r*.94],[.73*l,r*.86,r*.91],[.82*l,r*.88,r*.92],
				[.91*l,r*.815,r*.86],[.96*l,r*.64,r*.69],[.989*l,r*.38,r*.39],[l,.0001,.0001]]
			if digit==4:
				rings[0]=[-.015,.014,.016]
				rings[1]=[.004,.016,.015]
				rings[2]=[.018,.013,.013]
		for row in rings.size():
			var z=rings[row]
			for k in segments:
				var a=TAU*k/segments
				var axis=Vector3(cos(a),0.,sin(a))
				verts.append(start+Vector3(z[1]*axis.x,-z[0],z[2]*axis.z))
				var ahead=rings[mini(row+1,rings.size()-1)]
				var behind=rings[maxi(0,row-1)]
				var slope=((behind[1]-ahead[1])*axis.x*axis.x+(behind[2]-ahead[2])*axis.z*axis.z)/maxf(.00001,ahead[0]-behind[0])
				normals.append((Vector3(axis.x,0.,axis.z*z[1]/z[2])+Vector3.DOWN*slope).normalized())
				var color=Color("c88a68") if palm else Color("c28264")
				if palm:color=color.darkened([.94,.85,.67,.46,.31,.24,.2,.15,.095,.068,.0,.065,.18][row])
				elif row in [0,1,4,6]:color=color.darkened(.12 if row<2 else .055)
				if not palm and row in [7,8,9,10] and side*axis.x>.68:color=Color("d39b83")
				colors.append(color.srgb_to_linear())
				var first=base+2
				var second=base+3
				var w=smoothstep(-.036,.031,z[0])
				if not palm:
					if row<3:
						first=base+3
						second=digit_id
						w=smoothstep(-.012,.022,z[0])
					else:
						first=digit_id
						second=digit_id+1
						w=smoothstep(.325,.71,z[0]/FINGER_LENGTH[digit])
				bones.append_array(PackedInt32Array([first,second,0,0]))
				weights.append_array(PackedFloat32Array([1.-w,w,0.,0.]))
				if row>0:
					var n=verts.size()-1
					var m=n+1 if k<segments-1 else n-segments+1
					triangles.append_array(PackedInt32Array([n-segments,n,m-segments,m-segments,n,m]))
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=verts
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_BONES]=bones
	data[Mesh.ARRAY_WEIGHTS]=weights
	data[Mesh.ARRAY_INDEX]=triangles
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func turn(index:int,angles:Vector3):
	set_bone_pose_rotation(index,Quaternion.from_euler(angles))

func wear(source:Mesh,key:String,colors:Dictionary,base:int,side:int=0):
	var kind=key.trim_suffix(str(key.right(1))) if key.right(1).is_valid_int() else key
	var label=key+"_"+str(side)
	# The common palm mesh has a different bind origin on narrower shoulders.
	if kind=="Hand" and absf(rest_points[base+1].x)<.17: label+="_narrow"
	if kind=="Hand" and not weighted.has(label):weighted[label]=hand_mesh(base,side)
	if not weighted.has(label):
		var mesh=ArrayMesh.new()
		for i in source.get_surface_count():
			var a=source.surface_get_arrays(i)
			if kind=="Tunic" and source.surface_get_material(i).resource_name=="Silk":
				preload("res://luoyang/lapel.gd").extend(a)
			var border=a[Mesh.ARRAY_VERTEX].size()
			if kind=="Cuff":preload("res://luoyang/cuff_lining.gd").extend(a)
			var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
			var cloth_mask=PackedVector2Array()
			if kind=="Cuff":cloth_mask.resize(v.size())
			var bones=PackedInt32Array()
			var weights=PackedFloat32Array()
			bones.resize(4*v.size())
			weights.resize(4*v.size())
			for k in v.size():
				var p=v[k]
				var first=base
				var second=base
				var w=0.
				match kind:
					"Tunic":
						# Flat silk binding is a separate ribbon on the rounded
						# collar. Keep it in front when the shoulder moves.
						if p.y>1.34 and p.z>.02 and n[k].z>.9999 and a[Mesh.ARRAY_TEX_UV][k].y<.1:
							p.z+=.013*smoothstep(1.34,1.42,p.y)
						first=HIPS
						second=WAIST
						w=smoothstep(.975,1.13,p.y)
						if p.y>1.13:
							first=WAIST
							second=CHEST
							w=smoothstep(1.13,1.32,p.y)
						if p.y>1.32:
							first=CHEST
							second=NECK
							w=.42*smoothstep(1.32,1.46,p.y)
					"Upper","Cuff":
						if kind=="Upper": p.x*=.88
						else:
							var depth=-p.y
							var influence=smoothstep(.018,.155,depth)*(1.-.72*smoothstep(.188,.261,depth))
							# The lining is held against the arm towards its inner end.
							if k>=border:influence*=lerpf(.43,1.,smoothstep(.202,.259,depth))
							cloth_mask[k]=Vector2(influence,depth)
							p.y-=.303
						first=base+1
						second=base+2
						w=smoothstep(.206,.389,-p.y)
						if p.y>-.115:
							first=base
							second=base+1
							w=1.-.78*smoothstep(-.115,.058,p.y)
						p+=rest_points[base+1]
					"Leg","Shin":
						if kind=="Shin":p.y-=.43
						first=base+4
						second=base+5
						w=smoothstep(.318,.538,-p.y)
						if p.y>-.15:
							first=HIPS
							second=base+4
							w=1.-.5*smoothstep(-.15,0.,p.y)
						p+=rest_points[base+4]
					"Shoe":
						first=base+6
						second=first
						p+=rest_points[first]
				bones[4*k]=first
				bones[4*k+1]=second
				weights[4*k]=1.-w
				weights[4*k+1]=w
				# Let the outer shoulder follow the clavicle and deltoid
				# without dragging the central placket and collar upwards.
				if kind=="Tunic" and p.y>1.19:
					var joint_id=FIRST+(STEP if p.x>0. else 0)
					var span=absf(rest_points[joint_id+1].x)
					var outer=smoothstep(span*.45,span*1.08,absf(p.x))
					var lift=smoothstep(1.19,1.334,p.y)*(1.-smoothstep(1.397,1.452,p.y))
					var share=.86*outer*lift
					bones[4*k+2]=joint_id
					bones[4*k+3]=joint_id+1
					weights[4*k]*=1.-share
					weights[4*k+1]*=1.-share
					weights[4*k+2]=share*.73
					weights[4*k+3]=share*.27
				elif kind=="Upper" and p.y>1.25:
					var across=clampf((absf(rest_points[base+1].x)-p.x*side)/.081,0.,1.)
					var seam=.57*across*smoothstep(1.25,1.376,p.y)
					bones[4*k+2]=CHEST
					weights[4*k]*=1.-seam
					weights[4*k+1]*=1.-seam
					weights[4*k+2]=seam
				v[k]=p
			a[Mesh.ARRAY_VERTEX]=v
			a[Mesh.ARRAY_NORMAL]=n
			if kind=="Cuff":a[Mesh.ARRAY_TEX_UV2]=cloth_mask
			a[Mesh.ARRAY_BONES]=bones
			a[Mesh.ARRAY_WEIGHTS]=weights
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		weighted[label]=mesh
	var node=MeshInstance3D.new()
	node.name=label
	node.mesh=weighted[label]
	node.skin=binding
	node.skeleton=NodePath("..")
	node.custom_aabb=AABB(Vector3(-1,-.5,-1),Vector3(2,2.6,2))
	for i in source.get_surface_count():
		node.set_surface_override_material(i,colors[source.surface_get_material(i).resource_name])
	add_child(node)
	body_parts.append(node)
	return node
