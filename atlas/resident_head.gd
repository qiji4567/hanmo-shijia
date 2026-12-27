extends RefCounted

const Wardrobe = preload("res://atlas/wardrobe.gd")
static var faces:Dictionary={}
static var scalps:Dictionary={}
static var skins := {}
static var hair_materials:Dictionary={}
static var ears:Dictionary={}
const LABOR_ROLES := ["农人","脚夫","渡工","饼师","磨工","陶工","木匠","更夫","巡吏"]
static var hair_tie:TorusMesh
static var bun_mesh:SphereMesh
static var hair_pin:ArrayMesh
static var flyaways:Dictionary={}
const YOUNG_PORTRAITS = preload("res://atlas/surfaces/resident_albedo_young.png")
const ADULT_PORTRAITS = preload("res://atlas/surfaces/resident_albedo_adult.png")
# Pixel coordinates in the two 1774 × 887 sheets, in reading order.
# First vector: left iris, nose centre and right iris X, then iris Y.
# Second vector: upper forehead, nostrils, centre of closed lips, and chin Y.
const PORTRAIT_FEATURES := [
	[Vector4(174,225,274,232),Vector4(80,306,347,421)],
	[Vector4(614,669,724,230),Vector4(102,307,353,419)],
	[Vector4(1054,1108,1167,220),Vector4(106,312,348,422)],
	[Vector4(1498,1552,1608,216),Vector4(100,301,347,421)],
	[Vector4(169,222,278,646),Vector4(525,747,785,863)],
	[Vector4(612,668,723,649),Vector4(524,751,786,863)],
	[Vector4(1051,1110,1170,644),Vector4(531,746,782,861)],
	[Vector4(1495,1551,1611,651),Vector4(527,748,789,865)],
	[Vector4(164,221,277,202),Vector4(97,296,334,424)],
	[Vector4(609,667,725,210),Vector4(103,305,342,423)],
	[Vector4(1052,1110,1170,201),Vector4(103,294,340,420)],
	[Vector4(1497,1555,1612,206),Vector4(110,301,342,425)],
	[Vector4(174,224,278,635),Vector4(535,735,775,864)],
	[Vector4(612,670,727,642),Vector4(532,743,784,861)],
	[Vector4(1054,1112,1168,629),Vector4(524,735,777,863)],
	[Vector4(1493,1553,1609,641),Vector4(533,746,783,861)]
]
# Heights of upper forehead, irises, nostrils and lips on the sculpt, by age.
const FACE_LEVELS := [
	Vector4(.089,-.003,-.047,-.076), Vector4(.089,.006,-.042,-.073),
	Vector4(.090,.017,-.034,-.067), Vector4(.092,.025,-.030,-.061),
	Vector4(.092,.025,-.031,-.061), Vector4(.094,.024,-.031,-.063),
	Vector4(.096,.023,-.032,-.065), Vector4(.099,.022,-.034,-.068)
]
# Height, half-width, anterior depth, posterior depth along the skull and jaw.
const SKULL := [
	Vector4(-.118,.014,.028,.018), Vector4(-.104,.041,.066,.025),
	Vector4(-.084,.061,.083,.044), Vector4(-.060,.072,.084,.066),
	Vector4(-.031,.082,.082,.083), Vector4(.004,.089,.080,.092),
	Vector4(.040,.090,.081,.098), Vector4(.078,.086,.079,.095),
	Vector4(.109,.069,.065,.081), Vector4(.132,.044,.046,.057),
	Vector4(.143,.001,.004,.009)
]
# Cheek fullness, jaw width and nose projection for each identity.
const FACIAL_SHAPES := [
	Vector3(.011,.004,.61), Vector3(.010,.002,.58),
	Vector3(.008,.002,.73), Vector3(.009,-.001,.71),
	Vector3(.004,.001,.87), Vector3(.004,-.005,.85),
	Vector3(.001,.006,1.08), Vector3(.002,-.005,.91),
	Vector3(-.001,.007,1.08), Vector3(.001,-.003,.94),
	Vector3(-.005,.002,1.13), Vector3(-.003,-.002,1.01),
	Vector3(-.005,.006,1.11), Vector3(.001,.003,.92),
	Vector3(-.008,.001,1.13), Vector3(-.004,-.003,1.00)
]

