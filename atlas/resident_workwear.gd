extends RefCounted

const Wardrobe = preload("res://atlas/wardrobe.gd")
static var hand_shapes:Dictionary={}
static var forearm_shape:ArrayMesh
static var hand_materials:Dictionary={}
static var apron:ArrayMesh
static var headband:ArrayMesh
static var hat_shape:ArrayMesh
static var clerk_cap_shape:ArrayMesh
static var straw:ShaderMaterial
static var fabrics:Dictionary={}
static var cloth_wind := Vector2(1.6, 0.35)
static var cloth_wet := 0.
static var dough_surface:ShaderMaterial
static var dough_shape:ArrayMesh
static var shoe_shape:ArrayMesh
static var shoe_material:ShaderMaterial
static var soft_shoe_material:ShaderMaterial

# Height, half-width, toe reach and heel reach from the ankle.
const SHOE_PROFILE := [
	Vector4.ZERO, Vector4(.0,.055,.157,.077),
	Vector4(.003,.062,.166,.083), Vector4(.012,.065,.169,.085),
	Vector4(.018,.062,.165,.082), Vector4(.031,.060,.157,.079),
	Vector4(.053,.055,.133,.074), Vector4(.076,.050,.096,.068),
	Vector4(.100,.057,.070,.069), Vector4(.115,.059,.068,.068),
	Vector4(.117,.055,.063,.062), Vector4(.096,.048,.052,.054)
]

static func attach_shoe(leg:Node3D,age:=18)->void:
	if not shoe_shape:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SIDES := 40
		for row in range(SHOE_PROFILE.size()-1):
			for i in SIDES:
				for corner in [0,1,2,1,3,2]:
					var ring:Vector4=SHOE_PROFILE[row+(corner>>1)]
					var u:=float(i+corner%2)/SIDES
					var across:=cos(TAU*u)
					var along:=sin(TAU*u)
					var ankle:=smoothstep(.051,.115,ring.x)
					var heel_taper:=1.-.22*smoothstep(-.15,.86,along)*(1.-ankle)
					var roundness:=lerpf(.75,1.,ankle)
					var x:=signf(across)*pow(absf(across),roundness)*ring.y*heel_taper
					var z:=signf(along)*pow(absf(along),roundness)*(ring.z if along<0. else ring.w)
					var y:=-.650+ring.x+.006*ankle*along
					st.set_uv(Vector2(u,ring.x))
					st.add_vertex(Vector3(x,y,z))
		st.generate_normals()
		st.index()
		shoe_shape=st.commit()
		shoe_material=ShaderMaterial.new()
		shoe_material.shader=preload("res://atlas/resident_shoe.gdshader")
		shoe_material.set_shader_parameter("linen",preload("res://atlas/surfaces/ramie.jpg"))
		soft_shoe_material=shoe_material.duplicate()
		soft_shoe_material.set_shader_parameter("soft",true)
	Wardrobe.mesh_part(leg,shoe_shape,soft_shoe_material if age<8 else shoe_material).name="ClothShoe"

static func straw_hat(head:Node3D)->void:
	if not hat_shape:
		var profile:=[Vector2(.002,.260),Vector2(.023,.259),Vector2(.052,.237),Vector2(.093,.203),
			Vector2(.157,.158),Vector2(.226,.120),Vector2(.293,.091),Vector2(.338,.080),Vector2(.347,.076),
			Vector2(.348,.072),Vector2(.334,.067),Vector2(.289,.080),Vector2(.218,.108),Vector2(.153,.147),
			Vector2(.090,.190),Vector2(.046,.231),Vector2(.016,.249),Vector2(.002,.249)]
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in range(profile.size()-1):
			for j in 96:
				for k:int in [0,1,2,1,3,2]:
					var ring:Vector2=profile[row+(k>>1)]
					var u:float=(j+k%2)/96.
					var angle:=TAU*u
					var sag:=.008*sin(3.*angle+.8)*pow(ring.x/.348,2.)
					st.set_uv(Vector2(u,ring.x/.348))
					st.add_vertex(Vector3(cos(angle)*ring.x,ring.y+sag,sin(angle)*ring.x*.95))
		st.generate_normals()
		st.index()
		hat_shape=st.commit()
		straw=ShaderMaterial.new()
		straw.shader=preload("res://atlas/resident_straw.gdshader")
	Wardrobe.mesh_part(head,hat_shape,straw)

