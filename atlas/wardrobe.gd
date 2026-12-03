extends RefCounted

const TOTAL := 100000
const SAVE_PATH := "user://town_wardrobe.cfg"
const CUTS := ["短褐", "直裾袍", "窄袖襦", "长襦", "广袖袍", "束口袍", "重缘袍", "褶裳", "深衣", "宽褐"]
const DYES := ["靛青","朱砂","黛紫","栀黄","松青","赭石","烟灰","月白","枣红","栗褐"]
const DYE_COLORS := ["#3b5872","#aa4c39","#6d5877","#c69c50","#4d7266","#ac6d4e","#808385","#d4ccb9","#793b49","#715445"]
const WEAVES := ["素织","细条","菱格","折线","散珠","井纹","水波","错斜","麦穗","连环"]
const EDGES := ["玄黑","赤铜","朱红","玉白","青碧","藤紫","靛蓝","草黄","桑褐","银灰"]
const EDGE_COLORS := ["#302d29","#b87544","#bc5044","#e6dbbd","#579383","#8b6c93","#466584","#c6a85b","#80694b","#b0b7ae"]
const BELTS := ["素绦","长绦","双绦","结绦","单囊","双囊","环佩","双环","竹牍","囊佩"]
const OPTIONS := [CUTS,DYES,WEAVES,EDGES,BELTS]
# A cut changes the hem height, hem width, cuff width and sleeve length (metres).
const PROPORTIONS := [
	Vector4(.74,.22,.072,.45), Vector4(.24,.25,.10,.49), Vector4(.63,.24,.058,.45),
	Vector4(.52,.24,.096,.49), Vector4(.33,.32,.161,.52), Vector4(.41,.24,.055,.48),
	Vector4(.37,.29,.117,.47), Vector4(.22,.34,.085,.45), Vector4(.16,.285,.12,.50),
	Vector4(.65,.30,.133,.42)
]
const SHADER = preload("res://atlas/wardrobe_cloth.gdshader")
static var meshes := {}
static var materials := {}
static var block := BoxMesh.new()
static var bead := SphereMesh.new()
static var trousers: ArrayMesh
static var sash_mesh:ArrayMesh
static var cloth_materials:Dictionary={}
const ELBOW_Y := -.247

static func decode(number:int) -> PackedInt32Array:
	var n := clampi(number,1,TOTAL)-1
	return PackedInt32Array([n / 1000 % 10, n % 10, n / 10 % 10, n / 100 % 10, n / 10000])

static func encode(parts:PackedInt32Array) -> int:
	return 1+parts[0]*1000+parts[1]+parts[2]*10+parts[3]*100+parts[4]*10000

static func solid(color:Color) -> StandardMaterial3D:
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = .84
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		materials[color] = mat
	return materials[color]

static func fold_at(a:float,y:float,pleats:int)->float:
	var twist:=.28*sin(3.2*y+a*2.)+.14*cos(7.1*y-a)
	var flutes:=.025*cos(a*pleats+twist)+.012*cos(a*(pleats+4)-twist*.77)
	var tension:=.012*sin(y*37.+2.5*sin(a*2.)+a*3.)*(.55+.45*cos(a-1.7))
	return 1.+flutes+tension