static func profile(t:float,angle:float,shape:Vector3,levels:Vector4) -> Vector3:
	var y:=.0125+sin(t)*.1305
	var i:=1
	while i<SKULL.size()-1 and y>SKULL[i].x: i+=1
	var lower:Vector4=SKULL[i-1]
	var upper:Vector4=SKULL[i]
	var ring:=lower.cubic_interpolate(upper,SKULL[maxi(0,i-2)],SKULL[mini(i+1,SKULL.size()-1)],clampf(inverse_lerp(lower.x,upper.x,y),0.,1.))
	var around:=sin(angle)
	var x:=cos(angle)*ring.y
	var z:=around*(ring.z if around<0. else ring.w)
	var lateral:=absf(x)
	var bridge:=.013*exp(-pow(x/.015,2.)-pow((y-lerpf(levels.y,levels.z,.31))/.035,2.))
	var tip:=.015*exp(-pow(x/.016,2.)-pow((y-levels.z-.010)/.012,2.))
	var wings:=.010*exp(-pow((lateral-.014)/.009,2.)-pow((y-levels.z-.003)/.008,2.))
	var cheeks:=(.011+shape.x)*exp(-pow((lateral-.054)/.024,2.)-pow((y-levels.y+.027)/.034,2.))
	var chin:=.010*exp(-pow(x/.031,2.)-pow((y+.089)/.021,2.))
	var eye_x:=(lateral-.035)/.022
	var eye_y:=y-levels.y-.038*(lateral-.035)
	var orbit:=-.0085*exp(-eye_x*eye_x-pow((eye_y-.004)/.016,2.))
	var eye_surface:=.0038*exp(-eye_x*eye_x*1.8-pow(eye_y/.007,2.))
	var brow:=.005*exp(-eye_x*eye_x-pow((eye_y-.022)/.010,2.))
	var upper_lip:=.0048*exp(-pow(x/.024,2.)-pow((y-levels.w-.004)/.005,2.))
	var lower_lip:=.0052*exp(-pow(x/.022,2.)-pow((y-levels.w+.006)/.006,2.))
	z-=smoothstep(0.,.7,-around)*((bridge+tip+wings)*shape.z+cheeks+chin+orbit+eye_surface+brow+upper_lip+lower_lip)
	x+=cos(angle)*shape.y*exp(-pow((y+.066)/.031,2.))
	return Vector3(x,y,z)

static func head_point(angle:float,v:float,shape:Vector3,levels:Vector4,style:int)->Vector3:
	if style<0:
		return profile(lerpf(-PI*.5,PI*.5,v),angle,shape,levels)
	var hairline:=hairline_height(angle,levels.x,style)
	var parting:float=[0.,.36,-.40,.22][style]
	var lat:=lerpf(asin((hairline-.0125)/.1305),PI*.5,v)
	# Drift the meridians in the direction of gathering. Keep each
	# hairline sample in place and fade the locks under the knot.
	var arc:=angle-1.5*PI-parting
	var sweep:=(.22*sin(arc)+.10*parting+.051*sin(3.*arc+.54*style))*sin(PI*v)
	var p:=profile(lat,angle+sweep,shape,levels)
	var crown:=smoothstep(.0,.22,v)
	var part:=exp(-pow(sin(arc*.5)/.061,2.))
	var roots:=smoothstep(.0,.105,v)
	var ridges:=.0011*cos(14.*arc+.7*sin(5.*angle)+v*.85)+.0005*cos(27.*arc+v)
	var depth:=.00033+.00145*roots+.0040*crown
	depth+=(ridges-.0028*part)*roots*(1.-smoothstep(.33,.89,v))
	var out:=(p-Vector3.UP*.023).normalized()
	p+=out*depth
	p.y+=.003*crown
	return p

# The same edge is used for the small hairs on the skin in resident_face.gdshader.
static func hairline_height(angle:float,forehead:float,style:int)->float:
	var direction:=sin(angle)
	var front:=maxf(-direction,0.)
	var hairline:=lerpf(.037,.097,smoothstep(.02,.85,front))
	hairline-=.115*smoothstep(.03,.94,direction)
	var parting:float=[0.,.36,-.40,.22][style]
	var part_angle:=angle-PI*1.5-parting
	var centre:float=[-.007,.004,.006,-.003][style]
	hairline+=.006*cos(angle+style)*front+.0008*sin(angle*19.)+centre*front*front
	hairline+=.008*exp(-pow((front-.52)/.21,2.))-.006*exp(-pow(part_angle/.25,2.))
	return hairline+maxf(.0,forehead-.092)*smoothstep(.2,.8,front)