static func clerk_cap(head:Node3D)->void:
	if not clerk_cap_shape:
		# Bottom binding, fitted sides and the crown over the tied hair.
		var rings:=[Vector4(.074,.089,.082,.004),Vector4(.077,.097,.087,.004),
			Vector4(.087,.101,.090,.005),Vector4(.096,.100,.091,.007),
			Vector4(.119,.098,.095,.009),Vector4(.149,.093,.095,.016),
			Vector4(.176,.083,.091,.024),Vector4(.202,.073,.080,.035),
			Vector4(.224,.057,.064,.041),Vector4(.240,.038,.044,.041),
			Vector4(.248,.018,.022,.038),Vector4(.249,.001,.001,.037)]
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in range(rings.size()-1):
			for i in 56:
				for k:int in [0,1,2,1,3,2]:
					var ring:Vector4=rings[row+(k>>1)]
					var u:=(i+k%2)/56.
					var angle:=u*TAU
					var v:=(ring.x-.074)/.175
					var fold:=1.+sin(v*PI)*(.022*cos(6.*angle)+.012*sin(11.*angle))
					var y:=ring.x+.012*sin(angle)*pow(1.-v,2.)
					st.set_uv(Vector2(u,1.-v))
					st.add_vertex(Vector3(cos(angle)*ring.y*fold,y,ring.w+sin(angle)*ring.z*fold))
		st.generate_normals()
		st.index()
		clerk_cap_shape=st.commit()
	Wardrobe.mesh_part(head,clerk_cap_shape,fabric(Color("#302d30"),0.))

static func dough(parent:Node3D)->MeshInstance3D:
	if not dough_surface:
		dough_surface=ShaderMaterial.new()
		dough_surface.shader=preload("res://atlas/resident_dough.gdshader")
	if not dough_shape:
		var mesh:=SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in 20:
			for j in 44:
				for k:int in [0,1,2,1,3,2]:
					var u:=(j+k%2)/44.
					var v:=(row+(k>>1))/20.
					var a:=u*TAU
					var lat:=(v-.5)*PI
					var swell:=1.+.045*sin(3.*a+.6)+.026*cos(5.*a+2.*v)
					var x:=.5*cos(lat)*cos(a)*swell
					var z:=.5*cos(lat)*sin(a)*swell
					var crease:=.095*exp(-pow((z-.08*sin(x*10.))/.037,2.))*smoothstep(.2,.8,v)
					mesh.set_uv(Vector2(u,v))
					mesh.add_vertex(Vector3(x,.5*sin(lat)-crease,z))
		mesh.generate_normals()
		mesh.index()
		dough_shape=mesh.commit()
	var loaf:=Wardrobe.mesh_part(parent,dough_shape,dough_surface)
	loaf.name="工作面团"
	return loaf

# Keep both wrists on the actual board after applying the resident's stature
# and leaning pose. The elbow bends forward in the shoulder's vertical plane.
static func reach(arm:Node3D,world_target:Vector3,palm_pitch:float)->void:
	var actor:Node3D=arm.get_parent()
	var target:=actor.to_local(world_target)-arm.position
	var elbow:Node3D=arm.get_meta("elbow")
	var wrist:Node3D=arm.get_meta("wrist")
	var upper:float=-elbow.position.y
	var lower:float=-wrist.position.y
	var length:=clampf(target.length(),absf(upper-lower)+.001,upper+lower-.001)
	var horizontal:=Vector2(target.x,target.z).length()
	var pitch:=atan2(horizontal,-target.y)-acos(clampf((upper*upper+length*length-lower*lower)/(2.*upper*length),-1.,1.))
	var bend:=acos(clampf((length*length-upper*upper-lower*lower)/(2.*upper*lower),-1.,1.))
	arm.rotation=Vector3(pitch,atan2(-target.x,-target.z),0.)
	elbow.rotation=Vector3(bend,0.,0.)
	wrist.rotation=Vector3(palm_pitch-pitch-bend-actor.rotation.x,0.,0.)

