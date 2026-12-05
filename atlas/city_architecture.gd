extends RefCounted

# Coordinates, building spans and passages use metres.
const Places = preload("res://atlas/settlement_catalog.gd")
const SURFACE = preload("res://atlas/city_surfaces.gdshader")
const PALETTES = {
	"earth":["#9d8665",2], "stone":["#77746c",4], "lime":["#c8bba0",0],
	"timber":["#614733",3], "vermillion":["#87483b",3], "tile":["#534f48",1],
	"dark_tile":["#464947",1], "ridge":["#57554d",0], "road":["#b49e79",5],
	"paving":["#92897a",4], "reed":["#b09a65",0], "linen":["#b49b77",0],
	"madder":["#9b5340",6], "indigo":["#566971",6], "clay":["#916c54",0],
	"grain":["#c1a46c",0], "leaf":["#73774c",0]
}

# Front step transforms let residents meet outside the actual seed-generated rooms.
var village_doors := {}
var home_porches: Array[Transform3D] = []
var hearth_sites: Array[Dictionary] = []
var door_material: Material
var exposed_surfaces: Array[ShaderMaterial] = []
var _batches: Dictionary = {}
var _shapes: Dictionary = {}
var _materials: Dictionary = {}
var _roof_tools: Dictionary = {}
var _solid: StaticBody3D
var _rng := RandomNumberGenerator.new()

func build(parent:Node3D, seed_value:int, town_name:="",land=null,rank:int=-1)->void:
	_rng.seed=seed_value
	village_doors.clear()
	home_porches.clear()
	hearth_sites.clear()
	_batches.clear()
	_materials.clear()
	exposed_surfaces.clear()
	_roof_tools.clear()
	_solid=StaticBody3D.new()
	_solid.name="WallsAndBuildings"
	_solid.collision_layer=1
	_solid.collision_mask=0
	parent.add_child(_solid)
	_shapes["box"]=BoxMesh.new()
	var pole=CylinderMesh.new()
	pole.radial_segments=12
	pole.top_radius=.5
	pole.bottom_radius=.5
	pole.height=1.
	_shapes["pole"]=pole
	var jar=SphereMesh.new()
	jar.radial_segments=12
	jar.rings=6
	jar.radius=.5
	jar.height=1.
	_shapes["jar"]=jar
	var wheel=TorusMesh.new()
	wheel.inner_radius=.47
	wheel.outer_radius=.58
	wheel.rings=20
	wheel.ring_segments=6
	_shapes["wheel"]=wheel
	var wood_texture=load("res://atlas/surfaces/brown_planks_03.jpg")
	var earthen_texture=load("res://atlas/surfaces/brown_mud_dry.jpg")
	for key in PALETTES:
		var material=ShaderMaterial.new()
		material.shader=SURFACE
		material.set_shader_parameter("base_color",Color(PALETTES[key][0]))
		material.set_shader_parameter("wood_scan",wood_texture)
		material.set_shader_parameter("earth_scan",earthen_texture)
		material.set_shader_parameter("surface_kind",PALETTES[key][1])
		_materials[key]=material
		if key in ["tile","dark_tile","ridge","road","paving"]:
			exposed_surfaces.append(material)
	door_material = _materials["timber"]
	for key in ["tile","dark_tile"]:
		var builder=SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		_roof_tools[key]=builder
	if rank < 0: rank=Places.tier(town_name)
	if rank >= Places.Rank.COUNTY:
		_streets()
		_fortifications()
		_inscription(parent,Vector3(0,5.22,47.95),town_name)
		_yamen(rank)
		_neighbourhoods()
	else:
		_rural_centre(parent,rank,town_name)
	var plaque_height:float=[2.40,2.84,3.05,3.54,4.16,4.72,5.26][rank]
	_inscription(parent,Vector3(0,plaque_height,-28.85),Places.LANDMARKS[rank])
	_workshops(rank)
	_market([1,2,5,4,5,6,6][rank])
	if land!=null:
		land.ground_material.set_shader_parameter("walled",rank >= Places.Rank.COUNTY)
		land.ground_material.set_shader_parameter("market_lane_length",27.+rank*10.)
		_outer_villages(land,rank)
	_cart(_frame(-7.6,0,20.5,-.32))
	if rank >= Places.Rank.TOWN:
		_cart(_frame(12.7,0,-2.8,1.15))
		_cart(_frame(27.,0,26.5,-1.85))
	for key in _batches:
		var parts=key.split("/")
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=_shapes[parts[1]]
		mm.instance_count=_batches[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,_batches[key][i])
		var group=MultiMeshInstance3D.new()
		group.multimesh=mm
		group.material_override=_materials[parts[0]]
		parent.add_child(group)
	for key in _roof_tools:
		if key=="dark_tile" and rank<Places.Rank.COUNTY: continue
		var roof=MeshInstance3D.new()
		roof.mesh=_roof_tools[key].commit()
		roof.material_override=_materials[key]
		parent.add_child(roof)