static func head_mesh(shape:Vector3,levels:Vector4,style:int) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides:=96
	var rings:=80 if style<0 else 42
	if style>=0:st.set_custom_format(0,SurfaceTool.CUSTOM_RGBA_FLOAT)
	var samples:=PackedFloat32Array()
	var lip_row:=-1
	for j in range(rings+1):
		var v:=float(j)/rings
		if style<0:
			var at:=.0125-.1305*cos(v*PI)
			if absf(at-levels.w)<.0034:continue
			if lip_row<0 and at>levels.w:
				lip_row=samples.size()
				for y in [-.00013,.00013]:samples.append(.5+asin((levels.w+y-.0125)/.1305)/PI)
		samples.append(v)
	rings=samples.size()-1
	var points:=PackedVector3Array()
	points.resize((rings+1)*sides)
	for j in range(rings+1):
		for i in sides:
			points[j*sides+i]=head_point(TAU*i/sides,samples[j],shape,levels,style)
	for j in range(rings+1):
		for i in range(sides+1):
			var slot:=i%sides
			var across:=points[j*sides+(slot+1)%sides]-points[j*sides+posmod(slot-1,sides)]
			var vertical:=points[mini(j+1,rings)*sides+slot]-points[maxi(j-1,0)*sides+slot]
			st.set_normal(vertical.cross(across).normalized())
			st.set_uv(Vector2(float(i)/sides,samples[j]))
			if style<0:st.set_uv2(Vector2(1. if j<=lip_row else .0,.0))
			else:
				var flow:=vertical.normalized()
				st.set_custom(0,Color(flow.x*.5+.5,flow.y*.5+.5,flow.z*.5+.5,1.))
			st.add_vertex(points[j*sides+slot])
	for j in rings:
		for i in sides:
			# Reserve two distinct lip boundaries for the inner mouth.
			if j==lip_row and i>=65 and i<79:continue
			var index:=j*(sides+1)+i
			var next:=index+sides+1
			for vertex in [index,index+1,next,index+1,next+1,next]:
				st.add_index(vertex)
	if style<0:
		# UV2.x carries the lower-jaw weight. Three interior rows fold
		# into the face as the lip edges separate. Endpoints remain welded.
		var first:=(rings+1)*(sides+1)
		for j in 5:
			var w:=1.-float(j)*.25
			for i in range(65,80):
				var p:=points[(lip_row+1)*sides+i].lerp(points[lip_row*sides+i],w)
				st.set_normal(Vector3.FORWARD)
				st.set_uv(Vector2(float(i)/sides,samples[lip_row]))
				st.set_uv2(Vector2(w,1.))
				st.add_vertex(p)
		for j in 4:
			for i in 14:
				var index:=first+j*15+i
				for k in [0,1,15,1,16,15]:st.add_index(index+k)
	return st.commit()

static func strands(grey:int,knot:bool,style:int,wisps:bool=false)->ShaderMaterial:
	var key:=Vector4i(grey,int(knot),style,int(wisps))
	if not hair_materials.has(key):
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://atlas/resident_hair.gdshader")
		mat.set_shader_parameter("greying",grey/6.)
		mat.set_shader_parameter("knot",knot)
		mat.set_shader_parameter("wisps",wisps)
		mat.set_shader_parameter("parting",[0.,.36,-.40,.22][style])
		mat.set_shader_parameter("weather_wind",preload("res://atlas/wardrobe.gd").cloth_wind)
		mat.set_shader_parameter("wetness",preload("res://atlas/wardrobe.gd").cloth_wet)
		hair_materials[key]=mat
	return hair_materials[key]

static func set_wind(wind:Vector2)->void:
	for mat:ShaderMaterial in hair_materials.values():
		mat.set_shader_parameter("weather_wind",wind)

static func set_wet(wet:float)->void:
	for mat:ShaderMaterial in hair_materials.values():
		mat.set_shader_parameter("wetness",clampf(wet,0.,1.))

static func _curve(a:Vector3,b:Vector3,c:Vector3,t:float)->Vector3:
	return a.lerp(b,t).lerp(b.lerp(c,t),t)