static func kneading(person:Array,direction:Vector2,board_y:float,press:float,slice:bool)->void:
	var actor:Node3D=person[0]
	var forward:=Vector3(direction.x,0,direction.y)
	var side:=forward.cross(Vector3.UP)
	var town:=actor.get_parent_node_3d()
	var base:=Vector3(actor.position.x,board_y,actor.position.z)
	for j in 2:
		var right:=1. if j==1 else -1.
		var wrist_target:=base+forward*(.423+.042*press)+side*(right*(.10-.018*press))
		wrist_target.y+=.065+.058*(1.-press)
		var pitch:=PI*.5-.08
		if slice and j==1:
			wrist_target.y+=.084+.085*(1.-press)
			pitch=.61
		reach(person[4][j],town.to_global(wrist_target),pitch)

static func skin_section(st:SurfaceTool,start:Vector3,direction:Vector3,reach:float,radii:Array)->void:
	var x_axis:=Vector3(-direction.y,direction.x,0.).normalized()
	for row in range(radii.size()-1):
		for j in 28:
			for k:int in [0,2,1,1,2,3]:
				var index:=row+(k>>1)
				var ring:Vector3=radii[index]
				var a:float=TAU*(j+k%2)/28.
				var center:=start+direction*reach*ring.y
				st.add_vertex(center+x_axis*cos(a)*ring.x+Vector3.BACK*sin(a)*ring.z)

static func hand(side:int)->Mesh:
	if hand_shapes.has(side): return hand_shapes[side]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	skin_section(st,Vector3.ZERO,Vector3.DOWN,.081,[Vector3(.023,-.06,.018),Vector3(.029,.21,.021),
		Vector3(.037,.49,.023),Vector3(.039,.77,.020),Vector3(.034,.94,.016),Vector3(.017,1.01,.010)])
	for finger in 4:
		var x:float=side*[-.027,-.009,.009,.026][finger]
		var reach:float=[.061,.066,.061,.046][finger]
		var diameter:float=[.018,.019,.017,.015][finger]
		var r:=diameter*.52
		var knuckle:=Vector3(x,-.071+.005*absf(finger-1.),-.001)
		var axis:=Vector3(x*.72,-1.,.065).normalized()
		skin_section(st,knuckle,axis,reach,[Vector3(r,0.,r),Vector3(r*1.08,.23,r),Vector3(r*.91,.40,r*.91),
			Vector3(r*.97,.54,r*.97),Vector3(r*.84,.78,r*.88),Vector3(r*.79,.91,r*.81),Vector3(.001,1.,.001)])
	skin_section(st,Vector3(-side*.027,-.023,.004),Vector3(-side*.46,-.87,.11).normalized(),.066,
		[Vector3(.017,0.,.014),Vector3(.015,.30,.014),Vector3(.011,.55,.012),Vector3(.010,.84,.011),Vector3(.001,1.,.001)])
	st.generate_normals()
	st.index()
	hand_shapes[side]=st.commit()
	return hand_shapes[side]

