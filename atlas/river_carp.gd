extends MeshInstance3D
## Rest space is in metres, muzzle towards +X. A travelling bend passes down
## the spine to a forked tail. The fins fan on the recovery stroke.
const Builder = preload("res://atlas/local_mesh_builder.gd")
const POINTS := [Vector3(.13,0,0),Vector3(.065,0,0),Vector3(-.04,0,0),
	Vector3(-.125,0,0),Vector3(-.209,0,0),Vector3(.104,-.024,-.043),
	Vector3(.104,-.024,.043),Vector3(.028,.071,0),
	Vector3(.194,-.019,0),Vector3(.162,.003,-.041),Vector3(.162,.003,.041)]
const LABELS := ["Skull","Shoulder","Spine","Peduncle","Tail","LeftFin","RightFin","Dorsal","LowerLip","LeftGill","RightGill"]
const PARENTS := [-1,0,1,2,3,1,1,1,0,0,0]
const PROFILE := [
	Vector4(-.230,0,.019,.008), Vector4(-.208,0,.022,.012),
	Vector4(-.171,.002,.034,.021), Vector4(-.126,.006,.052,.034),
	Vector4(-.082,.008,.070,.044), Vector4(-.017,.009,.084,.054),
	Vector4(.041,.012,.090,.060), Vector4(.088,.011,.084,.058),
	Vector4(.130,.004,.070,.052), Vector4(.158,-.001,.060,.046),
	Vector4(.181,-.005,.049,.039), Vector4(.200,-.009,.036,.032),
	Vector4(.218,-.014,.022,.024), Vector4(.229,-.017,.013,.017),
	Vector4(.231,-.017,.002,.002)]
static var library := {}
static var materials := {}
var spine := Skeleton3D.new()

func build(naked: bool) -> void:
	spine.name = "SwimRig"
	add_child(spine)
	var bind := Skin.new()
	for i in POINTS.size():
		spine.add_bone(LABELS[i])
		var parent: int = PARENTS[i]
		var origin: Vector3 = POINTS[i]
		if parent>=0:
			spine.set_bone_parent(i,parent)
			origin -= POINTS[parent]
		spine.set_bone_rest(i,Transform3D(Basis.IDENTITY,origin))
		spine.reset_bone_pose(i)
		bind.add_bind(i,Transform3D(Basis.IDENTITY,-POINTS[i]))
	skeleton = NodePath("SwimRig")
	skin = bind
	if not library.has(naked):
		library[naked] = _model(naked)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://atlas/carp_skin.gdshader")
		mat.set_shader_parameter("silver",naked)
		materials[naked] = mat
	mesh = library[naked]
	material_override = materials[naked]
	custom_aabb = AABB(Vector3(-.39,-.2,-.28),Vector3(.68,.44,.56))
	if naked: scale = Vector3(.87,.68,.75)

func stroke(time: float, phase: float, effort: float) -> void:
	# Start the intake on ascent. The opercula open after the mouth
	# begins to shut. All motion is derived from the saved swim cycle.
	var cycle:=time*TAU*1.61+.36*sin(phase)
	var gulp:=pow(.5-.5*cos(cycle),1.6)
	var outflow:=pow(.5-.5*cos(cycle-2.12),1.5)
	spine.set_bone_pose_rotation(8,Quaternion(Vector3.BACK,-.034-.37*gulp))
	for g in 2:
		var side:float=-1. if g==0 else 1.
		spine.set_bone_pose_rotation(9+g,Quaternion(Vector3.UP,side*(.025+.183*outflow)))
	var wave := 14.1*time+phase
	for i in 5:
		var angle := sin(wave-.88*i)*float([-.033,.065,.154,.237,.356][i])*effort
		spine.set_bone_pose_rotation(i,Quaternion(Vector3.UP,angle))
	for i in 2:
		var side := -1. if i==0 else 1.
		var fan := .15+.37*cos(wave*.5+.32*i)
		spine.set_bone_pose_rotation(5+i,Quaternion(Vector3.RIGHT,fan*side)*Quaternion(Vector3.UP,side*(.12+.32*sin(wave*.5))))
	spine.set_bone_pose_rotation(7,Quaternion(Vector3.RIGHT,.16*sin(wave-1.9)*effort))

static func _vertex(s:SurfaceTool, p:Vector3, n:Vector3, color:Color, zone:float, special:=-1, flex:=0.) -> void:
	var bone := 0
	while bone<3 and p.x<POINTS[bone+1].x: bone += 1
	var adjacent := bone+1
	var w := smoothstep(POINTS[adjacent].x,POINTS[bone].x,p.x)
	if special<0 and zone==1. and p.x>.178 and p.y<-.012:
		special=8
		flex=smoothstep(.178,.219,p.x)*(1.-smoothstep(-.028,-.012,p.y))
	if special<0 and zone==1. and p.x>=.13 and p.x<.162:
		special=9 if p.z<0. else 10
		flex=.48*smoothstep(.009,.045,absf(p.z))*(1.-smoothstep(.13,.162,p.x))
	if special>=0:
		adjacent = special
		w = 1.-flex
	s.set_bones(PackedInt32Array([bone,adjacent,0,0]))
	s.set_weights(PackedFloat32Array([w,1.-w,0.,0.]))
	s.set_normal(n)
	s.set_color(color)
	s.set_uv(Vector2(p.x,p.y))
	s.set_uv2(Vector2(p.z,zone))
	s.add_vertex(p)