func _inscription(parent:Node3D,position:Vector3,title:String)->void:
	var plaque=Transform3D(Basis.IDENTITY,position)
	_box("timber",plaque,Vector3.ZERO,Vector3(2.50,.67,.12))
	_box("grain",plaque,Vector3(0,.28,.071),Vector3(2.35,.022,.02))
	_box("grain",plaque,Vector3(0,-.28,.071),Vector3(2.35,.022,.02))
	var font=SystemFont.new()
	font.font_names=PackedStringArray(["KaiTi","Microsoft YaHei","SimHei","PingFang SC","Noto Sans CJK SC"])
	var text=Label3D.new()
	text.font=font
	text.font_size=72
	text.pixel_size=.0064
	text.text=title
	text.outline_size=0
	text.modulate=Color("#d1b479")
	text.position=position+Vector3(0,0,.092)
	parent.add_child(text)

func _frame(x:float,y:float,z:float,angle:=0.)->Transform3D:
	return Transform3D(Basis(Vector3.UP,angle),Vector3(x,y,z))

func _part(kind:String,shape:String,frame:Transform3D,p:Vector3,dimensions:Vector3)->void:
	var key=kind+"/"+shape
	if not _batches.has(key): _batches[key]=[]
	_batches[key].append(frame * Transform3D(Basis.from_scale(dimensions),p))

func _box(kind:String,f:Transform3D,p:Vector3,size:Vector3,blocks:=false)->void:
	_part(kind,"box",f,p,size)
	if blocks: _collision(f,p,size)

func _collision(f:Transform3D,p:Vector3,size:Vector3)->void:
	var collision=CollisionShape3D.new()
	var box=BoxShape3D.new()
	box.size=size
	collision.shape=box
	collision.transform=f.translated_local(p)
	_solid.add_child(collision)

func _beam(kind:String,f:Transform3D,a:Vector3,b:Vector3,breadth:float,height:float)->void:
	var delta=b-a
	if delta.length_squared()<.0001: return
	var up=Vector3.RIGHT if absf(delta.normalized().y)>.98 else Vector3.UP
	var basis=Basis.looking_at(delta.normalized(),up)
	_box(kind,f*Transform3D(basis,(a+b)*.5),Vector3.ZERO,Vector3(breadth,height,delta.length()))

func _roof_vertex(f:Transform3D,width:float,depth:float,rise:float,edge:int,u:float,t:float)->Vector3:
	var half_x=width*.5
	var half_z=depth*.5
	var ridge=maxf(.26,half_x-half_z*.70)
	var xlim=lerpf(half_x,ridge,t)
	var zlim=half_z*(1.-t)
	var x=(u*2.-1.)*xlim
	var z=zlim if edge==0 else -zlim
	if edge>=2:
		x=xlim if edge==2 else -xlim
		z=(u*2.-1.)*zlim
	var corner=pow(absf(2.*u-1.),4.)*(1.-t)*(1.-t)
	var y=rise*(.70*t+.30*t*t)+minf(.48,depth*.04)*corner
	return f*Vector3(x,y,z)