static func attach_arm(shoulder:Node3D,side:int,skin:Color,flour:bool)->void:
	var elbow:=Node3D.new()
	elbow.name="Elbow"
	elbow.position.y=Wardrobe.ELBOW_Y
	shoulder.add_child(elbow)
	shoulder.set_meta("elbow",elbow)
	var wrist:=Node3D.new()
	wrist.name="Wrist"
	wrist.position.y=-.221
	elbow.add_child(wrist)
	shoulder.set_meta("wrist",wrist)
	var k:=[skin,flour]
	if not hand_materials.has(k):
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://atlas/resident_hand.gdshader")
		mat.set_shader_parameter("tone",skin)
		mat.set_shader_parameter("floured",flour)
		hand_materials[k]=mat
	var fingers:=hand(side)
	if not forearm_shape:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		skin_section(st,Vector3.ZERO,Vector3.DOWN,.221,[Vector3(.040,-.07,.043),Vector3(.045,.22,.046),
			Vector3(.041,.45,.041),Vector3(.031,.70,.031),Vector3(.024,1.04,.019)])
		st.generate_normals()
		st.index()
		forearm_shape=st.commit()
	Wardrobe.mesh_part(elbow,forearm_shape,Wardrobe.solid(skin))
	Wardrobe.mesh_part(wrist,fingers,hand_materials[k])

static func fabric(tint:Color,flour:float)->ShaderMaterial:
	var key:=[tint,flour]
	if not fabrics.has(key):
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://atlas/resident_linen.gdshader")
		mat.set_shader_parameter("linen",preload("res://atlas/surfaces/ramie.jpg"))
		mat.set_shader_parameter("tint",tint)
		mat.set_shader_parameter("flour",flour)
		mat.set_shader_parameter("weather_wind",cloth_wind)
		mat.set_shader_parameter("wetness",cloth_wet)
		fabrics[key]=mat
	return Wardrobe.wearable(fabrics[key])

static func set_wind(wind:Vector2)->void:
	cloth_wind=wind
	for mat:ShaderMaterial in fabrics.values():
		mat.set_shader_parameter("weather_wind",wind)

static func set_wet(wet:float)->void:
	cloth_wet=clampf(wet,0.,1.)
	for mat:ShaderMaterial in fabrics.values():
		mat.set_shader_parameter("wetness",cloth_wet)

static func apron_shape()->Mesh:
	if apron: return apron
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 18:
		for col in 25:
			for k:int in [0,1,2,1,3,2]:
				var u:=(col+k%2)/25.
				var v:=(row+(k>>1))/18.
				var across:=u*2.-1.
				var x:=across*lerpf(.145,.191,v)+.011*v*v
				var pleat:=sin(across*13.+v*1.3)*(.003+.008*v)+.003*sin(across*28.-v)
				var y:=.982-v*(.517+.013*sin(across*5.)+.017*across)
				var z:=-sqrt(maxf(.06,1.-.70*across*across))*(.162+.050*v)+pleat
				st.set_uv(Vector2(u,v))
				st.add_vertex(Vector3(x,y,z))
	st.generate_normals()
	st.index()
	apron=st.commit()
	return apron

static func band_shape()->Mesh:
	if headband: return headband
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 5:
		for col in 60:
			for k:int in [0,1,2,1,3,2]:
				var u:=(col+k%2)/60.
				var v:=(row+(k>>1))/5.
				var a:=u*TAU
				var y:=lerpf(.001,.078,(-sin(a)+1.)*.5)+(v-.5)*.026+.002*sin(a*4.)
				var r:=sqrt(maxf(0.,1.-pow(y/.137,2.)))+.022*sin(v*PI)
				st.set_uv(Vector2(u,v))
				st.add_vertex(Vector3(cos(a)*r*.105,y,sin(a)*r*.100))
	st.generate_normals()
	st.index()
	headband=st.commit()
	return headband

static func dress_worker(actor:Node3D,head:Node3D,role:String,variant:int)->void:
	if role not in ["饼师","庖人","磨工","陶工","木匠","染工"]: return
	var baking:=role=="饼师" or role=="庖人"
	var shade:Color=[Color("#978366"),Color("#aa9879"),Color("#8e8775")][variant%3]
	Wardrobe.mesh_part(actor,apron_shape(),fabric(shade,1. if baking else .0))
	if baking:
		Wardrobe.mesh_part(head,band_shape(),fabric(Color("#9b917e"),.2))