static func _ribbon(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,width:float)->void:
	var steps:=5
	var prev:=_curve(a,b,c,0.)
	for i in steps:
		var t:=float(i+1)/float(steps)
		var next:=_curve(a,b,c,t)
		var dir:=next-prev
		if dir.length_squared()<.00000001:
			prev=next
			continue
		dir=dir.normalized()
		var side:=dir.cross(Vector3.UP)
		if side.length_squared()<.0000001: side=dir.cross(Vector3.FORWARD)
		side=side.normalized()
		var normal:=side.cross(dir).normalized()
		var w0:=width*lerpf(1.,.22,float(i)/float(steps))
		var w1:=width*lerpf(1.,.22,t)
		var v0:=float(i)/float(steps)
		var v1:=t
		var p00:=prev-side*w0
		var p01:=prev+side*w0
		var p10:=next-side*w1
		var p11:=next+side*w1
		var flow:=Color(dir.x*.5+.5,dir.y*.5+.5,dir.z*.5+.5,1.)
		_strand_vertex(st,p00,normal,Vector2(0,v0),flow)
		_strand_vertex(st,p01,normal,Vector2(1,v0),flow)
		_strand_vertex(st,p11,normal,Vector2(1,v1),flow)
		_strand_vertex(st,p00,normal,Vector2(0,v0),flow)
		_strand_vertex(st,p11,normal,Vector2(1,v1),flow)
		_strand_vertex(st,p10,normal,Vector2(0,v1),flow)
		prev=next

static func _strand_vertex(st:SurfaceTool,point:Vector3,normal:Vector3,uv:Vector2,flow:Color)->void:
	st.set_normal(normal)
	st.set_uv(uv)
	st.set_custom(0,flow)
	st.add_vertex(point)

static func flyaway_mesh(index:int,style:int,gathered:bool)->ArrayMesh:
	var key:=Vector3i(index,style,int(gathered))
	if flyaways.has(key): return flyaways[key]
	var levels:Vector4=FACE_LEVELS[index/2]
	var shape:Vector3=FACIAL_SHAPES[index]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	for n in 84:
		var spin:=float(n)
		var angle:=TAU*(spin+.37*sin(spin*2.3))/84.
		var front:=maxf(-sin(angle),0.)
		if front>.88 and n%2==0:continue
		var root_v:=.026+.05*fposmod(sin(spin*4.17)*43758.5,1.)
		var root:Vector3=head_point(angle,root_v,shape,levels,style)
		var outward:=(root-Vector3.UP*.023).normalized()
		var along:=Vector3(-sin(angle),0.,cos(angle))
		var length:=lerpf(.013,.004,front)*(.67+.35*cos(spin*3.7))
		var tip:=head_point(angle,.0,shape,levels,style)+outward*.0007+along*sin(spin*1.7)*.005-Vector3.UP*length
		var mid:=root.lerp(tip,.5)+outward*.002+along*sin(spin*.93)*.0018
		_ribbon(st,root,mid,tip,lerpf(.00019,.00043,fposmod(sin(spin*8.2)*13.7,1.)))
	if gathered:
		var bun:Vector3=[Vector3(.003,.147,.038),Vector3(-.004,.107,.091),Vector3(.006,.134,.076),Vector3(-.005,.139,.062)][style]
		for n in 8:
			var a:=TAU*float(n)/8.
			var root:=bun+Vector3(cos(a)*.02,.008,sin(a)*.018)
			var tip:=root+Vector3(cos(a)*.01,.012,sin(a)*.009)
			_ribbon(st,root,root.lerp(tip,.5)+Vector3(0,.004,0),tip,.00022)
	flyaways[key]=st.commit()
	return flyaways[key]

static func ear(side:int)->Mesh:
	if ears.has(side): return ears[side]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# An outward helix surrounds the recessed concha, with a fuller earlobe.
	var radii:=[.013,.27,.49,.62,.74,.87,.97,1.,.92]
	var offsets:=[.006,.005,.010,.012,.009,.015,.016,.011,.003]
	for row in range(radii.size()-1):
		for j in 28:
			for k in [0,1,2,1,3,2]:
				var r:float=radii[row+(k>>1)]
				var a:float=side*TAU*(j+k%2)/28.
				var y:=r*cos(a)*.029
				var z:=r*sin(a)*(.015+.003*cos(a))+.18*y
				var x:float=offsets[row+(k>>1)]-.011*smoothstep(0.,.028,-y)-.38*z
				st.set_uv(Vector2(.5+.5*r*sin(a),.5+.5*r*cos(a)))
				st.add_vertex(Vector3(side*x,y,z))
	st.generate_normals()
	st.index()
	ears[side]=st.commit()
	return ears[side]