func _tri(tool:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,ua:Vector2,ub:Vector2,uc:Vector2)->void:
	var n=(c-a).cross(b-a)
	if n.length_squared()<.00000001: return
	n=n.normalized()
	if n.y<0:
		var swap=b
		b=c
		c=swap
		var swap_uv=ub
		ub=uc
		uc=swap_uv
		n=-n
	for v in [[a,ua],[b,ub],[c,uc]]:
		tool.set_normal(n)
		tool.set_uv(v[1])
		tool.add_vertex(v[0])

func _hip_roof(f:Transform3D,width:float,depth:float,rise:float,kind:String)->void:
	var tool:SurfaceTool=_roof_tools[kind]
	var ridge=maxf(.26,width*.5-depth*.35)
	for edge in 4:
		var span=width if edge<2 else depth
		var count=maxi(7,ceili(span/1.5))
		for i in count:
			var u0=float(i)/count
			var u1=float(i+1)/count
			var e0=_roof_vertex(f,width,depth,rise,edge,u0,0.)
			var e1=_roof_vertex(f,width,depth,rise,edge,u1,0.)
			_beam("timber",Transform3D.IDENTITY,e0-Vector3.UP*.065,e1-Vector3.UP*.065,.17,.16)
			for j in 5:
				var t0=j*.2
				var t1=(j+1)*.2
				var a=_roof_vertex(f,width,depth,rise,edge,u0,t0)
				var b=_roof_vertex(f,width,depth,rise,edge,u1,t0)
				var c=_roof_vertex(f,width,depth,rise,edge,u0,t1)
				var d=_roof_vertex(f,width,depth,rise,edge,u1,t1)
				var depth_uv=depth*.6
				var ua=Vector2(u0*span,t0*depth_uv)
				var ub=Vector2(u1*span,t0*depth_uv)
				var uc=Vector2(u0*span,t1*depth_uv)
				var ud=Vector2(u1*span,t1*depth_uv)
				_tri(tool,a,b,c,ua,ub,uc)
				_tri(tool,b,d,c,ub,ud,uc)
		if edge<2:
			for u in [0.,1.]:
				for j in 5:
					var a=_roof_vertex(f,width,depth,rise,edge,u,j*.2)
					var b=_roof_vertex(f,width,depth,rise,edge,u,(j+1)*.2)
					_beam("ridge",Transform3D.IDENTITY,a+Vector3.UP*.07,b+Vector3.UP*.07,.18,.18)
	_box("ridge",f,Vector3(0,rise+.11,0),Vector3(2*ridge+.27,.25,.25))
	for side in [-1,1]:
		_beam("ridge",f,Vector3(side*ridge,rise+.10,0),Vector3(side*(ridge+.31),rise+.48,0),.19,.20)

func _column(f:Transform3D,x:float,z:float,start:float,height:float,radius:float,red:bool,blocks:=false)->void:
	_part("stone","pole",f,Vector3(x,start+.1,z),Vector3(radius*2.65,.2,radius*2.65))
	_part("vermillion" if red else "timber","pole",f,Vector3(x,start+height*.5,z),Vector3(2*radius,height,2*radius))
	if blocks: _collision(f,Vector3(x,start+height*.5,z),Vector3(radius*2,height,radius*2))
	if red:
		_box("vermillion",f,Vector3(x,start+height-.15,z),Vector3(radius*3.1,.25,radius*3.1))
		_box("timber",f,Vector3(x,start+height+.05,z),Vector3(radius*4.6,.18,radius*2.8))

func _lattice(f:Transform3D,x:float,z:float,y:float,w:float,h:float)->void:
	_box("timber",f,Vector3(x,y,z),Vector3(w,h,.1))
	_box("linen",f,Vector3(x,y,z+.075),Vector3(w-.15,h-.13,.055))
	for i in range(1,6):
		_box("timber",f,Vector3(x+w*(i/6.-.5),y,z+.12),Vector3(.038,h-.12,.046))
	for i in range(1,4):
		_box("timber",f,Vector3(x,y+h*(i/4.-.5),z+.12),Vector3(w-.12,.04,.05))