static func _model(naked:bool) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var back := Color("#324458") if naked else Color("#4e4827")
	var flank := Color("#aad0cf") if naked else Color("#cda356")
	var belly := Color("#e8dfc5")
	var fin := Color("#8aabb3") if naked else Color("#b5602f")
	var sides := 24
	for i in PROFILE.size():
		var a: Vector4 = PROFILE[i]
		var slope: Vector4 = PROFILE[mini(i+1,PROFILE.size()-1)]-PROFILE[maxi(i-1,0)]
		for j in sides:
			var y := cos(TAU*j/sides)
			var z := sin(TAU*j/sides)
			var p := Vector3(a.x,a.y+a.z*y,a.w*z)
			var n := Vector3(-(y*(slope.y+y*slope.z)/a.z+z*z*slope.w/a.w)/slope.x,y/a.z,z/a.w).normalized()
			var color := belly.lerp(flank,smoothstep(-.86,-.20,y)).lerp(back,smoothstep(.06,.94,y))
			_vertex(s,p,n,color,1.)
	for i in PROFILE.size()-1:
		for j in sides:
			var a := i*sides+j
			var b := i*sides+(j+1)%sides
			for k in [a,a+sides,b,a+sides,b+sides,b]: s.add_index(k)
	# Fins are conical fans with alternating ray and membrane colours.
	var fins := Builder.new()
	var edges := [Vector3(-.236,-.016,0),Vector3(-.316,-.083,0),Vector3(-.337,-.081,0),
		Vector3(-.302,-.036,0),Vector3(-.291,-.010,0),Vector3(-.289,.005,0),
		Vector3(-.304,.045,0),Vector3(-.347,.092,0),Vector3(-.323,.091,0),Vector3(-.235,.016,0)]
	_fan(fins,Vector3(-.207,0,0),edges,fin)
	var rear := -.076 if naked else -.145
	_fan(fins,Vector3(.021,.068,0),[Vector3(.061,.086,0),Vector3(.014,.147,0),
		Vector3(.006,.151,0),Vector3(-.012,.136,0),Vector3(-.049,.107,0),
		Vector3(rear,.067,0),Vector3(rear+.018,.049,0),Vector3(-.089,.049,0)],fin.darkened(.31))
	_fan(fins,Vector3(-.11,-.031,0),[Vector3(-.159,-.019,0),Vector3(-.183,-.066,0),
		Vector3(-.167,-.074,0),Vector3(-.13,-.080,0),Vector3(-.085,-.04,0)],fin)
	for side:float in [-1.,1.]:
		var p := Vector3(.105,-.024,side*.042)
		_fan(fins,p,[Vector3(.063,-.024,side*.055),Vector3(.026,-.046,side*.098),
			Vector3(.021,-.052,side*.101),Vector3(.032,-.063,side*.108),Vector3(.051,-.072,side*.107),
			Vector3(.067,-.074,side*.096),Vector3(.091,-.064,side*.069)],fin)
		_fan(fins,Vector3(-.001,-.044,side*.03),[Vector3(-.049,-.042,side*.04),
			Vector3(-.073,-.081,side*.057),Vector3(-.076,-.094,side*.058),Vector3(-.062,-.101,side*.061),
			Vector3(-.042,-.102,side*.061),Vector3(.011,-.064,side*.025)],fin)
	var face := Builder.new()
	for side:float in [-1.,1.]:
		var eye := Vector3(.17,.011,side*.041)
		face.ellipsoid(eye,Vector3(.014,.013,.006),Color("#d9ae54"))
		face.ellipsoid(eye+Vector3(.001,0,side*.004),Vector3(.009,.009,.004),Color("#171c1b"))
		face.ellipsoid(eye+Vector3(.004,.004,side*.008),Vector3(.002,.002,.001),Color("#fff9e4"),6)
		if not naked:
			face.tube(Vector3(.223,-.023,side*.018),Vector3(.191,-.06,side*.035),.0028,.0006,fin)
	# Split upper and lower rims. A recessed dark membrane stretches
	# between them, with the lower half bound to the jaw.
	face.ellipsoid(Vector3(.229,-.012,0),Vector3(.010,.005,.019),belly.darkened(.24))
	face.ellipsoid(Vector3(.229,-.023,0),Vector3(.010,.005,.018),belly.darkened(.32))
	face.ellipsoid(Vector3(.232,-.017,0),Vector3(.005,.006,.016),Color("#422e20"),12)
	var membranes := fins.finish()
	_detail(s,membranes,true,sides*PROFILE.size())
	var detail:=face.finish()
	var start:=sides*PROFILE.size()+membranes.surface_get_array_len(0)
	_detail(s,detail,false,start)
	start+=detail.surface_get_array_len(0)
	for side in [-1,1]:
		start=_gill_plate(s,start,side,flank,back,belly)
	return s.commit()