static func portrait_index(person:Dictionary)->int:
	var age:int=person.age
	var band:=0
	for boundary:int in [5,12,18,28,40,58,77]:
		if age<boundary: break
		band+=1
	return band*2+int(person.variant)

static func skin_material(index:int,skin:Color,tone:int,part:int)->ShaderMaterial:
	var key:=Vector3i(index,tone,part)
	if not skins.has(key):
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://atlas/resident_face.gdshader")
		var portraits:Texture2D=YOUNG_PORTRAITS if index<8 else ADULT_PORTRAITS
		var size:=portraits.get_size()
		var columns:Vector4=PORTRAIT_FEATURES[index][0]
		mat.set_shader_parameter("faces",portraits)
		mat.set_shader_parameter("eyes",columns/Vector4(size.x,size.x,size.x,size.y))
		mat.set_shader_parameter("features",PORTRAIT_FEATURES[index][1]/size.y)
		mat.set_shader_parameter("levels",FACE_LEVELS[index/2])
		mat.set_shader_parameter("complexion",skin)
		mat.set_shader_parameter("part",part)
		skins[key]=mat
	if part == 0 and Wardrobe.material_motion: return skins[key].duplicate() as ShaderMaterial
	return skins[key]

static func express(face:MeshInstance3D,person:Dictionary,talking:bool,attention:float=.0)->void:
	if face==null: return
	var voice:=int(person.get("voice",0))
	var smile:=.12
	var frown:=0.
	var surprise:=0.
	match voice:
		0,7:
			smile=.46
		1:
			smile=.05
		3:
			smile=.04
			frown=.20
		4:
			smile=.18
			surprise=.24
		5:
			smile=.30
		6:
			frown=.26
			smile=.02
		_:
			smile=.20
	if talking:attention=1.
	smile=minf(1.,smile+.20*attention)
	frown*=1.-.65*attention
	surprise*=1.-.6*attention
	Wardrobe.set_motion(face,&"smile",smile)
	Wardrobe.set_motion(face,&"frown",frown)
	Wardrobe.set_motion(face,&"surprise",surprise)
	Wardrobe.set_motion(face,&"speech",1. if talking else 0.)

static func body_metrics(person:Dictionary,role:String)->Dictionary:
	var female:bool=int(person.variant)==1
	var age:int=int(person.age)
	var form:int=int(person.form)
	var adult:=age>=18
	var mass:float=[.92,1.00,1.12,.97,1.06][form]
	var labor:bool=role in LABOR_ROLES
	var growth:=clampf((age-1)/17.,0.,1.)
	var shoulder:=mass*(.93 if female and adult else 1.07 if adult else 1.)*(1.06 if labor else 1.)
	var hip:=mass*(1.09 if female and adult else .95 if adult else 1.)
	var waist:=mass*(1.07 if form==2 else .94 if form==0 else 1.)*(1.03 if age>=60 else 1.)
	var limb:=lerpf(.90,1.12,(mass-.92)/.20)*(1.08 if labor else 1.)
	if age<18: limb*=lerpf(.70,1.,growth)
	return {"mass":mass,"shoulder":shoulder,"hip":hip,"waist":waist,"limb":limb,"labor":labor}

static func shape_figure(actor:Node3D,arms:Array,legs:Array,person:Dictionary,role:String)->void:
	var metrics:=body_metrics(person,role)
	actor.set_meta("body",metrics)
	var attire:=actor.get_node_or_null("Attire") as Node3D
	if attire:
		attire.scale=Vector3(metrics.shoulder,1.,lerpf(metrics.waist,metrics.hip,.5))
	for arm:Node3D in arms:
		arm.scale.x=metrics.limb
		arm.scale.z=metrics.limb
	var female:bool=int(person.variant)==1 and int(person.age)>=18
	for leg:Node3D in legs:
		leg.scale.x=metrics.limb*(1.05 if female else 1.)
		leg.scale.z=metrics.limb