static func cloth_profile(rings:Array, pleats:int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 64
	var samples:Array[Vector3]=[]
	for r in range(rings.size()-1):
		var start:Vector3=rings[r]
		var finish:Vector3=rings[r+1]
		var count:=maxi(1,ceili(absf(finish.y-start.y)/.031))
		for step in count: samples.append(start.lerp(finish,float(step)/count))
	samples.append(rings[-1])
	for row in range(samples.size()-1):
		for i in SIDES:
			for corner in [0,1,2,1,3,2]:
				var ring:Vector3 = samples[row + (corner >> 1)]
				var u := float(i+(corner%2))/SIDES
				var a := TAU*u
				var fold:=fold_at(a,ring.y,pleats)
				tool.set_uv(Vector2(u,ring.y))
				tool.add_vertex(Vector3(cos(a)*ring.x*fold,ring.y,sin(a)*ring.z*fold))
	tool.generate_normals()
	tool.index()
	return tool.commit()

static func make_trousers() -> ArrayMesh:
	if trousers==null:
		trousers=cloth_profile([Vector3(.05,-.55,.055),Vector3(.064,-.47,.069),Vector3(.078,-.34,.082),
			Vector3(.075,-.32,.087),Vector3(.084,-.30,.093),Vector3(.099,-.21,.105),
			Vector3(.105,.015,.111),Vector3(.094,.09,.10)],7)
	return trousers

# Project the overlapping ribbon edges onto the same rings as the torso.
static func collar_point(x:float,y:float,rings:Array,pleats:int) -> Vector3:
	var rx := 0.
	var rz := 0.
	for j in range(1,rings.size()):
		var lo:Vector3=rings[j-1]
		var hi:Vector3=rings[j]
		if y <= hi.y:
			var t:=clampf(inverse_lerp(lo.y,hi.y,y),0.,1.)
			rx=lerpf(lo.x,hi.x,t)
			rz=lerpf(lo.z,hi.z,t)
			break
	var a:float = -acos(clampf(x/maxf(.01,rx),-.998,.998))
	var fold:=fold_at(a,y,pleats)
	return Vector3(x*fold,y,sin(a)*rz*fold-.006)

static func collar(rings:Array,pleats:int,underlap:bool=false) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for seam in [[Vector2(.058,1.390),Vector2(-.009,1.267)], [Vector2(-.062,1.390),Vector2(.151,1.005)]]:
		for i in 30:
			for n in [0,1,2,1,3,2]:
				var step:=float(i+(n>>1))/30.
				var p:Vector2=seam[0].lerp(seam[1],step)
				var width:=.054 if underlap else .039
				var v:=collar_point(p.x+((n%2)-.5)*width,p.y,rings,pleats)
				st.set_uv(Vector2(float(n%2)*.13,step*1.8))
				st.add_vertex(v+Vector3.FORWARD*(.003 if underlap else .007))
	st.generate_normals()
	st.index()
	return st.commit()

static func inner_collar(rings:Array,pleats:int)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 16:
		for column in 12:
			for k:int in [0,1,2,1,3,2]:
				var u:=(column+k%2)/12.
				var v:=(row+(k>>1))/16.
				var y:=lerpf(1.276,1.402,v)
				var x:=lerpf(-.062,.057,u)*v
				st.set_uv(Vector2(u*.24,v*.29))
				st.add_vertex(collar_point(x,y,rings,pleats)+Vector3.FORWARD*.003)
	st.generate_normals()
	st.index()
	return st.commit()

static func cut_meshes(cut:int) -> Dictionary:
	if meshes.has(cut): return meshes[cut]
	var s:Vector4 = PROPORTIONS[cut]
	var pleats := 6+cut%5
	var rings := [Vector3(s.y,s.x,s.y*.70),Vector3(s.y*.99,s.x+.035,s.y*.698),
		Vector3(lerpf(s.y,.17,.50),lerpf(s.x,.98,.50),lerpf(s.y*.70,.135,.50)),
		Vector3(.174,.957,.143),Vector3(.150,1.002,.127),Vector3(.181,1.066,.143),Vector3(.193,1.18,.155),
		Vector3(.196,1.289,.143),Vector3(.178,1.340,.122),Vector3(.108,1.379,.092),Vector3(.073,1.405,.074)]
	var coat := cloth_profile(rings,pleats)
	var edge := cloth_profile([Vector3(s.y*1.01,s.x,s.y*.71),Vector3(s.y*1.003,s.x+.026,s.y*.708)],pleats)
	var cuff_end:=-s.w-ELBOW_Y
	var elbow_width:=lerpf(s.z,.077,.47)
	var upper:=cloth_profile([Vector3(elbow_width*.83,ELBOW_Y-.017,elbow_width*.81),
		Vector3(elbow_width,ELBOW_Y+.027,elbow_width),Vector3(.073,-.104,.076),
		Vector3(.072,-.046,.077),Vector3(.061,0,.070),Vector3(.039,.029,.049),Vector3(.006,.048,.008)],8)
	var lower:=cloth_profile([Vector3(s.z,cuff_end,s.z*.88),Vector3(s.z*1.03,cuff_end+.035,s.z*.93),
		Vector3(elbow_width*.91,-.061,elbow_width*.87),Vector3(elbow_width,.004,elbow_width),
		Vector3(elbow_width*.83,.030,elbow_width*.81)],8)
	var cuff:=cloth_profile([Vector3(s.z*1.018,cuff_end-.003,s.z*.91),Vector3(s.z*1.055,cuff_end+.018,s.z*.97)],8)
	meshes[cut] = {"coat":coat,"collar":collar(rings,pleats),"inner":inner_collar(rings,pleats),"lapel":collar(rings,pleats,true),"hem":edge,"sleeve":upper,"forearm":lower,"cuff":cuff}
	var rolls:=cloth_profile([Vector3(.051,-.123,.049),Vector3(.067,-.117,.061),Vector3(.071,-.103,.063),
		Vector3(.060,-.095,.058),Vector3(elbow_width*.98,-.083,elbow_width*.91),Vector3(elbow_width*1.06,-.066,elbow_width),
		Vector3(elbow_width*.94,-.044,elbow_width*.96),Vector3(elbow_width,.004,elbow_width),Vector3(elbow_width*.83,.030,elbow_width*.81)],8)
	meshes[cut]["rolled"]=rolls
	meshes[cut]["tie"]=cloth_profile([Vector3(.066,-.118,.061),Vector3(.068,-.106,.063)],8)
	return meshes[cut]

static func mesh_part(parent:Node3D, mesh:Mesh, mat:Material, pos:=Vector3.ZERO, stretch:=Vector3.ONE) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.position = pos
	part.scale = stretch
	parent.add_child(part)
	return part

static func band(parent:Node3D, box:Mesh, mat:Material, a:Vector3, b:Vector3, width:float, depth:float) -> void:
	var line := mesh_part(parent,box,mat,(a+b)/2.,Vector3(width,a.distance_to(b),depth))
	line.quaternion = Quaternion(Vector3.UP,(b-a).normalized())

static func dyed_cloth(dye:int,pattern:int) -> ShaderMaterial:
	var key:=Vector2i(dye,pattern)
	if cloth_materials.has(key): return cloth_materials[key]
	var dye_color := Color(DYE_COLORS[dye])
	var thread_color := dye_color.lightened(.41) if dye_color.get_luminance()<.50 else dye_color.darkened(.38)
	var cloth := ShaderMaterial.new()
	cloth.shader = SHADER
	cloth.set_shader_parameter("dye",dye_color)
	cloth.set_shader_parameter("thread",thread_color)
	cloth.set_shader_parameter("weave",pattern)
	cloth.set_shader_parameter("flax",preload("res://atlas/surfaces/ramie.jpg"))
	cloth_materials[key]=cloth
	return cloth

static func apply(actor:Node3D, arms:Array, number:int) -> void:
	for host:Node3D in [actor,arms[0],arms[1],arms[0].get_node_or_null("Elbow"),arms[1].get_node_or_null("Elbow")]:
		if not host: continue
		var old := host.get_node_or_null("Attire")
		if old: old.free()
	var parts := decode(number)
	var cut := cut_meshes(parts[0])
	var edge_color := Color(EDGE_COLORS[parts[3]])
	var cloth := dyed_cloth(parts[1],parts[2])
	var edging := solid(edge_color)
	var costume := Node3D.new()
	costume.name = "Attire"
	actor.add_child(costume)
	mesh_part(costume,cut.coat,cloth)
	mesh_part(costume,cut.hem,edging)
	mesh_part(costume,cut.inner,dyed_cloth(7,0))
	mesh_part(costume,cut.lapel,solid(Color("#bba789").lerp(edge_color,.30)))
	var box := block
	var ball := bead
	mesh_part(costume,cut.collar,edging)
	if not sash_mesh:
		sash_mesh=cloth_profile([Vector3(.169,.970,.143),Vector3(.169,.979,.145),Vector3(.166,.988,.142),
			Vector3(.164,.998,.141),Vector3(.170,1.009,.146),Vector3(.167,1.022,.141)],10)
	mesh_part(costume,sash_mesh,edging)
	var style := parts[4]
	var cord := solid(Color("#d3b07b"))
	var leather := solid(Color("#6c4735"))
	var jade := solid(Color("#86af9e"))
	for side in [-1,1]:
		var mounting := Node3D.new()
		mounting.name="Attire"
		arms[0 if side<0 else 1].add_child(mounting)
		mesh_part(mounting,cut.sleeve,cloth)
		var elbow:Node3D=mounting.get_parent().get_node_or_null("Elbow")
		var sleeve_end:=Node3D.new()
		sleeve_end.name="Attire"
		if elbow: elbow.add_child(sleeve_end)
		else:
			mounting.add_child(sleeve_end)
			sleeve_end.position.y=ELBOW_Y
		var rolled:bool=actor.get_meta("kitchen_sleeves",false)
		mesh_part(sleeve_end,cut.rolled if rolled else cut.forearm,cloth)
		mesh_part(sleeve_end,cut.tie if rolled else cut.cuff,edging)
	if style in [1,2,3]:
		band(costume,box,edging,Vector3(.035,.986,-.154),Vector3(.09,.68,-.177),.036,.017)
		if style>=2:
			band(costume,box,edging,Vector3(.022,.987,-.154),Vector3(-.045,.75,-.18),.029,.017)
		if style==3:
			for side in [-1,1]:
				mesh_part(costume,ball,cord,Vector3(.028+side*.035,.984,-.157),Vector3(.087,.047,.043))
	if style in [4,5,9]:
		mesh_part(costume,ball,leather,Vector3(.16,.875,-.123),Vector3(.129,.17,.085))
		mesh_part(costume,ball,cord,Vector3(.16,.94,-.128),Vector3(.072,.042,.083))
		if style==5:
			mesh_part(costume,ball,leather,Vector3(-.16,.87,-.119),Vector3(.128,.17,.083))
	if style in [6,7,9]:
		var ring := TorusMesh.new()
		ring.inner_radius=.026
		ring.outer_radius=.052
		ring.rings=20
		ring.ring_segments=8
		for i in (2 if style==7 else 1):
			var x := -.13+i*.25
			var drop := Vector3(x,.81,-.15)
			band(costume,box,cord,Vector3(x*.88,.985,-.13),drop,.012,.01)
			mesh_part(costume,ring,jade,drop).rotation.x=PI*.5
	if style==8:
		for i in 5:
			mesh_part(costume,box,cord,Vector3(.118+i*.014,.88,-.122),Vector3(.012,.189,.018))
		band(costume,box,leather,Vector3(.113,.92,-.14),Vector3(.184,.92,-.14),.014,.012)
	actor.set_meta("outfit",number)