func _hall(f:Transform3D,w:float,d:float,h:float,formal:=false,collide:=true,domestic:=false)->void:
	var base=.50 if formal else .22
	var veranda=1.15 if formal else .67
	var cols=5 if formal else (4 if domestic else 3)
	var timber="vermillion" if formal else "timber"
	_box("stone" if formal else "earth",f,Vector3(0,base*.5,0),Vector3(w+.40,base,d+veranda))
	var wall_center := Vector3(0,base+h*.5,-veranda*.34)
	var wall := Vector3(w-.48,h,d-.68)
	var front=(d-.68)*.5-veranda*.34+.02
	var door_w=1.85 if formal else 1.25
	if domestic:
		# A shallow, dark entry lets a person pass behind the wall before the
		# exterior actor is hidden. Keep private rooms closed to the walking camera.
		var recess := .78
		_box("earth",f,wall_center-Vector3.BACK*recess*.5,wall-Vector3.BACK*recess)
		var side_width: float = (wall.x-door_w)*.5
		for side in [-1.,1.]:
			_box("earth",f,Vector3(side*(door_w+side_width)*.5,wall_center.y,front-recess*.5),Vector3(side_width,h,recess))
		if h > 2.2:
			_box("earth",f,Vector3(0,base+(h+2.2)*.5,front-recess*.5),Vector3(door_w,h-2.2,recess))
		_box("timber",f,Vector3(0,base+1.1,front-recess+.03),Vector3(door_w,2.2,.055))
		if collide: _collision(f,wall_center,wall)
	else:
		_box("lime" if formal else "earth",f,wall_center,wall,collide)
		_box(timber,f,Vector3(0,base+1.15,front+.06),Vector3(door_w,2.3,.17))
		_box("ridge",f,Vector3(0,base+1.12,front+.16),Vector3(.049,2.22,.045))
	for side in [-1,1]:
		_lattice(f,side*w*.33,front+.02,base+h*.55,w*.20,h*.39)
	if domestic:
		var porch := f.translated_local(Vector3(0,0,(d+veranda)*.5+1.05))
		home_porches.append(porch)
		var panes: Array[Transform3D] = []
		for side in [-1.,1.]:
			var glass := f.translated_local(Vector3(side*w*.33,base+h*.55,front+.127))
			glass.basis = glass.basis.scaled_local(Vector3(w*.20-.16,h*.39-.14,.006))
			panes.append(glass)
		# A shallow oil cup under the eaves, on a small bracket beside the door.
		var shelf := f.translated_local(Vector3(door_w*.5+.26,base+1.38,front+.32))
		_box("timber",shelf,Vector3(0,-.08,-.04),Vector3(.34,.09,.43))
		_part("clay","jar",shelf,Vector3.ZERO,Vector3(.22,.10,.19))
		hearth_sites.append({"porch":porch, "panes":panes, "door":f.translated_local(Vector3(0,base,front+.06)), "wick":shelf*Vector3(.035,.09,.025),
			"smoke":f*Vector3(-w*.22,base+h+d*.26-.12,-.70)})
	for c in cols:
		var x=w*(float(c)/(cols-1)-.5)
		_column(f,x,(d+veranda)*.5-.16,base,h,.18 if formal else .12,formal,collide)
		if formal: _column(f,x,-d*.5,base,h,.18,true,collide)
	_box(timber,f,Vector3(0,base+h-.08,(d+veranda)*.5-.16),Vector3(w+.42,.27,.28))
	_hip_roof(f.translated_local(Vector3(0,base+h+.15,0)),w+1.75,d+veranda+1.1,d*.26,"dark_tile" if formal else "tile")
	for i in 3:
		_box("stone",f,Vector3(0,.5*base*(1.-i*.28),(d+veranda)*.5+.13+i*.27),Vector3(door_w+.65,base*(1.-i*.28),.30))