static func pin_mesh()->ArrayMesh:
	if hair_pin: return hair_pin
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:=[Vector2(-.074,.0002),Vector2(-.058,.0032),Vector2(.042,.004),
		Vector2(.055,.006),Vector2(.063,.0064),Vector2(.069,.0045),Vector2(.073,.0002)]
	for row in range(rings.size()-1):
		for i in 12:
			for k:int in [0,2,1,1,2,3]:
				var ring:Vector2=rings[row+(k>>1)]
				var angle:=TAU*(i+k%2)/12.
				st.add_vertex(Vector3(ring.x,cos(angle)*ring.y,sin(angle)*ring.y))
	st.generate_normals()
	st.index()
	hair_pin=st.commit()
	return hair_pin

static func build(head:Node3D,person:Dictionary,skin:Color,_ball:Mesh) -> void:
	var index:=portrait_index(person)
	var style:int=person.hair
	var tone:int=person.tone
	var grey:=clampi(floori((int(person.age)-44)/8.),0,6)
	var age_band:=index/2
	var levels:Vector4=FACE_LEVELS[age_band]
	var scalp_key:=Vector2i(index,style)
	if not faces.has(index): faces[index]=head_mesh(FACIAL_SHAPES[index],levels,-1)
	if not scalps.has(scalp_key): scalps[scalp_key]=head_mesh(FACIAL_SHAPES[index],levels,style)
	head.position.y+=lerpf(.023,.032,smoothstep(5.,18.,float(person.age)))
	preload("res://atlas/resident_neck.gd").attach(head,skin_material(index,skin,tone,2))
	var face:=Wardrobe.mesh_part(head,faces[index],skin_material(index,skin,tone,0))
	face.name="Face"
	preload("res://atlas/resident_eyes.gd").fit(face,person)
	Wardrobe.set_motion(face,&"hair_style",float(style))
	Wardrobe.set_motion(face,&"hair_grey",grey/6.)
	Wardrobe.set_motion(face,&"speech",0.)
	express(face,person,false)
	Wardrobe.mesh_part(head,scalps[scalp_key],strands(grey,false,style)).name="Hair"
	Wardrobe.mesh_part(head,flyaway_mesh(index,style,person.age>=15),strands(grey,false,style,true)).name="Flyaways"
	for side:int in [-1,1]:
		var ear_size:=lerpf(.88,1.02,float(age_band)/7.)
		var ear_y:=clampf(lerpf(levels.y,levels.z,.52),-.020,-.004)
		Wardrobe.mesh_part(head,ear(side),skin_material(index,skin,tone,1),Vector3(side*.083,ear_y,.014),Vector3.ONE*ear_size)
	if person.age<5: return
	if not bun_mesh:
		bun_mesh=SphereMesh.new()
		bun_mesh.radial_segments=36
		bun_mesh.rings=22
	var gathered:=strands(grey,true,style)
	var coiled:=preload("res://atlas/resident_coil.gd").mesh(style)
	if person.age<15:
		for side:int in [-1,1]:
			var knot:=Wardrobe.mesh_part(head,coiled,gathered,Vector3(side*.056,.113,.040),Vector3(.061,.051,.062))
			knot.rotation.z=side*.22
		return
	var bun:Vector3=[Vector3(.003,.147,.038),Vector3(-.004,.107,.091),Vector3(.006,.134,.076),Vector3(-.005,.139,.062)][style]
	var bun_scale:Vector3=[Vector3(.080,.072,.092),Vector3(.088,.061,.086),Vector3(.077,.078,.084),Vector3(.089,.067,.099)][style]
	var top:=Wardrobe.mesh_part(head,coiled,gathered,bun+Vector3.UP*.010,bun_scale)
	top.name="Topknot"
	top.rotation.x=.34+style*.09
	if not hair_tie:
		hair_tie=TorusMesh.new()
		hair_tie.inner_radius=.028
		hair_tie.outer_radius=.033
		hair_tie.rings=30
		hair_tie.ring_segments=6
	var tie:=Wardrobe.mesh_part(head,hair_tie,Wardrobe.solid(Color("#634838")),bun+Vector3(0,-.004,-.004))
	tie.name="BunTie"
	tie.rotation.x=top.rotation.x
	if person.variant==1 or style==2:
		var pin:=Wardrobe.mesh_part(head,pin_mesh(),Wardrobe.solid(Color("#a38663")),bun)
		pin.rotation=Vector3(0.,-.24,.18)
	if person.variant==1 and style in [1,2]:
		var tail:=Wardrobe.mesh_part(head,bun_mesh,gathered,Vector3(.018,-.033,.091),Vector3(.068,.281,.054))
		tail.rotation=Vector3(.08,0.,-.10)