# A thin overlapping flap follows the head profile. The anterior edge
# is pinned; the trailing rim lifts off the flank with the gill joint.
static func _gill_plate(s:SurfaceTool,start:int,side:int,flank:Color,back:Color,belly:Color)->int:
	for j in 17:
		var v:=j/16.
		var arch:=sin(v*PI)
		var angle:=lerpf(-1.02,1.04,v)
		for k in 5:
			var u:=k/4.
			var x:=.157-u*(.009+.029*arch)
			var index:=6 if x<.13 else 7
			var a:Vector4=PROFILE[index+1]
			var b:Vector4=PROFILE[index+2]
			var section:=a.lerp(b,inverse_lerp(a.x,b.x,x))
			var gap:=.0008+arch*u*.002
			var at:=Vector3(x,section.y+sin(angle)*(section.z+gap),side*cos(angle)*(section.w+gap))
			var normal:=Vector3(.16-.24*u,sin(angle),side*cos(angle)).normalized()
			var tint:=belly.lerp(flank,smoothstep(-.86,-.20,sin(angle))).lerp(back,smoothstep(.06,.94,sin(angle)))
			_vertex(s,at,normal,tint,3.,9 if side<0 else 10,u*arch)
			if j<16 and k<4:
				var p:=start+j*5+k
				var order:=[p,p+1,p+5,p+1,p+6,p+5]
				if side<0:order.reverse()
				for id in order:s.add_index(id)
	return start+85

static func _fan(builder, start:Vector3, edges:Array, tint:Color) -> void:
	for i in edges.size()-1:
		for k in 5:
			var a:Vector3 = edges[i].lerp(edges[i+1],k*.2)
			var b:Vector3 = edges[i].lerp(edges[i+1],(k+1)*.2)
			builder.tri(start,a,b,tint.lightened(.09) if k%2==0 else tint)

static func _detail(s:SurfaceTool, mesh_part:ArrayMesh, is_fin:bool, offset:int) -> void:
	var arrays := mesh_part.surface_get_arrays(0)
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		var p:Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		var special := -1
		var flex := 0.
		if not is_fin and p.x>.187 and p.y<-.012:
			special=8
			flex=smoothstep(.189,.219,p.x)*(1.-smoothstep(-.022,-.013,p.y))
		elif is_fin and p.x>0 and absf(p.z)>.039:
			special = 5 if p.z<0 else 6
			flex = smoothstep(.043,.082,absf(p.z))
		elif is_fin and p.y>.058 and p.x>-.16:
			special = 7
			flex = smoothstep(.068,.132,p.y)
		_vertex(s,p,arrays[Mesh.ARRAY_NORMAL][i],arrays[Mesh.ARRAY_COLOR][i],2. if is_fin else 0.,special,flex)
	for index in arrays[Mesh.ARRAY_INDEX]: s.add_index(offset+index)

static func wake_mesh() -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector3(-1.46,0,-1.68),Vector3(2.36,0,-1.68),Vector3(2.36,0,1.68),Vector3(-1.46,0,1.68)]
	for k in [0,1,2,0,2,3]:
		s.set_normal(Vector3.UP)
		s.set_uv2(Vector2.ZERO)
		s.add_vertex(corners[k])
	# Two brief splashes. A drop is an octahedron, displaced in the shader.
	for i in range(1,38):
		var radius := .0019+.004*fposmod(i*.61,1.)
		var launch := (.086 if i<=14 else .72)+.107*fposmod(i*.377,1.)
		for j in 4:
			var a := Vector3(cos(j*PI*.5),0.,sin(j*PI*.5))
			var b := Vector3(-a.z,0.,a.x)
			for vertex:Vector3 in [a,Vector3.UP*1.62,b,b,Vector3.DOWN*1.62,a]:
				s.set_normal(vertex.normalized())
				s.set_uv2(Vector2(i,launch))
				s.add_vertex(vertex*radius)
	return s.commit()

func swim(anchor:Vector3, dir:Vector2, beat:float, period:float, phase:float, deep:bool) -> void:
	var heading := -dir.angle()
	var pos := Vector3.ZERO
	if not deep and beat<1.:
		var lift := sin(beat*PI)
		var arc := sin(phase)*.045
		var vertical := -.158+.225*lift
		pos = Vector3(.90*beat,vertical,arc*lift)
		rotation = Vector3(.39*lift*cos(phase),heading-atan2(arc*PI*cos(beat*PI),.90),atan2(.225*PI*cos(beat*PI),.90))
		stroke(beat,phase,.78+.38*absf(cos(beat*PI)))
	else:
		# Follow the return leg below the opaque surface, facing the tangent.
		var t := clampf((beat-1.)/(period-1.),0.,1.)
		var along := .45+.45*cos(PI*t)
		pos = Vector3(along,-.78 if deep else -.158-.26*smoothstep(0.,.085,minf(t,1.-t)),.14*sin(t*TAU))
		rotation = Vector3(0.,heading-atan2(.28*cos(t*TAU),-.45*sin(t*PI)),0.)
	position = anchor+pos.rotated(Vector3.UP,heading)