func _streets()->void:
	var f=Transform3D.IDENTITY
	_box("road",f,Vector3(0,.018,0),Vector3(10.2,.034,93))
	_box("road",f,Vector3(0,.021,5),Vector3(125,.04,7.4))
	for x in [-35.,35.]:
		_box("road",f,Vector3(x,.016,0),Vector3(3.7,.03,84))
	for z in [-20.,27.]:
		_box("road",f,Vector3(0,.017,z),Vector3(123,.03,3.5))
	for side in [-1.,1.]:
		_box("paving",f,Vector3(side*5.3,.03,3),Vector3(.56,.06,79))
	for z in range(-26,41,6):
		for side in [-1.,1.]:
			_box("stone",f,Vector3(side*5.0,.075,z),Vector3(.29,.13,.53))

func _wall(f:Transform3D,length_m:float)->void:
	var stages=6
	for i in stages:
		var thickness=lerpf(4.3,2.85,float(i)/stages)
		_box("earth",f,Vector3(0,.46+i*.84,0),Vector3(length_m,.93,thickness))
	_collision(f,Vector3(0,2.52,0),Vector3(length_m,5.04,3.6))
	_box("stone",f,Vector3(0,.35,0),Vector3(length_m+.05,.70,4.45))
	_box("earth",f,Vector3(0,5.23,1.18),Vector3(length_m,.48,.54))
	var count=maxi(1,floori(length_m/2.15))
	for i in count:
		var x=(float(i)+.5)*length_m/count-length_m*.5
		_box("earth",f,Vector3(x,5.74,1.18),Vector3(1.18,.63,.57))

func _fortifications()->void:
	for side in [-1.,1.]:
		_wall(_frame(side*33.95,0,45),60.7)
		_wall(_frame(side*64.2,0,0,-side*PI*.5),90.)
	_wall(_frame(0,0,-45,PI),128.)
	for x in [-63.,63.]:
		for z in [-44.,44.]:
			var f=_frame(x,0,z)
			_box("earth",f,Vector3(0,3.17,0),Vector3(6.5,6.34,6.5),true)
			_hall(f.translated_local(Vector3(0,6.32,0)),4.5,3.7,2.55,true,false)
	var gate=_frame(0,0,45)
	for side in [-1.,1.]:
		_box("stone",gate,Vector3(side*4.78,2.52,0),Vector3(2.26,5.04,5.64),true)
		_box("timber",gate,Vector3(side*3.72,2.30,.15),Vector3(.30,4.60,4.20))
		_box("vermillion",gate,Vector3(side*3.95,2.20,-1.2),Vector3(.32,4.4,2.3))
		for stud_z in [-2.1,-1.4,-.7]:
			for stud_y in [.85,2.2,3.55]:
				_part("grain","jar",gate,Vector3(side*3.77,stud_y,stud_z),Vector3(.1,.13,.13))
	# Overhead crossbeams leave a clear 7 m opening at street level.
	_box("timber",gate,Vector3(0,4.93,0),Vector3(13.7,.52,5.45),true)
	# Two overlapping eave levels shelter the bridge and the sentries above.
	for x in [-5.4,-1.9,1.9,5.4]:
		for z in [-2.45,2.45]:
			_column(gate,x,z,5.18,1.27,.24,true)
	_hip_roof(gate.translated_local(Vector3(0,6.58,0)),16.25,7.92,1.64,"dark_tile")
	_hall(gate.translated_local(Vector3(0,7.45,0)),11.1,3.95,2.9,true,false)
	for row in [0.,.42]:
		_box("vermillion",gate,Vector3(0,8.20+row,2.65),Vector3(11.61,.092,.13))
	for i in range(-6,7):
		_box("vermillion",gate,Vector3(i*.93,8.19,2.65),Vector3(.12,1.09,.12))
	for i in range(-8,9):
		var f=gate.translated_local(Vector3(i*.81,0,2.68))
		_box("timber",f,Vector3(0,5.43,.13),Vector3(.35,.29,.5))
		_box("vermillion",f,Vector3(0,5.66,.31),Vector3(.57,.19,.62))
		_box("timber",f,Vector3(0,5.84,.49),Vector3(.75,.18,.75))
	_box("timber",gate,Vector3(0,5.15,2.80),Vector3(14.4,.21,.32))
	for side in [-1.,1.]:
		var que=gate.translated_local(Vector3(side*9.35,0,4.9))
		_box("stone",que,Vector3(0,.32,0),Vector3(3.05,.64,2.85),true)
		_box("earth",que,Vector3(0,3.65,0),Vector3(2.22,6.1,2.08),true)
		_box("timber",que,Vector3(0,6.81,0),Vector3(2.67,.5,2.43))
		_hip_roof(que.translated_local(Vector3.UP*7.1),3.8,3.35,1.16,"dark_tile")

