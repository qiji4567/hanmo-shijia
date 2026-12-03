extends RefCounted

const Wardrobe = preload("res://atlas/wardrobe.gd")
static var face: ArrayMesh
static var scalp: ArrayMesh
static var skins := {}
static var hair_materials:Dictionary={}
static var ears:Dictionary={}
static var hair_tie:TorusMesh
const LANDMARKS := [
	Vector4(.340,.410,.601,.776), Vector4(.347,.431,.602,.797),
	Vector4(.343,.388,.600,.769), Vector4(.363,.407,.605,.771),
	Vector4(.374,.458,.637,.771), Vector4(.371,.466,.658,.780),
	Vector4(.373,.415,.612,.749), Vector4(.371,.435,.630,.759)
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

static func profile(t:float,angle:float) -> Vector3:
	var y:=.0125+sin(t)*.1305
	var i:=1
	while i<SKULL.size()-1 and y>SKULL[i].x: i+=1
	var lower:Vector4=SKULL[i-1]
	var upper:Vector4=SKULL[i]
	var ring:=lower.cubic_interpolate(upper,SKULL[maxi(0,i-2)],SKULL[mini(i+1,SKULL.size()-1)],clampf(inverse_lerp(lower.x,upper.x,y),0.,1.))
	var around:=sin(angle)
	var x:=cos(angle)*ring.y
	var z:=around*(ring.z if around<0. else ring.w)
	var bridge:=.016*exp(-pow(x/.016,2.)-pow((y-.006)/.044,2.))
	var tip:=.022*exp(-pow(x/.016,2.)-pow((y+.021)/.016,2.))
	var cheeks:=.010*exp(-pow((absf(x)-.052)/.024,2.)-pow((y+.011)/.034,2.))
	var chin:=.010*exp(-pow(x/.033,2.)-pow((y+.088)/.021,2.))
	var lids:=.006*exp(-pow((absf(x)-.033)/.021,2.)-pow((y-.024)/.007,2.))
	var orbit:=-.007*exp(-pow((absf(x)-.037)/.021,2.)-pow((y-.027)/.018,2.))
	var nostrils:=.009*exp(-pow((absf(x)-.014)/.008,2.)-pow((y+.025)/.011,2.))
	var lips:=.008*exp(-pow(x/.028,2.)-pow((y+.059)/.012,2.))
	z-=smoothstep(0.,.7,-around)*(bridge+tip+cheeks+chin+lids+orbit+nostrils+lips)
	return Vector3(x,y,z)

static func head_point(lat:float,angle:float,hair:bool,v:float)->Vector3:
	var p:=profile(lat,angle)
	if hair:
		var sweep:=angle+.095*sin(v*4.+angle)
		var ridges:=.008*cos(sweep*13.)+.003*sin(sweep*27.)
		p*=Vector3(1.055+ridges,1.047+ridges,1.067+ridges)
		p.y+=.004
	return p

static func head_mesh(hair:bool) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES:=72
	const RINGS:=48
	for i in SIDES:
		for j in RINGS:
			for k in [0,1,2,1,3,2]:
				var u:=float(i+k%2)/SIDES
				var angle:=TAU*u
				var v:=float(j+(k>>1))/RINGS
				var lat:=lerpf(-PI/2.,PI/2.,v)
				if hair:
					var front:=maxf(-sin(angle),0.)
					var hairline:=lerpf(-.073,.092,pow(front,.68))
					hairline-=.023*exp(-pow((front-.27)/.12,2.))
					hairline=lerpf(hairline,.037,exp(-pow(sin(angle)/.235,2.)))
					hairline+=.0027*sin(angle*27.)+.002*sin(angle*9.)
					lat=lerpf(asin((hairline-.0125)/.1305),PI/2.,v)
				var p:=head_point(lat,angle,hair,v)
				var across:=head_point(lat,angle+.002,hair,v)-head_point(lat,angle-.002,hair,v)
				var vertical:=head_point(minf(lat+.004,PI*.5),angle,hair,v)-head_point(maxf(lat-.004,-PI*.5),angle,hair,v)
				st.set_normal(vertical.cross(across).normalized())
				st.set_uv(Vector2(u,v))
				st.add_vertex(p)
	st.index()
	return st.commit()

static func strands(grey:bool,knot:bool)->ShaderMaterial:
	var key:=Vector2i(int(grey),int(knot))
	if not hair_materials.has(key):
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://atlas/resident_hair.gdshader")
		mat.set_shader_parameter("greying",grey)
		mat.set_shader_parameter("knot",knot)
		hair_materials[key]=mat
	return hair_materials[key]

static func ear(side:int)->Mesh:
	if ears.has(side): return ears[side]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# An outward helix surrounds the recessed concha, with a fuller earlobe.
	var radii:=[.015,.37,.60,.78,.91,1.0,.97]
	var offsets:=[.008,.009,.011,.014,.0135,.011,.005]
	for row in range(radii.size()-1):
		for j in 28:
			for k in [0,1,2,1,3,2]:
				var r:float=radii[row+(k>>1)]
				var a:float=side*TAU*(j+k%2)/28.
				var y:=r*cos(a)*.030
				var z:=r*sin(a)*.016+.24*y
				var x:float=offsets[row+(k>>1)]+.004*smoothstep(0.,.028,-y)
				st.set_uv(Vector2((.102 if side>0 else .898)+side*z*1.42,.535-y*4.13))
				st.add_vertex(Vector3(side*x,y,z))
	st.generate_normals()
	st.index()
	ears[side]=st.commit()
	return ears[side]

static func skin_material(person:Dictionary,skin:Color,part:int)->ShaderMaterial:
	var age:int=person.age
	var band:=2 if age<15 else (1 if age>=57 else (3 if age>=39 else 0))
	var idx:=int(person.variant)+band*2
	var key:=Vector3i(idx,int(person.tone),part)
	if not skins.has(key):
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://atlas/resident_face.gdshader")
		var faces:Texture2D=preload("res://atlas/surfaces/resident_faces.jpg") if idx<4 else preload("res://atlas/surfaces/resident_faces_youth_and_middle.png")
		mat.set_shader_parameter("faces",faces)
		mat.set_shader_parameter("tile",Vector2(idx%2,idx/2%2))
		mat.set_shader_parameter("landmarks",LANDMARKS[idx])
		mat.set_shader_parameter("complexion",skin)
		mat.set_shader_parameter("part",part)
		skins[key]=mat
	return skins[key]

static func build(head:Node3D,person:Dictionary,skin:Color,ball:Mesh,box:Mesh) -> void:
	if face==null:
		face=head_mesh(false)
		scalp=head_mesh(true)
	Wardrobe.mesh_part(head,ball,skin_material(person,skin,2),Vector3(0,-.127,.018),Vector3(.104,.153,.105))
	Wardrobe.mesh_part(head,face,skin_material(person,skin,0))
	Wardrobe.mesh_part(head,scalp,strands(person.age>=54,false))
	for side:int in [-1,1]:
		Wardrobe.mesh_part(head,ear(side),skin_material(person,skin,1),Vector3(side*.081,-.007,.010))
	if person.age<15:
		for side in [-1,1]:
			Wardrobe.mesh_part(head,ball,strands(false,true),Vector3(side*.067,.115,.024),Vector3(.066,.063,.073))
		return
	var bun:Vector3=[Vector3(0,.148,.019),Vector3(0,.104,.089),Vector3(0,.128,.076),Vector3(0,.139,.060)][person.hair]
	var top:=Wardrobe.mesh_part(head,ball,strands(person.age>=54,true),bun,Vector3(.098,.080,.099))
	top.rotation.x=.34
	if not hair_tie:
		hair_tie=TorusMesh.new()
		hair_tie.inner_radius=.030
		hair_tie.outer_radius=.035
		hair_tie.rings=30
		hair_tie.ring_segments=6
	Wardrobe.mesh_part(head,hair_tie,Wardrobe.solid(Color("#82684a")),bun+Vector3(0,-.020,.005)).rotation.x=.39
	if person.variant==1:
		var pin:=Wardrobe.mesh_part(head,box,Wardrobe.solid(Color("#a7885c")),bun,Vector3(.149,.009,.009))
		pin.rotation.z=.18
		if person.hair in [1,2]:
			var tail:=Wardrobe.mesh_part(head,ball,strands(person.age>=54,true),Vector3(.018,-.051,.089),Vector3(.076,.32,.068))
			tail.rotation.z=-.10
	elif person.hair==2:
		Wardrobe.mesh_part(head,box,Wardrobe.solid(Color("#b29b73")),bun,Vector3(.146,.011,.01)).rotation.z=.18