func _yard_wall(f:Transform3D,len:float)->void:
	_box("earth",f,Vector3(0,.85,0),Vector3(len,1.7,.39),true)
	_box("ridge",f,Vector3(0,1.76,0),Vector3(len+.06,.16,.57))

func _rural_centre(parent:Node3D,rank:int,town_name:String)->void:
	var frame := Transform3D.IDENTITY
	# A timber sign at the south road and open fields at the settlement edge.
	for side in [-1.,1.]:
		_box("timber",frame,Vector3(-5.+side,1.27,42.),Vector3(.19,2.54,.19),true)
	_inscription(parent,Vector3(-5.,2.2,42.12),town_name)
	for i in 4+rank*2:
		var side := -1. if i%2==0 else 1.
		var lot := _frame(side*_rng.randf_range(15.,24.),0.,-22.+16.*floori(i*.5),-side*1.20+_rng.randf_range(-.21,.21))
		if rank == Places.Rank.VILLAGE:
			village_doors[["clinic","inn","tavern","gaming"][i]] = lot.translated_local(Vector3(0,0,3.7))
		_hall(lot,_rng.randf_range(5.1,8.1),4.2,2.5,false,true,true)
		_pottery(lot,Vector3(2.6,0,3.2),.65)
		if rank>Places.Rank.VILLAGE: _yard_wall(lot*_frame(5.,0,1.,PI*.5),6.)
	if rank == Places.Rank.VILLAGE:
		village_doors["entertainment"] = _frame(0,0,-27.2)
	_hall(_frame(0,0,-32.),7.+rank*2.5,6.3,2.6+rank*.35,false,true,rank==Places.Rank.VILLAGE)
	if rank==Places.Rank.TOWN:
		for side in [-1.,1.]: _hall(_frame(side*33.,0,20.,PI),12.,5.,3.1)

func _yamen(rank:int)->void:
	var court=_frame(0,0,-32)
	var order := rank-Places.Rank.COUNTY
	_box("paving",court,Vector3(0,.025,3.),Vector3(20.,.035,13.2))
	_hall(court,18.4+order*1.3,7.2,4.3+order*.58,true)
	if rank>=Places.Rank.PROVINCE:
		_hall(court.translated_local(Vector3.UP*(6.2+order*.58)),12.+order,4.8,2.8,true,false)
	if rank==Places.Rank.CAPITAL:
		for side in [-1.,1.]:
			var tower=_frame(side*13.,0,-16.)
			_box("stone",tower,Vector3.UP*1.7,Vector3(3.9,3.4,3.9),true)
			_hall(tower.translated_local(Vector3.UP*3.4),4.3,3.8,3.4,true)
	for side in [-1.,1.]:
		_hall(_frame(side*12.,0,-26,-side*PI*.5),8.0,4.5,2.9,true)
		_yard_wall(_frame(side*16.,0,-30.,PI*.5),23.)
		_yard_wall(_frame(side*10.,0,-18.5),12.)
		for z in [-24.,-31.]:
			_part("stone","pole",court,Vector3(side*7.,.22,z+32.),Vector3(.96,.44,.96))
			_part("vermillion","pole",court,Vector3(side*7.,3.3,z+32.),Vector3(.16,6.6,.16))
			_box("madder",court,Vector3(side*7.+.64,5.7,z+32.),Vector3(1.26,1.62,.035))

func _neighbourhoods()->void:
	for x in [-51.,-24.,24.,51.]:
		for z in [-32.,-12.,16.,35.]:
			var angle=0.0 if z<=5 else PI
			var lot=_frame(x,0,z,angle)
			var w=_rng.randf_range(7.0,9.3)
			var d=_rng.randf_range(4.4,5.6)
			_hall(lot,w,d,_rng.randf_range(2.45,3.10),false,true,true)
			var side=1. if x>0 else -1.
			var wing=lot*_frame(side*6.7,0,2.4,-side*PI*.5)
			_hall(wing,4.4,3.1,2.1)
			_yard_wall(lot*_frame(-side*6.7,0,1.45,PI*.5),9.7)
			_yard_wall(lot*_frame(-side*4.4,0,6.3),4.9)
			for j in 2:
				_pottery(lot,Vector3(-side*(3.5+j*.63),0,4.5),_rng.randf_range(.55,.85))

func _workshops(rank:int)->void:
	# Separate craft plots break up the repeating domestic courtyards.
	var well=_frame(-10.0,0,12.0)
	for i in 12:
		var theta=TAU*i/12.
		var kurs=well*_frame(cos(theta)*1.03,0,sin(theta)*1.03,-theta)
		_box("stone",kurs,Vector3(0,.36,0),Vector3(.31,.72,.56),true)
	var disk=Color("#414741")
	if not _materials.has("well"):
		var m=StandardMaterial3D.new()
		m.albedo_color=disk
		_materials["well"]=m
	_part("well","pole",well,Vector3(0,.08,0),Vector3(1.8,.15,1.8))
	for side in [-1.,1.]:
		_column(well,side*1.21,0,0,2.71,.11,false,true)
	_beam("timber",well,Vector3(-1.37,2.62,0),Vector3(1.37,2.62,0),.18,.18)
	_box("reed",well,Vector3(.18,1.55,0),Vector3(.021,2.1,.021))
	_part("reed","pole",well,Vector3(.18,.53,0),Vector3(.45,.48,.45))
	_hip_roof(well.translated_local(Vector3.UP*2.78),3.4,2.65,.89,"tile")
	for i in mini(3,rank+1):
		var f=_frame((27.0 if rank<Places.Rank.TOWN else 41.)+i*4.8,0,-2.0)
		# Raised, dry grain bins alongside the east market.
		for x in [-.88,.88]:
			for z in [-.85,.85]:
				_column(f,x,z,0,.69,.13,false,true)
		_box("timber",f,Vector3(0,.74,0),Vector3(2.57,.22,2.48))
		_part("earth","pole",f,Vector3(0,1.86,0),Vector3(2.23,2.26,2.23))
		_collision(f,Vector3(0,1.6,0),Vector3(2.15,2.95,2.15))
		for h in [1.03,1.83,2.65]:
			_part("timber","pole",f,Vector3(0,h,0),Vector3(2.26,.085,2.26))
		_hip_roof(f.translated_local(Vector3.UP*3.00),3.04,2.96,1.14,"tile")

func _pottery(f:Transform3D,p:Vector3,h:float)->void:
	_part("clay","jar",f,p+Vector3.UP*h*.45,Vector3(h*.76,h*.86,h*.76))
	_part("timber","pole",f,p+Vector3.UP*h*.85,Vector3(h*.39,h*.1,h*.39))
	_part("clay","pole",f,p+Vector3.UP*h*.9,Vector3(h*.45,h*.08,h*.45))

func _market(stalls_per_side:int)->void:
	for side in [-1.,1.]:
		for i in stalls_per_side:
			var x=side*(11.+i*7.5)
			var north=i%2==0
			var f=_frame(x,0,.2 if north else 10.5,0. if north else PI)
			var fabric=["linen","indigo","madder"][i%3]
			for col in [-1.,1.]:
				_box("timber",f,Vector3(col*1.75,1.28,-.8),Vector3(.13,2.56,.13),true)
				_box("timber",f,Vector3(col*1.75,1.14,1.0),Vector3(.13,2.28,.13),true)
			_beam(fabric,f,Vector3(0,2.56,-1.12),Vector3(0,2.25,1.26),4.15,.06)
			_box(fabric,f,Vector3(0,2.15,1.23),Vector3(4.15,.21,.05))
			_box("timber",f,Vector3(0,.75,.38),Vector3(3.32,.16,1.06),true)
			for col in [-1.,1.]:
				_box("timber",f,Vector3(col*1.32,.36,.40),Vector3(.18,.72,.68))
			var post=f.translated_local(Vector3(1.82,0,.62))
			_box("timber",post,Vector3(0,1.64,0),Vector3(.08,3.28,.08))
			_box("timber",post,Vector3(.36,3.18,0),Vector3(.83,.07,.07))
			_box(fabric,post,Vector3(.42,2.71,0),Vector3(.55,.88,.035))
			for j in 4:
				var p=Vector3(-1.14+j*.74,.84,.42)
				if i%3==0: _pottery(f,p,.48+float(j%2)*.12)
				else:
					_part("reed","pole",f,p+Vector3.UP*.09,Vector3(.60,.18,.53))
					_part("grain" if i%3==1 else "leaf","jar",f,p+Vector3.UP*.23,Vector3(.54,.24,.48))



func _cart(f:Transform3D)->void:
	# Shafts extend from the bed towards the road. The wooden wheels share an axle.
	for side in [-1.,1.]:
		var hub=Vector3(side*.84,.58,.12)
		var wheel=f*Transform3D(Basis(Vector3.FORWARD,PI*.5),hub)
		_part("timber","wheel",wheel,Vector3.ZERO,Vector3.ONE)
		_box("timber",f,hub,Vector3(.34,.13,.13))
		for i in 5:
			var v=Vector3(0,cos(i*PI/5.)*.49,sin(i*PI/5.)*.49)
			_beam("timber",f,hub-v,hub+v,.045,.062)
		_beam("timber",f,Vector3(side*.57,.75,-1.26),Vector3(side*.47,.29,2.65),.095,.14)
		for z in [-.83,-.22,.43,.81]:
			_box("timber",f,Vector3(side*.7,1.1,z),Vector3(.07,.71,.07))
		for y in [1.02,1.26]:
			_box("timber",f,Vector3(side*.71,y,0),Vector3(.055,.13,1.81))
	_box("timber",f,Vector3(0,.82,0),Vector3(1.46,.16,1.87),true)
	for j in 3:
		_part("reed","jar",f,Vector3(-.36+j*.34,1.08,j*.32-.43),Vector3(.59,.47,.78))




func _outer_villages(land,rank:int)->void:
	# Ferry landing, south-road farms, and outlying settlements share the
	# county's timber construction, but follow the relief of their own site.
	var sites=[Vector2(land.river_x(-65.)-88.,-65.),Vector2(-31.,392.),
		Vector2(30.,780.),Vector2(-620.,330.),Vector2(920.,-290.),Vector2(-960.,-430.),Vector2(45.,-1350.)]
	for site in sites:
		var count=_rng.randi_range(2,3) + floori(rank*.4)
		for row in 2:
			for col in count:
				var x:float=site.x+(col-count*.5)*17.+_rng.randf_range(-2.,2.)
				var z:float=site.y+(-1 if row==0 else 1)*_rng.randf_range(10.,15.)
				if absf(x-land.river_x(z))<37.: continue
				var y:float=land.height_at(x,z)
				var f=_frame(x,y,z,PI*row+_rng.randf_range(-.12,.12))
				var w=_rng.randf_range(5.3,9.1)
				_box("earth",f,Vector3(0,-.45,0),Vector3(w+1.2,1.1,6.0))
				_hall(f,w,4.5,_rng.randf_range(2.25,3.0),false,true,true)
