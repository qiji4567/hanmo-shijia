extends RefCounted

# Coordinates, building spans and passages use metres.
const Places = preload("res://atlas/settlement_catalog.gd")
const CityLayout=preload("res://atlas/city_layout.gd")
const Shutter=preload("res://atlas/guest_shutter.gd")
const Fittings=preload("res://atlas/shop_fittings.gd")
const Workstations=preload("res://atlas/city_workstations.gd")
const SURFACE = preload("res://atlas/city_surfaces.gdshader")
const PALETTES = {
	"earth":["#9d8665",2], "stone":["#77746c",4], "lime":["#c8bba0",0],
	"timber":["#614733",3], "vermillion":["#87483b",3], "tile":["#534f48",1],
	"dark_tile":["#464947",1], "ridge":["#57554d",0], "road":["#b49e79",5],
	"paving":["#92897a",4], "reed":["#8a7342",9], "linen":["#b49b77",6], "screen":["#b49b77",11],
	"madder":["#9b5340",6], "indigo":["#566971",6], "clay":["#916c54",0],
	"grain":["#c1a46c",0], "leaf":["#73774c",0],
	"bronze":["#92774c",8], "iron":["#383331",0],
	"blue_bolt":["#455b6a",7], "red_bolt":["#944941",7], "flax_bolt":["#ad9673",7]
}

# Front step transforms let residents meet outside the actual seed-generated rooms.
var village_doors := {}
# Low stone courses facing the grazing ground, including plinths which
# protrude beyond the simplified pedestrian collision boxes.
var pasture_stones:Array[Rect2]=[]
var _south_face:=false
var home_porches: Array[Transform3D] = []
var hearth_sites: Array[Dictionary] = []
var door_material: Material
var exposed_surfaces: Array[ShaderMaterial] = []
var _batches: Dictionary = {}
var _shapes: Dictionary = {}
var _materials: Dictionary = {}
var _surface_tools: Dictionary = {}
var ends
var _solid: StaticBody3D
var details=preload("res://atlas/street_details.gd").new()
var _rng := RandomNumberGenerator.new()
var _fittings:=Fittings.new()
var _shop_detail_group:="market_stalls"
var _land
var _rank:=0
var _belt:=0
var _court_trees:Array=[]

func build(parent:Node3D, seed_value:int, town_name:="",land=null,rank:int=-1,layout:Dictionary={},room_names:Dictionary={})->void:
	_rng.seed=seed_value
	_land=land
	_rank=rank
	_batches.clear()
	_materials.clear()
	_surface_tools.clear()
	ends=preload("res://atlas/roof_ends.gd").new()
	village_doors.clear()
	home_porches.clear()
	hearth_sites.clear()
	exposed_surfaces.clear()
	_court_trees.clear()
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
	# Cloth shop bolts can flex along their height. Rigid cylinders use
	# the same rim, cap normals and UVs with no coplanar intermediate rings.
	_shapes["cloth_roll"]=pole
	var rigid:=pole.duplicate() as CylinderMesh
	rigid.rings=0
	_shapes["pole"]=rigid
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
		material.set_shader_parameter("clay_wall",preload("res://atlas/surfaces/rammed_earth.jpg"))
		material.set_shader_parameter("linen_weave",preload("res://atlas/surfaces/ramie.jpg"))
		material.set_shader_parameter("surface_kind",PALETTES[key][1])
		var textures={"earth":"clay_plaster","lime":"clay_plaster","tile":"grey_roof_tiles","dark_tile":"grey_roof_tiles","timber":"rough_wood","vermillion":"rough_wood","stone":"castle_brick_01","paving":"cobblestone_pavement","road":"cobblestone_pavement","linen":"rough_linen","screen":"rough_linen","madder":"rough_linen","indigo":"rough_linen"}
		if key in ["road","paving"]:
			material.set_shader_parameter("relief_map",preload("res://luoyang/cobblestone_pavement_nor_gl.jpg"))
			material.set_shader_parameter("rough_map",preload("res://luoyang/cobblestone_pavement_Rough.jpg"))
		if textures.has(key):
			material.set_shader_parameter("scan",load("res://luoyang/"+textures[key]+"_Diffuse.jpg"))
			material.set_shader_parameter("grain",.81)
		material.set_shader_parameter("tint",float(posmod(town_name.hash(),19))/19.)
		_materials[key]=material
		if key in ["tile","dark_tile","ridge","road","paving"]:
			exposed_surfaces.append(material)
	door_material = _materials["timber"]
	var tabletop=ShaderMaterial.new()
	tabletop.shader=preload("res://atlas/oiled_board.gdshader")
	tabletop.set_shader_parameter("wood",preload("res://luoyang/rough_wood_Diffuse.jpg"))
	_materials["oiled_board"]=tabletop
	if land!=null:
		land.set_meta("guest_table_material",tabletop)
		_materials.road.set_shader_parameter("road_height",preload("res://atlas/surfaces/brown_mud_dry_height.jpg"))
		for key in ["road","tile","dark_tile","reed"]: land.exposed_surfaces.append(_materials[key])
	_fittings.prepare(self)
	if rank < 0: rank=Places.tier(town_name)
	_rank=rank
	_belt=Places.climate_belt(town_name)
	_tint_climate_materials()
	_make_gate_roof_materials()
	if layout.is_empty(): layout=CityLayout.make(rank, Places.fortified(town_name))
	details.setup(parent,town_name,rank)
	if rank >= Places.Rank.COUNTY:
		_streets()
		_fortifications(parent,layout,town_name)
		_plant(-22.4,54.6,8.6)
		_plant(22.6,55.0,9.0)
		_yamen(rank)
		_neighbourhoods()
	else:
		if layout.walled:
			_fortifications(parent,layout,town_name)
		_rural_centre(parent,rank,town_name)
	_new_streets(layout,land)
	for site in layout.sites:
		_shop_detail_group=site.id
		_service(parent,site,land)
	_shop_detail_group="market_stalls"
	var housing:=preload("res://atlas/city_housing.gd").new()
	parent.add_child(housing)
	housing.build(layout,land,seed_value,_rank,_belt)
	var plaque_height:float=[2.40,2.84,3.05,3.54,4.16,4.72,8.55][rank]
	if rank==Places.Rank.VILLAGE and not room_names.is_empty():
		# One inscription per lintel. Use door orientation even on angled lots.
		for site in village_doors:
			var door:Transform3D=village_doors[site]
			var main=site=="entertainment"
			var at=door*Vector3(0.,2.52 if main else 2.43,-1.225)
			_inscription(parent,at,room_names[site],door.basis,.8 if main else .71,site)
	else:
		_inscription(parent,Vector3(0,plaque_height,-24.6 if rank==Places.Rank.CAPITAL else -28.85),Places.LANDMARKS[rank])
	_workshops(rank)
	_market([1,2,5,4,5,6,6][rank])
	_loom(_frame(8.1,0,-.30,.12))
	details.market_lane(self)
	details.streets(self)
	if land!=null:
		land.ground_material.set_shader_parameter("walled",rank >= Places.Rank.COUNTY)
		land.ground_material.set_shader_parameter("market_lane_length",27.+rank*10.)
		_outer_villages(land,rank,layout)
		_river_bridge(_frame(land.river_x(-65.),0.,-65.))
	_cart(_frame(-7.6,0,20.5,-.32))
	if rank >= Places.Rank.TOWN:
		_cart(_frame(17.6,0,-3.6,1.15))
		_cart(_frame(27.,0,26.5,-1.85))
	for key in _batches:
		var parts=key.split("/")
		var shape:String=parts[1]
		if shape=="pole" and PALETTES.has(parts[0]) and PALETTES[parts[0]][1]==6:shape="cloth_roll"
		for poses:Array in shell_groups(_batches[key],shape,parts.size()==2):
			_add_group(parent,parts,_shapes[shape],poses)
	var ceramic=_materials["tile"].duplicate()
	ceramic.set_shader_parameter("surface_kind",10)
	ceramic.set_shader_parameter("grain",.36)
	ceramic.set_shader_parameter("base_color",Color(.35*details.region.x,.34*details.region.y,.329*details.region.z))
	ceramic.set_shader_parameter("petals",6. if details.region.x>1.1 else 8. if details.region.z>1. else 5. if details.region.y>1. else 4.)
	exposed_surfaces.append(ceramic)
	ends.finish(parent,ceramic)
	for key in _surface_tools:
		var surface:=MeshInstance3D.new()
		surface.mesh=_surface_tools[key].commit()
		surface.material_override=_materials[key]
		parent.add_child(surface)
	_instance_court_trees(parent)

# Keep small fittings batched together. A single wall AABB can span
# the entire capital and reach every shadow cascade from the meadow.
# Split only the heaviest structural batches, with the market at the
# centre of one cell. The full piece bounds still decide visibility.
static func shell_groups(poses:Array,shape:String,shell:bool)->Array:
	if not shell or poses.size()<(240 if shape=="pole" else 1500):return [poses]
	var groups:={}
	for pose:Transform3D in poses:
		var key:=Vector2i((Vector2(pose.origin.x,pose.origin.z)/960.).round())
		if not groups.has(key):groups[key]=[]
		groups[key].append(pose)
	return groups.values()

func _add_group(parent:Node3D,parts:PackedStringArray,mesh:Mesh,poses:Array)->void:
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=poses.size()
	for i in mm.instance_count:
		mm.set_instance_transform(i,poses[i])
	var group=MultiMeshInstance3D.new()
	group.multimesh=mm
	group.material_override=_materials[parts[0]]
	group.custom_aabb=_poses_aabb(poses,mm.mesh)
	if parts[0]=="road": group.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parts.size()>2:
		group.visibility_range_end=155.
		group.visibility_range_end_margin=12.
	else:
		group.set_meta("city_shell",true)
	parent.add_child(group)

func _poses_aabb(poses:Array,mesh:Mesh)->AABB:
	var local:=mesh.get_aabb()
	var bounds:=AABB()
	var primed:=false
	for pose in poses:
		var piece:AABB=pose*local
		if not primed:
			bounds=piece
			primed=true
		else:
			bounds=bounds.merge(piece)
	return bounds.grow(1.5)

func _surface_for(key:String)->SurfaceTool:
	if not _surface_tools.has(key):
		var builder:=SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surface_tools[key]=builder
	return _surface_tools[key]

func _inscription(parent:Node3D,position:Vector3,title:String,axes:=Basis.IDENTITY,size:=1.,site:="")->void:
	var plaque=Transform3D(axes.scaled_local(Vector3.ONE*size),position)
	_box("timber",plaque,Vector3.ZERO,Vector3(2.50,.67,.12))
	for side in [-1.,1.]:
		_box("vermillion",plaque,Vector3(0.,side*.31,.06),Vector3(2.52,.058,.063))
		_box("grain",plaque,Vector3(0.,side*.266,.074),Vector3(2.33,.015,.023))
		_box("vermillion",plaque,Vector3(side*1.226,0.,.056),Vector3(.063,.61,.056))
		_box("grain",plaque,Vector3(side*1.157,0.,.072),Vector3(.016,.533,.027))
		for vertical in [-1.,1.]:
			var mark=plaque.translated_local(Vector3(side*1.096,vertical*.201,.078))
			_box("grain",mark.rotated_local(Vector3.BACK,PI*.25),Vector3.ZERO,Vector3(.069,.069,.021))
			_box("timber",mark,Vector3(0.,0.,.014),Vector3(.023,.023,.014))
	var font=SystemFont.new()
	font.font_names=PackedStringArray(["KaiTi","Microsoft YaHei","SimHei","PingFang SC","Noto Sans CJK SC"])
	var text=Label3D.new()
	text.font=font
	text.font_size=100
	text.pixel_size=.0044*size
	if not site.is_empty():
		text.name="RoomPlaque_"+site
		text.set_meta("room",site)
		text.visibility_range_end=45.
		text.pixel_size=.00405*size
	text.text=title
	text.outline_size=0
	text.modulate=Color("#d1b479")
	text.transform=Transform3D(axes,plaque*Vector3(0.,0.,.076))
	parent.add_child(text)

func _frame(x:float,y:float,z:float,angle:=0.)->Transform3D:
	return Transform3D(Basis(Vector3.UP,angle),Vector3(x,y,z))

func _part(kind:String,shape:String,frame:Transform3D,p:Vector3,dimensions:Vector3)->void:
	var key=kind+"/"+shape
	if _materials[kind].has_meta("shop_detail"): key+="/"+_shop_detail_group
	if not _batches.has(key): _batches[key]=[]
	_batches[key].append(frame * Transform3D(Basis.from_scale(dimensions),p))

func _box(kind:String,f:Transform3D,p:Vector3,size:Vector3,blocks:=false)->void:
	_part(kind,"box",f,p,size)
	if _land!=null and (kind=="road" or kind=="paving"):
		_land.street_surfaces.append(f*Transform3D(Basis.from_scale(size),p))
	if _south_face and kind=="stone" and p.y<=.5:
		var base:=f*p
		var span:=Vector2(size.x,size.z)
		pasture_stones.append(Rect2(Vector2(base.x,base.z)-span*.5,span))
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

func _river_bridge(f:Transform3D)->void:
	# The planks meet the road at the existing walk plane, 8 cm above the datum.
	for i in 195:
		_box("timber",f,Vector3(-38.8+i*.4,-.005,0),Vector3(.394,.17,5.38))
	for side in [-1.,1.]:
		var z:float=side*2.57
		_box("timber",f,Vector3(0,-.31,z*.86),Vector3(78,.49,.31))
		_box("timber",f,Vector3(0,1.01,z),Vector3(77.4,.14,.14))
		_box("timber",f,Vector3(0,.54,z),Vector3(77.4,.09,.10))
		_collision(f,Vector3(0,.56,z),Vector3(77.4,.98,.14))
		for i in range(-8,9):
			_box("timber",f,Vector3(i*4.8,.60,z),Vector3(.18,1.20,.18))
		for i in range(-3,4):
			var x:float=i*9.6
			_part("timber","pole",f,Vector3(x,-2.45,z*.84),Vector3(.45,4.25,.45))
			_beam("timber",f,Vector3(x,-1.64,z*.84),Vector3(x+2.,-.43,z*.84),.22,.22)
			_beam("timber",f,Vector3(x,-1.64,z*.84),Vector3(x-2.,-.43,z*.84),.22,.22)
	for i in range(-3,4):
		_box("timber",f,Vector3(i*9.6,-.64,0),Vector3(.42,.31,5.40))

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

func _tri_down(tool:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,ua:Vector2,ub:Vector2,uc:Vector2)->void:
	var n=(b-a).cross(c-a)
	if n.length_squared()<.00000001: return
	n=n.normalized()
	if n.y>0.:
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

func _gable_roof(f:Transform3D,width:float,depth:float,rise:float,kind:String)->void:
	if _land!=null:
		var right:=Vector2(f.basis.x.x,f.basis.x.z)
		_land.weather_roofs.append({"center":f.origin,"axis":right.normalized(),"rise":rise*f.basis.y.length(),
			"half":Vector2(width*right.length(),depth*f.basis.z.length())*.5})
	var tool:=_surface_for(kind)
	var hx:=width*.5
	var hz:=depth*.5
	var ridge_y:=rise
	var eave:=minf(.42,depth*.06)
	for side in [-1.,1.]:
		var z0:float=side*hz
		var a:=f*Vector3(-hx,eave*.15,z0)
		var b:=f*Vector3(hx,eave*.15,z0)
		var c:=f*Vector3(hx,ridge_y,0)
		var d:=f*Vector3(-hx,ridge_y,0)
		_tri(tool,a,b,c,Vector2(0,depth*.5),Vector2(width,depth*.5),Vector2(width,0))
		_tri(tool,a,c,d,Vector2(0,depth*.5),Vector2(width,0),Vector2(0,0))
		if kind=="reed":
			var drop:=Vector3.DOWN*.22
			_tri_down(tool,a+drop,b+drop,c+drop,Vector2(0,depth*.5),Vector2(width,depth*.5),Vector2(width,0))
			_tri_down(tool,a+drop,c+drop,d+drop,Vector2(0,depth*.5),Vector2(width,0),Vector2(0,0))
		_beam("timber",Transform3D.IDENTITY,a-Vector3.UP*.06,b-Vector3.UP*.06,.16,.15)
	for side in [-1.,1.]:
		var x:float=side*hx
		_tri(tool,f*Vector3(x,eave*.15,-hz),f*Vector3(x,eave*.15,hz),f*Vector3(x,ridge_y,0),
			Vector2(0,depth),Vector2(depth,depth),Vector2(depth*.5,0))
	if kind=="reed":
		_box("reed",f,Vector3(0,ridge_y+.16,0),Vector3(width*.72,.34,.42))
		_box("reed",f,Vector3(0,.08,hz),Vector3(width+.08,.28,.36))
		_box("reed",f,Vector3(0,.08,-hz),Vector3(width+.08,.28,.36))
	else:
		_box("ridge",f,Vector3(0,ridge_y+.10,0),Vector3(width+.18,.22,.22))

func _hip_roof(f:Transform3D,width:float,depth:float,rise:float,kind:String,lined:=true)->void:
	if _land!=null:
		var right:=Vector2(f.basis.x.x,f.basis.x.z)
		_land.weather_roofs.append({"center":f.origin,"axis":right.normalized(),"rise":rise*f.basis.y.length(),
			"half":Vector2(width*right.length(),depth*f.basis.z.length())*.5})
	var surface_key:=kind
	if not lined and _materials.has(kind+"_gate"): surface_key=kind+"_gate"
	var tool:=_surface_for(surface_key)
	var ridge=maxf(.26,width*.5-depth*.35)
	for edge in 4:
		var span=width if edge<2 else depth
		var count=maxi(7,ceili(span/1.5))
		for i in count:
			var u0=float(i)/count
			var u1=float(i+1)/count
			var e0=_roof_vertex(f,width,depth,rise,edge,u0,0.)
			var e1=_roof_vertex(f,width,depth,rise,edge,u1,0.)
			var face=[Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT][edge]
			var inset=depth*.5 if edge<2 else width*.5-ridge
			ends.strip(e0,e1,f.basis*face,rise*.76/maxf(.25,inset))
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
				if kind=="reed" and lined:
					var drop:=Vector3.DOWN*.20
					_tri_down(tool,a+drop,b+drop,c+drop,ua,ub,uc)
					_tri_down(tool,b+drop,d+drop,c+drop,ub,ud,uc)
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
	# Han openings use vertical 直棂, not later square lattice.
	_box("timber",f,Vector3(x,y,z),Vector3(w,h,.1))
	# Linen stretched across the frame must not flap through the bars or the lit pane.
	_box("screen",f,Vector3(x,y,z+.075),Vector3(w-.15,h-.13,.055))
	var bars:=maxi(4,ceili(w/.16))
	for i in range(1,bars):
		_box("timber",f,Vector3(x+w*(float(i)/float(bars)-.5),y,z+.12),Vector3(.034,h-.12,.042))
	_box("timber",f,Vector3(x,y+h*.5-.03,z+.12),Vector3(w-.1,.045,.05))
	_box("timber",f,Vector3(x,y-h*.5+.03,z+.12),Vector3(w-.1,.045,.05))

func _hall(f:Transform3D,w:float,d:float,h:float,formal:=false,collide:=true,domestic:=false,roof:="")->void:
	var base=.50 if formal else .22
	if _belt==1: base+=.46
	elif _belt==2: base-=.06
	var veranda=1.15 if formal else .67
	if _belt==1: veranda+=.56
	elif _belt==2: veranda-=.22
	if formal and w>30.: veranda+=.48
	var cols=5 if formal else 3
	if not formal and (domestic or w>6.4): cols=4
	if formal and w>20.: cols=7
	if formal and w>30.: cols=9
	details.porch(f,w,h+base,(d+veranda)*.5-.16,formal)
	var timber="vermillion" if formal else "timber"
	var wall_d:=d-.68
	if _belt==2: wall_d=d-.38
	_box("stone" if formal else "earth",f,Vector3(0,base*.5,0),Vector3(w+.40,base,d+veranda))
	if formal:
		_box("stone",f,Vector3(0,base+.22,-veranda*.34),Vector3(w-.42,.28,d-.62))
		_box("timber",f,Vector3(0,base+.08,(d+veranda)*.5-.08),Vector3(w+.18,.10,veranda+.22))
	else:
		_box("earth",f,Vector3(0,.07,(d+veranda)*.5+.08),Vector3(w+.16,.10,.62))
	var wall_center := Vector3(0,base+h*.5,-veranda*.34)
	var wall := Vector3(w-.48,h,wall_d)
	var front=wall_d*.5-veranda*.34+.02
	var door_w=1.85 if formal else 1.25
	if formal and w>20.: door_w=3.4
	if formal and w>30.: door_w=5.2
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
		_box("ridge",f,Vector3(0,base+1.12,front-.16),Vector3(door_w-.10,2.16,.08))
		_box(timber,f,Vector3(0,base+2.28,front+.06),Vector3(door_w+.24,.16,.18))
		for side in [-1.,1.]:
			_box(timber,f,Vector3(side*door_w*.5,base+1.15,front+.06),Vector3(.14,2.3,.18))
			var leaf:=f.translated_local(Vector3(side*door_w*.38,0.,front+.04)).rotated_local(Vector3.UP,side*.92)
			_box(timber,leaf,Vector3(0,base+1.12,0),Vector3(door_w*.40,2.10,.07))
			_box("bronze",leaf,Vector3(side*door_w*.12,base+1.12,.05),Vector3(.07,.07,.04))
	var lattice_xs:Array=[w*.33]
	if w>20.: lattice_xs=[w*.22,w*.38]
	if w>30.: lattice_xs=[w*.18,w*.32,w*.44]
	for side in [-1,1]:
		for lx in lattice_xs:
			_lattice(f,side*float(lx),front+.02,base+h*.55,w*(.20 if domestic else (.14 if w>20. else .18)),h*(.39 if domestic else .42))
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
	var shaft:=.16 if not formal else (.30 if w>30. else .22)
	for c in cols:
		var x=w*(float(c)/(cols-1)-.5)
		_column(f,x,(d+veranda)*.5-.16,base,h,shaft,formal,collide)
		if formal: _column(f,x,-d*.5,base,h,shaft*.86,true,collide)
	_box(timber,f,Vector3(0,base+h-.08,(d+veranda)*.5-.16),Vector3(w+.42,.27,.28))
	_box("timber",f,Vector3(0,base+h-.22,-d*.5+.08),Vector3(w+.18,.22,.22))
	if formal:
		for c in cols:
			var x=w*(float(c)/(cols-1)-.5)
			_box("timber",f,Vector3(x,base+h+.08,(d+veranda)*.5-.16),Vector3(.42,.18,.46))
			_box("timber",f,Vector3(x,base+h+.22,(d+veranda)*.5-.02),Vector3(.22,.14,.72))
		var hip_over:=2.95 if _belt==1 else (1.12 if _belt==2 else 1.75)
		var hip_rise:=d*(.40 if _belt==1 else (.16 if _belt==2 else .26))
		if w>30.:
			_hip_roof(f.translated_local(Vector3(0,base+h-.72,0)),w+hip_over+1.8,d+veranda+2.4,hip_rise*.46,"dark_tile")
			for i in 11:
				var rx:=w*(float(i)/10.-.5)
				_beam("timber",f,Vector3(rx,base+h-.18,(d+veranda)*.5+.15),Vector3(rx,base+h+.08,(d+veranda)*.5+1.55),.07,.09)
		_hip_roof(f.translated_local(Vector3(0,base+h+.15,0)),w+hip_over,d+veranda+1.1,hip_rise,"dark_tile")
	else:
		var overhang:=2.65 if _belt==1 else (1.02 if _belt==2 else 1.55)
		var pitch:=d*(.46 if roof=="reed" else .30)
		if _belt==1: pitch*=1.18
		elif _belt==2: pitch*=.76
		_gable_roof(f.translated_local(Vector3(0,base+h+.12,0)),w+overhang,d+veranda+.95,pitch,"reed" if roof=="reed" else "tile")
	for i in 3:
		_box("stone",f,Vector3(0,.5*base*(1.-i*.28),(d+veranda)*.5+.13+i*.27),Vector3(door_w+.65,base*(1.-i*.28),.30))

func _make_gate_roof_materials()->void:
	for key in ["reed","tile","dark_tile"]:
		var material:ShaderMaterial=_materials[key].duplicate()
		material.set_shader_parameter("front_only",true)
		_materials[key+"_gate"]=material
		if _land!=null: _land.exposed_surfaces.append(material)

func _tint_climate_materials()->void:
	if _belt==1:
		_materials.tile.set_shader_parameter("base_color",Color("#3f4744"))
		_materials.dark_tile.set_shader_parameter("base_color",Color("#343c3a"))
		_materials.earth.set_shader_parameter("base_color",Color("#8d7a5c"))
	elif _belt==2:
		_materials.tile.set_shader_parameter("base_color",Color("#6a675c"))
		_materials.dark_tile.set_shader_parameter("base_color",Color("#5c5a52"))
		_materials.earth.set_shader_parameter("base_color",Color("#b39a72"))
		_materials.reed.set_shader_parameter("base_color",Color("#9a8450"))

func _climate_over(base:float)->float:
	if _belt==1: return base*1.32
	if _belt==2: return base*.76
	return base

func _climate_rise(base:float)->float:
	if _belt==1: return base*1.16
	if _belt==2: return base*.80
	return base

func _que(f:Transform3D,height:float,width:float,depth:float,child:=false)->void:
	_box("stone",f,Vector3(0,.38,0),Vector3(width+1.5,.76,depth+1.3),true)
	var stages:=6 if child else 8
	for i in stages:
		var t:=float(i)/float(stages)
		var thick:=lerpf(width,width*.70,t)
		var deep:=lerpf(depth,depth*.72,t)
		var course:=height/float(stages)
		_box("earth",f,Vector3(0,course*(float(i)+.5),0),Vector3(thick,course+.03,deep),i==0)
		_box("timber",f,Vector3(0,course*(float(i)+1.)-.04,0),Vector3(thick+.08,.08,deep+.08))
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:
			_box("timber",f,Vector3(sx*width*.36,height*.48,sz*depth*.36),Vector3(.14,height*.92,.14))
	_box("timber",f,Vector3(0,height*.62,0),Vector3(width*.90,.18,depth*.90))
	_box("timber",f,Vector3(0,height+.22,0),Vector3(width*1.02,.42,depth*1.02))
	for x in [-width*.32,width*.32]:
		_column(f,x,depth*.28,height,1.28,.11,false,false)
		_column(f,x,-depth*.28,height,1.28,.11,false,false)
	_box("timber",f,Vector3(0,height+1.22,0),Vector3(width*.96,.14,depth*.96))
	_box("timber",f,Vector3(0,height+.78,depth*.42),Vector3(width*.78,.10,.10))
	_box("timber",f,Vector3(0,height+.78,-depth*.42),Vector3(width*.78,.10,.10))
	_lattice(f,0.,depth*.40,height+.72,width*.46,.70)
	_lattice(f,0.,-depth*.40,height+.72,width*.46,.70)
	for sx in [-1.,1.]:
		_box("timber",f,Vector3(sx*width*.42,height+.18,0),Vector3(.16,.22,depth*.92))
		_box("timber",f,Vector3(0,height+.18,sx*depth*.42),Vector3(width*.92,.22,.16))
	var que_over:=_climate_over(1.42)
	_hip_roof(f.translated_local(Vector3.UP*(height+1.42)),width*que_over,depth*_climate_over(1.34),_climate_rise(1.05 if child else 1.32),"dark_tile")

func _gate_tower(f:Transform3D,w:float,d:float,h:float)->float:
	_box("earth",f,Vector3(0,.18,0),Vector3(w+.4,.36,d+.3))
	_box("earth",f,Vector3(0,h*.52,-.18),Vector3(w-1.15,h*.86,d-.78))
	var cols:=maxi(4,ceili(w/4.6))
	for c in cols:
		var x:=w*(float(c)/float(cols-1)-.5)
		_column(f,x,d*.5-.18,0.,h,.18,false,false)
		_column(f,x,-d*.5+.12,0.,h,.18,false,false)
	_box("timber",f,Vector3(0,h-.12,d*.5-.18),Vector3(w+.3,.26,.28))
	_box("timber",f,Vector3(0,.42,d*.5+.08),Vector3(w+.15,.12,.18))
	_box("timber",f,Vector3(0,.92,d*.5+.08),Vector3(w+.15,.10,.14))
	var lattice_n:=2 if w<14. else 4
	for i in lattice_n:
		var lx:=w*((float(i)+.5)/float(lattice_n)-.5)
		_lattice(f,lx,d*.5-.02,h*.55,w*(.16 if lattice_n==2 else .14),h*.38)
	var rise:=_climate_rise(d*.28)
	_hip_roof(f.translated_local(Vector3(0,h+.12,0)),w+_climate_over(1.6),d+_climate_over(1.2),rise,"dark_tile")
	return h+.12+rise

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

func _new_streets(layout:Dictionary,land)->void:
	for road in layout.roads:
		var a:Vector2=road.a
		var b:Vector2=road.b
		var horizontal:=is_equal_approx(a.y,b.y)
		# Keep the existing market paving from the cloth stall to the city well.
		if layout.walled and horizontal and is_equal_approx(a.y,5.):
			if a.x>=-62. and b.x<=62.: continue
			if a.x< -62. and b.x> -62.: b.x=-62.
			elif a.x<62. and b.x>62.: a.x=62.
		if layout.walled and a==Vector2(0,5) and b==layout.gates.south: continue
		var mid:Vector2=(a+b)*.5
		var y:float=land.height_at(mid.x,mid.y) if land!=null else 0.
		var span:=a.distance_to(b)
		var f:=_frame(mid.x,y,mid.y,0. if horizontal else PI*.5)
		var top:=.035 if horizontal else .025
		_box("road",f,Vector3(0,top-.04,0),Vector3(span+road.width,.08,road.width))

func _service(parent:Node3D,site:Dictionary,land)->void:
	var mid:Vector2=site.building
	var y:float=land.height_at(mid.x,mid.y) if land!=null else 0.
	var f:=_frame(mid.x,y,mid.y,site.angle)
	var w:float=site.size.x
	var d:float=site.size.y
	var formal:bool=site.id in ["office","school","guard"]
	var h:=3.85 if formal else 3.
	if site.id=="guesthouse": h=5.15
	if site.id=="market": h=3.55
	if site.id=="music": h=4.15
	if _rank<Places.Rank.COUNTY: h=minf(h,2.85)
	var face:=d*.5
	var plaster:="earth"
	_box("paving" if formal else "road",f,Vector3(0,.016,0),Vector3(w+.7,.04,d+.9))
	_box(plaster,f,Vector3(0,h*.5,-face+.13),Vector3(w,h,.26),true)
	for side:float in [-1.,1.]:
		if site.id=="guesthouse":
			for panel in Shutter.panels(d,h*.90,.0,side):
				var mid_panel=panel.get_center()
				_box(plaster,f,Vector3(side*(w*.5-.11),mid_panel.y,mid_panel.x),Vector3(.22,panel.size.y,panel.size.x),true)
		else:
			_box(plaster,f,Vector3(side*(w*.5-.11),h*.45,-.45),Vector3(.22,h*.9,d-.9),true)
		_column(f,side*(w*.5-.24),face-.3,0.,h,.17,formal,true)
		_column(f,side*w*.20,face-.3,0.,h,.13,formal,true)
	_box("timber",f,Vector3(0,h-.12,face-.27),Vector3(w+.2,.26,.26))
	if formal:
		_hip_roof(f.translated_local(Vector3.UP*h),w+_climate_over(1.13),d+_climate_over(1.48),_climate_rise(1.65),"dark_tile")
	elif _rank<Places.Rank.TOWN:
		_gable_roof(f.translated_local(Vector3.UP*h),w+_climate_over(1.05),d+_climate_over(1.28),_climate_rise(1.55),"reed")
	else:
		_gable_roof(f.translated_local(Vector3.UP*h),w+_climate_over(1.05),d+_climate_over(1.28),_climate_rise(1.72),"tile")
	if site.id in ["market","tea","workshop","music","guesthouse"]:
		_dress_frontage(f,site,h)
	var board:=f.translated_local(Vector3(0,h-.47,face-.12))
	var board_width:=maxf(2.9,str(site.name).length()*.44+.35)
	_box("timber",board,Vector3.ZERO,Vector3(board_width,.65,.12))
	var text:=Label3D.new()
	text.text=site.name
	text.font_size=70
	text.pixel_size=.0061
	text.modulate=Color("#edce91")
	text.outline_size=0
	text.double_sided=false
	text.visibility_range_end=110.
	var font:=SystemFont.new()
	font.font_names=PackedStringArray(["KaiTi","Microsoft YaHei","SimHei"])
	text.font=font
	parent.add_child(text)
	text.transform=board.translated_local(Vector3(0,0,.08))
	var fixtures:=preload("res://atlas/city_workstations.gd").fixtures(site)
	match site.id:
		"food":
			_counter(f,Vector3(fixtures.counter.x,0,fixtures.counter.y),2.85)
			var knead:=f.translated_local(Vector3(fixtures.knead.x,0.,fixtures.knead.y))
			_counter(knead,Vector3.ZERO,2.6)
			var board_y:float=preload("res://atlas/city_workstations.gd").KNEADING_BOARD_Y
			_box("timber",knead,Vector3(-.22,board_y-.044,0.),Vector3(1.70,.088,.70))
			_part("linen","jar",knead,Vector3(-.51,1.00,0.),Vector3(.66,.15,.46))
			_part("timber","pole",knead*_frame(.35,.99,.04).rotated_local(Vector3.BACK,PI*.5),Vector3.ZERO,Vector3(.085,.7,.085))
			var basin:=f.translated_local(Vector3(fixtures.basin.x,0.,fixtures.basin.y))
			_counter(basin,Vector3.ZERO,1.56)
			_part("clay","jar",basin,Vector3(0.,.99,0.),Vector3(.84,.32,.65))
			_part("indigo","pole",basin,Vector3(0.,1.13,0.),Vector3(.65,.018,.49))
			for j in 3: _pottery(f,Vector3(-w*.40+j*.65,0.,-face+.66),.61+j*.07)
		"tea":
			for key in ["left_table","right_table"]:
				var p:=Vector3(fixtures[key].x,0.,fixtures[key].y)
				_counter(f,p,2.4)
				_box("timber",f,p+Vector3(0,.35,1.0),Vector3(2.2,.15,.43),true)
			_pottery(f,Vector3(fixtures.jar.x,0.,fixtures.jar.y),1.15)
			var shelf:=f.translated_local(Vector3(-w*.30,0.,-face+.43))
			for shelf_y in [1.25,1.89]:
				_box("timber",shelf,Vector3(0,shelf_y,0.),Vector3(2.55,.09,.50))
				for j in 4: _part("clay","jar",shelf,Vector3(-.87+j*.56,shelf_y+.26,0.),Vector3(.37,.43,.33))
		"school":
			for row in 2:
				for side:float in [-1.,1.]:
					var p:=Vector3(side*w*.24,0.,row*1.7-1.25)
					_box("timber",f,p+Vector3.UP*.38,Vector3(2.36,.76,.76),true)
					for j in 8: _box("grain",f,p+Vector3(-.38+j*.12,.78,0.),Vector3(.10,.035,.41))
			_box("indigo",f,Vector3(0,2.16,-face+.29),Vector3(2.2,1.72,.055))
		"office":
			_counter(f,Vector3(0,0,-face+1.52),4.18)
			for j in 4:
				_box("reed",f,Vector3(-1.+j*.65,.98,-face+1.45),Vector3(.48,.17,.39))
			for side:float in [-1.,1.]:
				_box("madder",f,Vector3(side*w*.36,2.14,-face+.31),Vector3(.88,1.94,.049))
		"guard":
			var p:=Vector3(-w*.31,0,-.4)
			_part("madder","pole",f,p+Vector3.UP*1.13,Vector3(1.36,1.04,1.36))
			_part("linen","pole",f,p+Vector3.UP*1.67,Vector3(1.42,.07,1.42))
			_box("timber",f,p+Vector3.UP*.34,Vector3(1.36,.68,1.36),true)
			for j in 4: _part("timber","pole",f,Vector3(w*.25+j*.24,1.21,-.4),Vector3(.075,2.42,.075))
		"music":
			_box("timber",f,Vector3(0,.15,-face*.28),Vector3(w*.66,.30,d*.43))
			_box("vermillion",f,Vector3(0,.26,face*.15),Vector3(w*.69,.16,.22))
			for side:float in [-1.,1.]:
				_box("madder",f,Vector3(side*w*.28,1.83,-face+.31),Vector3(w*.21,2.50,.065))
			var zither:=f.translated_local(Vector3(-.5,.53,-face*.33))
			_box("ridge",zither,Vector3.ZERO,Vector3(2.14,.17,.51))
			for j in 7: _box("linen",zither,Vector3(0,.099,-.17+j*.055),Vector3(1.96,.012,.013))
			_part("madder","pole",f,Vector3(w*.21,.76,-face*.34),Vector3(.72,.72,.72))
		"guesthouse":
			# Public reception and accounts below, a screened guest gallery above.
			_box("timber",f,Vector3(0,2.72,-.4),Vector3(w-.16,.24,d-.98))
			_box("lime",f,Vector3(0,3.86,-1.65),Vector3(w-.53,2.12,d*.38))
			for side:float in [-1.,1.]:
				_lattice(f,side*w*.25,-1.62+d*.19,3.92,w*.30,.93)
				_box("madder",f,Vector3(side*(w*.5-.67),1.75,face-.28),Vector3(.50,1.52,.06))
				_part("clay","jar",f,Vector3(side*(w*.5-.86),2.22,face+.27),Vector3(.36,.46,.36))
			for rail_y in [3.10,3.49]:
				_box("timber",f,Vector3(0,rail_y,face-.98),Vector3(w-.60,.10,.11))
			for j in 13:
				_box("timber",f,Vector3((j/12.-.5)*(w-.8),3.13,face-.98),Vector3(.09,.8,.09))
			var desk:=Vector3(w*.24,0,-.88)
			_counter(f,desk,3.1)
			for j in 3: _box("reed",f,desk+Vector3(-.76+j*.62,.966,0),Vector3(.47,.075,.35))
			var bench:Vector2=Workstations.fixtures(site).bench
			for j in 2: _guest_table(f.translated_local(Vector3(bench.x,0.,bench.y-j*1.75)))
		"workshop":
			_counter(f,Vector3(-w*.22,0,-.60),3.65)
			for j in 4: _box("timber",f,Vector3(w*.30,.15+j*.22,-.65),Vector3(1.03,.20,d*.55))
			_part("timber","wheel",f.rotated_local(Vector3.FORWARD,.5*PI),Vector3(.61,-w*.29,1.),Vector3(1.20,.55,1.20))
		"market":
			for side:float in [-1.,1.]:
				_counter(f,Vector3(side*w*.28,0,.6),3.1)
			_pitch_pot(f,site)
	_fittings.dress(parent,f,site,h,fixtures)

func _dress_frontage(f:Transform3D,site:Dictionary,height:float)->void:
	var face:float=site.size.y*.5
	var width:float=site.size.x
	var cloth:String={"market":"madder","tea":"indigo","workshop":"linen","music":"madder","guesthouse":"indigo"}[site.id]
	for side:float in [-1.,1.]:
		var at:=Vector3(side*width*.33,0.,face+.06)
		if site.id in ["music","guesthouse"]:
			_box("timber",f,at+Vector3(0,height-.74,.18),Vector3(2.34,.073,.09))
			_box(cloth,f,at+Vector3(side*.57,height-1.66,.22),Vector3(.92,1.82,.04))
		var edge:=Vector3(side*(width*.5-.52),0.,face+.32)
		_pottery(f,edge,.73 if side<0. else .58)
		if site.id in ["market","workshop"]:
			_box("timber",f,edge+Vector3(-side*.70,.22,-.29),Vector3(.64,.45,.64))
			_box("reed",f,edge+Vector3(-side*.70,.47,-.29),Vector3(.58,.066,.58))
		var light_x:=side*(width*.5-.87)
		_box("timber",f,Vector3(light_x,2.03,face+.19),Vector3(.24,.075,.40))
		_beam("timber",f,Vector3(light_x,1.81,face+.015),Vector3(light_x,2.03,face+.36),.04,.04)
	for i in 8:
		var step:=Vector3((i-3.5)*.77,.009+float(i%3)*.004,face+.51+float(i%2)*.10)
		_box("paving",f,step,Vector3(.73,.032,.65))

func _pitch_pot(f:Transform3D,site:Dictionary)->void:
	var at:=preload("res://atlas/city_leisure.gd").target_local(site)
	var p:=Vector3(at.x,0.,at.y)
	_box("paving",f,p+Vector3.UP*.07,Vector3(.89,.14,.82))
	_shapes["pitch_pot"]=Fittings._turned([Vector2(.29,0.),Vector2(.29,.043),Vector2(.24,.08),
		Vector2(.35,.14),Vector2(.45,.25),Vector2(.49,.37),Vector2(.47,.48),Vector2(.35,.58),
		Vector2(.245,.65),Vector2(.215,.73),Vector2(.219,.93),Vector2(.267,.97),Vector2(.27,1.),
		Vector2(.224,1.),Vector2(.192,.94),Vector2(.18,.73),Vector2(.14,.57),Vector2(.0,.43)])
	_part("bronze","pitch_pot",f,p+Vector3.UP*.13,Vector3(.46,.67,.46))
	_part("iron","pole",f,p+Vector3.UP*.471,Vector3(.13,.014,.13))
	for side:float in [-1.,1.]:
		var loop:=f.translated_local(p+Vector3(side*.163,.59,0)).rotated_local(Vector3.RIGHT,PI*.5)
		_part("bronze","wheel",loop,Vector3.ZERO,Vector3(.138,.12,.171))

func _guest_table(f:Transform3D)->void:
	var h=Workstations.GUEST_TABLE_Y
	var w=Workstations.GUEST_TABLE_SIZE.x
	var d=Workstations.GUEST_TABLE_SIZE.y
	_collision(f,Vector3.UP*h*.5,Vector3(w,h,d))
	for p in 3:
		_box("oiled_board",f,Vector3(0.,h-.029,(p-1)*d/3.),Vector3(w,.058,d/3.-.0018))
	for s in [-1.,1.]:
		var x=s*(w*.5-.175)
		_box("timber",f,Vector3(x,.094,0.),Vector3(.112,.062,d-.017))
		_box("timber",f,Vector3(x,h-.095,0.),Vector3(.120,.078,d-.024))
		_box("timber",f,Vector3(.0,h-.091,s*(d*.5-.051)),Vector3(w-.24,.089,.046))
		_box("vermillion",f,Vector3(.0,h-.05,s*d*.5),Vector3(w-.016,.009,.008))
		for face in [-1.,1.]:
			var z=face*(d*.5-.087)
			_box("timber",f,Vector3(x,h*.5,z),Vector3(.081,h-.026,.078))
			_box("iron",f,Vector3(x,.053,z),Vector3(.086,.042,.082))
			_beam("timber",f,Vector3(x,.295,z),Vector3(x-s*.24,h-.092,z),.048,.057)
	_box("timber",f,Vector3(0.,.103,0.),Vector3(w-.286,.062,.051))

func _counter(f:Transform3D,p:Vector3,width:float)->void:
	_box("timber",f,p+Vector3.UP*.84,Vector3(width,.15,.90),true)
	for side:float in [-1.,1.]:
		var x:=side*(width*.5-.17)
		for depth:float in [-.31,.31]:
			_box("timber",f,p+Vector3(x,.39,depth),Vector3(.143,.78,.15))
		_box("timber",f,p+Vector3(x,.27,0.),Vector3(.094,.101,.68))
		_box("timber",f,p+Vector3(0,.693,side*.32),Vector3(width-.26,.16,.10))
	_box("timber",f,p+Vector3(0,.252,-.30),Vector3(width-.15,.068,.088))

func _wall_spec()->Array:
	if _rank>=Places.Rank.CAPITAL: return [10.8,16.4,12.2,12]
	if _rank>=Places.Rank.PROVINCE: return [8.8,11.4,8.4,10]
	if _rank>=Places.Rank.COMMANDERY: return [7.8,10.0,7.4,9]
	if _rank>=Places.Rank.COUNTY: return [6.6,8.6,6.4,8]
	return [4.2,3.4,2.6,3]

func _wall(f:Transform3D,length_m:float)->void:
	if _rank<Places.Rank.COUNTY:
		_palisade(f,length_m)
		return
	var spec:=_wall_spec()
	var height:float=spec[0]
	var base_t:float=spec[1]
	var top_t:float=spec[2]
	var stages:int=spec[3]
	var capital:=_rank>=Places.Rank.CAPITAL
	for i in stages:
		var t:=float(i)/float(stages)
		var thickness:=lerpf(base_t,top_t,t)
		var course:=height/float(stages)
		_box("earth",f,Vector3(0,course*(float(i)+.5),0),Vector3(length_m,course+.02,thickness))
	_collision(f,Vector3(0,height*.5,0),Vector3(length_m,height,base_t*.82))
	_box("stone",f,Vector3(0,.38,0),Vector3(length_m+.08,.76,base_t+.35))
	_box("earth",f,Vector3(0,height+.22,top_t*.38),Vector3(length_m,.44,.62))
	_box("earth",f,Vector3(0,height+.12,-top_t*.38),Vector3(length_m,.28,.52))
	var count=maxi(1,floori(length_m/2.35))
	for i in count:
		var x=(float(i)+.5)*length_m/count-length_m*.5
		_box("earth",f,Vector3(x,height+.68,top_t*.38),Vector3(1.28,.72,.64))
	var platforms:=floori(length_m/(280. if capital else 340.))
	for i in platforms:
		var x:=(float(i+1)/float(platforms+1)-.5)*length_m
		var tower:=f.translated_local(Vector3(x,0.,top_t*.22))
		var span:=8.4 if capital else (7.2 if _rank>=Places.Rank.PROVINCE else 6.2)
		_box("earth",tower,Vector3(0,height*.52,0),Vector3(span,height*1.04,base_t*.72),true)
		_box("stone",tower,Vector3(0,.36,0),Vector3(span+.3,.72,base_t*.78))
		_gate_tower(tower.translated_local(Vector3.UP*(height+.15)),span*.68,3.4,2.25)

func _palisade(f:Transform3D,length_m:float)->void:
	_box("earth",f,Vector3(0,.62,0),Vector3(length_m,1.24,3.2),true)
	_collision(f,Vector3(0,2.05,0),Vector3(length_m,4.1,2.1))
	var posts:=maxi(2,floori(length_m/.78))
	for i in posts:
		var x:=(float(i)+.5)*length_m/float(posts)-length_m*.5
		_part("timber","pole",f,Vector3(x,2.18,0),Vector3(.20,3.35,.20))
	_box("timber",f,Vector3(0,2.55,0),Vector3(length_m,.11,.14))
	_box("timber",f,Vector3(0,3.48,0),Vector3(length_m,.11,.14))
	if length_m>48.:
		var tower:=f.translated_local(Vector3(0,0,.2))
		for x in [-1.5,1.5]:
			for z in [-1.2,1.2]:
				_column(tower,x,z,1.2,3.4,.11,false,false)
		_box("timber",tower,Vector3(0,4.55,0),Vector3(3.6,.16,3.0))
		_hip_roof(tower.translated_local(Vector3.UP*4.68),4.4,3.6,1.05,"reed")

func _fortifications(parent:Node3D,layout:Dictionary,town_name:String)->void:
	var bounds:Rect2=layout.bounds
	var low:=bounds.position
	var high:=bounds.end
	for edge in ["south","north","west","east"]:
		_south_face=edge=="south"
		var doorway:Vector2=layout.gates[edge]
		var horizontal:bool=edge=="south" or edge=="north"
		var along:=Vector2.RIGHT if horizontal else Vector2.DOWN
		var start:=low.x if horizontal else low.y
		var finish:=high.x if horizontal else high.y
		var centre:=doorway.dot(along)
		var facing:float={"south":0.,"north":PI,"west":-PI*.5,"east":PI*.5}[edge]
		var gap:=16.4 if _rank>=Places.Rank.CAPITAL else (5.2 if _rank>=Places.Rank.PROVINCE else 4.4)
		if _rank<Places.Rank.COUNTY: gap=3.8
		for limits in [Vector2(start,centre-gap),Vector2(centre+gap,finish)]:
			var midpoint:Vector2=doorway+along*((limits.x+limits.y)*.5-centre)
			_wall(_frame(midpoint.x,0.,midpoint.y,facing),limits.y-limits.x)
		var gate:=_frame(doorway.x,0.,doorway.y,facing)
		_gatehouse(gate,edge=="south")
		_south_face=false
		var name:String={"south":town_name,"north":"北门","west":"西门","east":"东门"}[edge]
		if _rank<Places.Rank.COUNTY:
			name={"south":town_name,"north":"北寨门","west":"西寨门","east":"东寨门"}[edge]
		var plaque_z:=7.4 if _rank>=Places.Rank.CAPITAL else (4.2 if _rank<Places.Rank.COUNTY else 5.1)
		var plaque_y:=8.6 if _rank>=Places.Rank.CAPITAL else (4.6 if _rank<Places.Rank.COUNTY else 5.4+_rank*.28)
		_inscription(parent,gate*Vector3(0,plaque_y,plaque_z),name,Basis(Vector3.UP,facing))
	for x in [low.x,high.x]:
		for z in [low.y,high.y]:
			var f=_frame(x,0,z)
			if _rank<Places.Rank.COUNTY:
				_box("earth",f,Vector3(0,1.1,0),Vector3(5.2,2.2,5.2),true)
				for sx in [-1.4,1.4]:
					for sz in [-1.4,1.4]:
						_column(f,sx,sz,1.8,3.6,.12,false,false)
				_box("timber",f,Vector3(0,5.35,0),Vector3(3.8,.16,3.8))
				_hip_roof(f.translated_local(Vector3.UP*5.48),4.8,4.6,1.15,"reed")
				continue
			var spec:=_wall_spec()
			var corner_h:float=spec[0]+1.6
			var corner_w:=11.4 if _rank>=Places.Rank.CAPITAL else (9.2 if _rank>=Places.Rank.PROVINCE else 8.2)
			_box("earth",f,Vector3(0,corner_h*.5,0),Vector3(corner_w,corner_h,corner_w),true)
			_gate_tower(f.translated_local(Vector3(0,corner_h,0)),corner_w*.52,4.0,2.5)

func _gatehouse(gate:Transform3D,ceremonial:bool)->void:
	if _rank<Places.Rank.COUNTY:
		_stockade_gate(gate)
		return
	var capital:=_rank>=Places.Rank.CAPITAL
	var spec:=_wall_spec()
	var wall_h:float=spec[0]
	var pier_d:=13.6 if capital else (9.6 if _rank>=Places.Rank.PROVINCE else 8.2)
	var openings:Array=[]
	if capital:
		# 一门三道：中道较宽，两侧门道夹夯土隔墙，门洞用排叉柱承过梁。
		openings=[[-12.1,-6.9],[-3.7,3.7],[6.9,12.1]]
		for pier in [[-16.3,-12.1],[-6.9,-3.7],[3.7,6.9],[12.1,16.3]]:
			var mid:float=(pier[0]+pier[1])*.5
			var wide:float=pier[1]-pier[0]
			_box("earth",gate,Vector3(mid,wall_h*.5,0),Vector3(wide,wall_h,pier_d),true)
			_box("stone",gate,Vector3(mid,.40,0),Vector3(wide+.12,.80,pier_d+.28))
	else:
		var half:=4.1 if _rank>=Places.Rank.PROVINCE else 3.7
		openings=[[-half,half]]
		var pier_w:=4.2 if _rank>=Places.Rank.PROVINCE else 3.6
		for side in [-1.,1.]:
			_box("earth",gate,Vector3(side*(half+pier_w*.5),wall_h*.5,0),Vector3(pier_w,wall_h,pier_d),true)
			_box("stone",gate,Vector3(side*(half+pier_w*.5),.38,0),Vector3(pier_w+.2,.76,pier_d+.22))
	for opening in openings:
		var left:float=opening[0]
		var right:float=opening[1]
		var mid:float=(left+right)*.5
		var wide:float=right-left
		var posts:=maxi(4,ceili(pier_d/1.7))
		for x in [left+.26,right-.26]:
			for i in posts+1:
				var z:=lerpf(-pier_d*.38,pier_d*.38,float(i)/float(posts))
				_column(gate,x,z,0.,wall_h-.55,.22 if capital else .18,false,false)
		_box("timber",gate,Vector3(mid,wall_h-.28,0),Vector3(wide+.35,.62,pier_d*.92),true)
		_box("road",gate,Vector3(mid,.05,0),Vector3(wide-.15,.06,pier_d+1.1))
		_box("timber",gate,Vector3(mid,.08,0),Vector3(wide,.12,pier_d*.86))
		for side in [-1.,1.]:
			var leaf:=gate.translated_local(Vector3(mid+side*(wide*.5-.18),0,pier_d*.18))
			_box("timber",leaf,Vector3(0,wall_h*.42,0),Vector3(.12,wall_h*.78,wide*.42))
	# The gate tower is a timber 门楼 on the rammed platform, not a later white hall.
	var tower_w:=24.6 if capital else (14.8 if _rank>=Places.Rank.PROVINCE else (13.2 if _rank>=Places.Rank.COMMANDERY else 11.6))
	var tower_top:=_gate_tower(gate.translated_local(Vector3(0,wall_h,0)),tower_w,6.4 if capital else 4.8,3.4 if capital else 2.5)
	if capital or _rank>=Places.Rank.PROVINCE:
		_gate_tower(gate.translated_local(Vector3(0,wall_h+tower_top+.28,0)),16.2 if capital else 10.4,4.8 if capital else 3.8,2.5)
	if not ceremonial: return
	var que_x:=19.6 if capital else (12.4 if _rank>=Places.Rank.PROVINCE else 10.2)
	var que_h:=9.6 if capital else (8.4 if _rank>=Places.Rank.PROVINCE else (7.6 if _rank>=Places.Rank.COMMANDERY else 6.6))
	for side in [-1.,1.]:
		var que=gate.translated_local(Vector3(side*que_x,0,pier_d*.42+3.4))
		_que(que,que_h,3.7 if capital else 3.1,3.2 if capital else 2.7)
		if capital:
			_que(que.translated_local(Vector3(side*3.5,0,-1.6)),6.4,2.5,2.3,true)

func _stockade_gate(gate:Transform3D)->void:
	for side in [-1.,1.]:
		_box("stone",gate,Vector3(side*4.9,.30,0),Vector3(3.15,.60,5.4))
		for course in 3:
			_box("earth",gate,Vector3(side*4.9,.78+course*.82,0),Vector3(2.7-course*.08,.84,5.05),course==0)
		_column(gate,side*2.55,1.85,0.,5.55,.19,false,true)
		_column(gate,side*2.55,-1.85,0.,5.55,.19,false,true)
		_box("timber",gate,Vector3(side*2.38,2.35,.7),Vector3(.12,4.05,1.35))
	_box("timber",gate,Vector3(0,5.48,0),Vector3(5.7,.34,4.2),true)
	_box("road",gate,Vector3(0,.04,0),Vector3(4.6,.06,6.4))
	_hip_roof(gate.translated_local(Vector3.UP*5.72),7.6,4.6,_climate_rise(1.12),"reed",false)

func _yard_wall(f:Transform3D,len:float)->void:
	_box("earth",f,Vector3(0,.85,0),Vector3(len,1.7,.39),true)
	_box("ridge",f,Vector3(0,1.76,0),Vector3(len+.06,.16,.57))

func _court_enclosure(cx:float,cz:float,half_w:float,half_d:float,gate_half:float)->void:
	_yard_wall(_frame(cx,0.,cz-half_d),half_w*2.)
	_yard_wall(_frame(cx-half_w,0.,cz,PI*.5),half_d*2.)
	_yard_wall(_frame(cx+half_w,0.,cz,PI*.5),half_d*2.)
	var wing:=half_w-gate_half
	if wing>1.1:
		_yard_wall(_frame(cx-gate_half-wing*.5,0.,cz+half_d),wing)
		_yard_wall(_frame(cx+gate_half+wing*.5,0.,cz+half_d),wing)

func _banner(at:Vector3,height:float,cloth:="madder")->void:
	var f:=_frame(at.x,at.y,at.z)
	_part("timber","pole",f,Vector3(0,height*.5,0),Vector3(.11,height,.11))
	_box("timber",f,Vector3(.42,height-.18,0),Vector3(.92,.08,.08))
	_box(cloth,f,Vector3(.46,height-1.05,0),Vector3(.78,1.62,.035))
	_box("grain",f,Vector3(.46,height-.28,0),Vector3(.82,.06,.04))

func _vessel(at:Vector3,scale_value:float=1.)->void:
	var f:=_frame(at.x,at.y,at.z)
	_box("stone",f,Vector3(0,.16,0),Vector3(.72*scale_value,.32,.72*scale_value))
	_part("bronze","jar",f,Vector3(0,.58*scale_value,0),Vector3(.46*scale_value,.62*scale_value,.46*scale_value))
	_part("bronze","pole",f,Vector3(0,.92*scale_value,0),Vector3(.22*scale_value,.10,.22*scale_value))

func _plant(x:float,z:float,scale_value:float)->void:
	_court_trees.append(Transform3D(Basis(Vector3.UP,_rng.randf()*TAU).scaled_local(Vector3.ONE*scale_value),Vector3(x,0.,z)))

func _instance_court_trees(parent:Node3D)->void:
	if _court_trees.is_empty(): return
	var meshes:Array=preload("res://atlas/botany.gd").new().tree(_belt==2,613+_rank*17)
	var leaves:=ShaderMaterial.new()
	leaves.shader=preload("res://atlas/local_leaves.gdshader")
	leaves.set_shader_parameter("sprigs",preload("res://atlas/foliage_sprigs.png"))
	leaves.set_shader_parameter("broadleaf",preload("res://atlas/surfaces/oak_leaves.png"))
	leaves.set_shader_parameter("needles",preload("res://atlas/surfaces/spruce_bough.png"))
	if _belt==2: leaves.set_shader_parameter("season_tint",Color("#44674f"))
	var bark:=ShaderMaterial.new()
	bark.shader=preload("res://atlas/local_bark.gdshader")
	bark.set_shader_parameter("bark_map",preload("res://luoyang/bark_willow_Diffuse.jpg"))
	if _land!=null:
		_land.woodland_materials.append(bark)
		_land.woodland_materials.append(leaves)
	var foliage:=MultiMesh.new()
	foliage.transform_format=MultiMesh.TRANSFORM_3D
	foliage.mesh=meshes[1]
	foliage.instance_count=_court_trees.size()
	var trunks:=MultiMesh.new()
	trunks.transform_format=MultiMesh.TRANSFORM_3D
	trunks.mesh=meshes[0]
	trunks.instance_count=_court_trees.size()
	var native:=1.68 if _belt==2 else 1.53
	for i in _court_trees.size():
		var pose:Transform3D=_court_trees[i]
		var height:=pose.basis.get_scale().y
		var size:=height/native
		pose.basis=Basis(Vector3.UP,pose.basis.get_euler().y).scaled_local(Vector3(size*1.04,size,size))
		if _land!=null:
			pose.origin.y=_land.height_at(pose.origin.x,pose.origin.z)
		foliage.set_instance_transform(i,pose)
		trunks.set_instance_transform(i,pose)
	var crowns:=MultiMeshInstance3D.new()
	crowns.name="CourtTrees"
	crowns.multimesh=foliage
	crowns.material_override=leaves
	parent.add_child(crowns)
	var stems:=MultiMeshInstance3D.new()
	stems.name="CourtTrunks"
	stems.multimesh=trunks
	stems.material_override=bark
	parent.add_child(stems)

func _rural_centre(parent:Node3D,rank:int,town_name:String)->void:
	var frame := Transform3D.IDENTITY
	# A timber sign at the south road and open fields at the settlement edge.
	for side in [-1.,1.]:
		_box("timber",frame,Vector3(-6.4+side,1.27,43.4),Vector3(.19,2.54,.19),true)
	_inscription(parent,Vector3(-6.4,2.2,43.52),town_name)
	_village_gate(frame,rank)
	_plant(-8.2,36.4,7.4)
	_plant(8.4,36.8,7.8)
	var thatch:="reed" if rank<Places.Rank.TOWN else ""
	for i in 4+rank*2:
		var side := -1. if i%2==0 else 1.
		var lot := _frame(side*_rng.randf_range(15.,24.),0.,-22.+16.*floori(i*.5),-side*1.20+_rng.randf_range(-.21,.21))
		if rank == Places.Rank.VILLAGE:
			village_doors[["clinic","inn","tavern","gaming"][i]] = lot.translated_local(Vector3(0,0,3.7))
		_hall(lot,_rng.randf_range(5.1,8.1),4.2,2.35,false,true,true,thatch)
		_pottery(lot,Vector3(2.6,0,3.2),.65)
		_yard_wall(lot*_frame(5.1,0,.4,PI*.5),7.2)
		_yard_wall(lot*_frame(-5.1,0,.4,PI*.5),7.2)
		_yard_wall(lot*_frame(0,0,-3.5),10.4)
		_yard_wall(lot*_frame(-3.15,0,4.15),3.6)
		_yard_wall(lot*_frame(3.15,0,4.15),3.6)
		if rank==Places.Rank.VILLAGE and i%2==0:
			_granary(lot*_frame(-3.4,0,3.6))
	if rank == Places.Rank.VILLAGE:
		village_doors["entertainment"] = _frame(0,0,-27.2)
	_hall(_frame(0,0,-32.),7.+rank*2.5,6.3,2.6+rank*.35,rank>=Places.Rank.TOWN,true,rank==Places.Rank.VILLAGE,thatch)
	_box("road",frame,Vector3(0,.02,-27.2),Vector3(16.4,.04,12.6))
	_court_enclosure(0.,-31.2,12.2,8.4,3.3)
	_pottery(_frame(-4.6,0,-24.8),Vector3.ZERO,.72)
	_pottery(_frame(4.8,0,-24.6),Vector3.ZERO,.64)
	_plant(-9.4,-23.6,7.2)
	_plant(9.6,-23.8,7.6)
	_plant(-9.2,-36.4,8.0)
	_plant(9.4,-36.2,7.4)
	if rank>=Places.Rank.TOWNSHIP:
		_banner(Vector3(-4.4,0,-23.4),4.6,"indigo")
		_banner(Vector3(4.4,0,-23.4),4.6,"madder")
	if rank>=Places.Rank.TOWNSHIP:
		var look=_frame(18.,0,-38.)
		for x in [-1.3,1.3]:
			for z in [-1.1,1.1]:
				_column(look,x,z,0.,5.2,.11,false,true)
		_box("timber",look,Vector3(0,5.25,0),Vector3(3.4,.14,3.0))
		_hip_roof(look.translated_local(Vector3.UP*5.38),4.2,3.6,1.05,"reed" if rank<Places.Rank.TOWN else "tile")
	if rank==Places.Rank.TOWN:
		for side in [-1.,1.]:
			_hall(_frame(side*33.,0,20.,PI),12.,5.,3.1,true)
			_yard_wall(_frame(side*33.,0,14.),14.)

func _village_gate(frame:Transform3D,rank:int)->void:
	# 里门：夯土门墩夹着可走的门道，门扇向内打开，门顶用四坡屋面，避免正面只剩一块三角草顶。
	var roof:="reed" if rank<Places.Rank.TOWN else "tile"
	for side in [-1.,1.]:
		_box("stone",frame,Vector3(side*4.35,.28,40.1),Vector3(2.85,.56,3.55))
		for course in 3:
			_box("earth",frame,Vector3(side*4.35,.72+course*.78,40.1),Vector3(2.45-course*.08,.80,3.25),course==0)
		_column(frame,side*2.35,38.7,0.,5.65,.17,false,true)
		_column(frame,side*2.35,41.5,0.,5.65,.17,false,true)
		_box("timber",frame,Vector3(side*2.22,2.45,40.85),Vector3(.12,4.15,1.15))
	_box("timber",frame,Vector3(0,5.58,40.1),Vector3(5.35,.34,3.05),true)
	_box("timber",frame,Vector3(0,5.38,38.7),Vector3(5.2,.16,.18))
	_box("timber",frame,Vector3(0,5.38,41.5),Vector3(5.2,.16,.18))
	_box("timber",frame,Vector3(0,4.92,41.62),Vector3(4.6,.14,.14))
	_box("road",frame,Vector3(0,.035,40.1),Vector3(4.4,.05,5.2))
	_hip_roof(_frame(0,5.82,40.1),7.2,3.8,_climate_rise(.88),roof,false)

func _granary(f:Transform3D)->void:
	for x in [-.88,.88]:
		for z in [-.72,.72]:
			_column(f,x,z,0,.69,.12,false,true)
			_box("stone",f,Vector3(x,.08,z),Vector3(.46,.16,.46))
	_box("timber",f,Vector3(0,.74,0),Vector3(2.4,.18,2.2))
	_box("earth",f,Vector3(0,1.72,0),Vector3(2.15,1.85,1.95),true)
	_gable_roof(f.translated_local(Vector3.UP*2.72),3.1,2.8,.95,"reed")

func _yamen_gate(rank:int)->void:
	var gate=_frame(0,0,-18.4)
	var half:=2.3 if rank<Places.Rank.PROVINCE else 2.8
	var pier_h:=3.15 if rank<Places.Rank.PROVINCE else 3.55
	for side in [-1.,1.]:
		_box("earth",gate,Vector3(side*(half+1.55),pier_h*.5,0),Vector3(2.9,pier_h,2.15),true)
		_box("stone",gate,Vector3(side*(half+1.55),.28,0),Vector3(3.15,.56,2.4))
		_column(gate,side*half,0.,0.,pier_h+.25,.15,true,true)
	_box("timber",gate,Vector3(0,pier_h+.08,0),Vector3(half*2.+.7,.32,.42),true)
	for side in [-1.,1.]:
		_box("timber",gate,Vector3(side*(half-.55),pier_h*.48,.18),Vector3(.12,pier_h*.86,1.7))
	_hip_roof(_frame(0,pier_h+.32,-18.4),6.4+_climate_over(.5),half*2.+2.2+_climate_over(.3),_climate_rise(1.18),"dark_tile",false)

func _yamen(rank:int)->void:
	var court=_frame(0,0,-32)
	var order := rank-Places.Rank.COUNTY
	if rank==Places.Rank.CAPITAL:
		# 压缩后的南宫前殿：高台基、面阔殿身、东西堂和宫阙，尺度小于考古德阳殿。
		_box("paving",court,Vector3(0,.03,8.),Vector3(46.,.05,28.))
		_box("stone",court,Vector3(0,1.15,-1.2),Vector3(42.4,2.3,20.6),true)
		_box("earth",court,Vector3(0,2.42,-1.2),Vector3(40.6,.28,18.8))
		for i in 5:
			_box("stone",court,Vector3(0,.28+i*.38,10.4-i*.42),Vector3(8.6-i*.18,.36,.48))
		_hall(court.translated_local(Vector3(0,2.56,-1.2)),34.8,14.6,7.2,true)
		for side in [-1.,1.]:
			_hall(_frame(side*24.,0,-28,-side*PI*.5),16.4,8.2,4.6,true)
			_yard_wall(_frame(side*32.,0,-30.,PI*.5),36.)
			_yard_wall(_frame(side*21.,0,-12.),24.)
			_que(_frame(side*11.5,0,-8.),8.2,3.4,3.0)
			for i in 7:
				var rail_x:float=side*(6.4+float(i)*2.35)
				_column(court,rail_x,8.85,2.30,1.05,.08,false,false)
			_box("timber",court,Vector3(side*13.4,3.28,8.85),Vector3(14.6,.10,.12))
			_banner(Vector3(side*8.6,0,-20.2),7.1,"madder" if side<0. else "indigo")
			_vessel(Vector3(side*6.4,2.56,-24.2),1.18)
			_plant(side*17.4,-18.6,8.4)
			_plant(side*17.8,-27.4,9.0)
			_plant(side*16.9,-36.8,8.6)
		_yard_wall(_frame(0,0,-48.),64.)
		return
	var court_w:=22.+order*3.4
	_box("paving",court,Vector3(0,.025,3.),Vector3(court_w,.035,14.4+order))
	_yamen_gate(rank)
	var hall_lift:=1.15 if _belt==1 else (-.18 if _belt==2 else 0.)
	if rank>=Places.Rank.COMMANDERY:
		_box("stone",court,Vector3(0,.55+hall_lift*.5,-1.1),Vector3(20.4+order*1.4,1.1+maxf(hall_lift,0.),9.6),true)
		if _belt==1:
			for x in [-7.2,-2.4,2.4,7.2]:
				_column(court,x,3.4,1.1+hall_lift,3.6,.14,true,false)
			_box("timber",court,Vector3(0,4.55+hall_lift,3.4),Vector3(16.4,.18,.22))
		_hall(court.translated_local(Vector3(0,1.1+hall_lift,-1.1)),18.4+order*1.5,7.4+(0.4 if _belt==2 else 0.),4.4+order*.42,true)
	else:
		if _belt==1:
			_box("stone",court,Vector3(0,.62,-.2),Vector3(19.6,1.24,8.8),true)
			for x in [-6.4,6.4]:
				_column(court,x,3.6,1.24,3.4,.13,true,false)
			_hall(court.translated_local(Vector3(0,1.24,0)),18.4,7.2,4.3,true)
		else:
			_hall(court,18.4,7.2+(.35 if _belt==2 else 0.),4.3,true)
	if _belt==2:
		_yard_wall(_frame(-court_w*.5,0,-32.,PI*.5),16.)
		_yard_wall(_frame(court_w*.5,0,-32.,PI*.5),16.)
	if rank>=Places.Rank.COMMANDERY:
		var look=_frame(18.+order,0,-40.)
		for x in [-1.4,1.4]:
			for z in [-1.2,1.2]:
				_column(look,x,z,0.,6.1,.12,false,true)
		_box("timber",look,Vector3(0,6.15,0),Vector3(3.6,.16,3.2))
		_hip_roof(look.translated_local(Vector3.UP*6.28),4.6,4.0,1.15,"dark_tile")
	if rank>=Places.Rank.PROVINCE:
		_hall(court.translated_local(Vector3(0,0,-13.6)),13.2,5.6,3.5,true)
		for side in [-1.,1.]:
			_que(_frame(side*15.6,0,-29.4),7.2,2.9,2.5)
	for side in [-1.,1.]:
		_hall(_frame(side*(12.+order),0,-26,-side*PI*.5),8.0+order*.4,4.5,2.9,true)
		_yard_wall(_frame(side*(16.+order),0,-30.,PI*.5),23.+order*2.)
		_yard_wall(_frame(side*(10.+order*.4),0,-18.5),12.+order)
		_plant(side*(court_w*.42),-21.4,7.4+order*.35)
		_plant(side*(court_w*.40),-36.2,7.8+order*.3)
		_vessel(Vector3(side*4.6,0,-22.8),.92+order*.08)
	if rank>=Places.Rank.COMMANDERY:
		_banner(Vector3(-5.2,0,-19.6),5.4,"indigo")
		_banner(Vector3(5.2,0,-19.6),5.4,"madder")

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
				_beam("timber",f,Vector3(col*1.75,2.54,-1.16),Vector3(col*1.75,2.25,details.awnings.depth()-.135),.064,.073)
				_beam("timber",f,Vector3(col*1.75,1.94,.99),Vector3(col*1.75,2.29,.58),.052,.063)
			_box("timber",f,Vector3(0,2.559,-1.12),Vector3(4.19,.081,.079))
			_box("timber",f,Vector3(0,2.225,details.awnings.depth()-.165),Vector3(4.10,.079,.079))
			details.awnings.put(details.root,f,i+details.locality+int(side>0.))
			# Keep the loom-side bolts and one row of handmade goods. Other
			# counters use the detailed local produce, pottery and fabric meshes.
			if (side>0. and i==0) or (side<0. and i>0 and i%2==1):
				_box("timber",f,Vector3(0,.75,.38),Vector3(3.32,.16,1.06),true)
				for col in [-1.,1.]:
					_box("timber",f,Vector3(col*1.32,.36,.40),Vector3(.18,.72,.68))
			else:
				_collision(f,Vector3(0,.75,.38),Vector3(3.32,.16,1.06))
				details.stand(f,i+int(side>0.))
			var post=f.translated_local(Vector3(2.17,0,.62))
			_box("timber",post,Vector3(0,1.64,0),Vector3(.08,3.28,.08))
			_box("timber",post,Vector3(.36,3.18,0),Vector3(.83,.07,.07))
			_box(fabric,post,Vector3(.42,2.71,0),Vector3(.55,.88,.035))
			if side>0. and i==0:
				# A bolt lies across the counter with its loose end down the front.
				for j in 4:
					var dye:String=["blue_bolt","red_bolt","flax_bolt","blue_bolt"][j]
					var roll:=f.translated_local(Vector3(-1.14+j*.74,.94,.36))
					roll=roll.rotated_local(Vector3.BACK,.5*PI)
					_part(dye,"pole",roll,Vector3.ZERO,Vector3(.24,.64,.24))
					_part("timber","pole",roll,Vector3.ZERO,Vector3(.053,.69,.053))
					_cloth_span(f,dye,Vector3(-1.14+j*.74,0,0),.625,false)
				continue
			if side>0. or i%2==0: continue
			for j in 4:
				var p=Vector3(-1.14+j*.74,.84,.42)
				_fittings.street_wares(self,f,p,i%3)

func _cloth_span(frame:Transform3D,dye:String,offset:Vector3,width:float,canopy:bool)->void:
	var tool:=_surface_for(dye)
	# A continuous sheet rests on the board before curving over its edge.
	var profile:PackedVector2Array=PackedVector2Array([Vector2(.846,.35),Vector2(.850,.58),
		Vector2(.851,.82),Vector2(.847,.905),Vector2(.83,.925),Vector2(.79,.931),Vector2(.66,.942),Vector2(.45,.957)])
	if canopy:
		profile=PackedVector2Array([Vector2(2.58,-1.12),Vector2(2.47,-.66),Vector2(2.39,-.18),
			Vector2(2.34,.30),Vector2(2.30,.78),Vector2(2.28,1.18),Vector2(2.26,1.25),Vector2(2.08,1.26)])
	var steps:=20
	for row in range(profile.size()-1):
		for col in steps:
			var points:PackedVector3Array=[]
			var uvs:PackedVector2Array=[]
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
				var r:int=row+corner.y
				var u:float=float(col+corner.x)/steps
				var v:float=float(r)/(profile.size()-1)
				var pleat:=cos(24.*u+v*1.8)+.53*sin(41.*u-v)
				var y:=profile[r].x
				var z:=profile[r].y
				if canopy:
					y-=.22*sin(PI*u)*(.63+.37*sin(v*PI))
					y+=.035*pleat
					z+=.024*pleat*v
				else:
					z+=.011*pleat*smoothstep(.5,1.,v)
					y+=.005*pleat+.024*sin(4.2*u+offset.x)*v*v
				points.append(frame*(offset+Vector3((u-.5)*width,y,z)))
				uvs.append(Vector2(u,v))
			_tri(tool,points[0],points[1],points[2],uvs[0],uvs[1],uvs[2])
			_tri(tool,points[1],points[3],points[2],uvs[1],uvs[3],uvs[2])

func _loom(f:Transform3D)->void:
	# The warp descends from the rear beam to the growing cloth at the seat.
	for side in [-1.,1.]:
		var x:float=side*.61
		_beam("timber",f,Vector3(x,.12,-.83),Vector3(x,1.40,-.90),.074,.091)
		_beam("timber",f,Vector3(x,.09,.82),Vector3(x,.77,.82),.084,.092)
		_beam("timber",f,Vector3(x,.23,-.84),Vector3(x,.23,.84),.088,.082)
		_beam("timber",f,Vector3(x,1.21,-.86),Vector3(x,.72,.84),.082,.070)
		_box("timber",f,Vector3(x, .42,1.21),Vector3(.095,.84,.11))
	for axis in [Vector3(0,1.37,-.86),Vector3(0,.76,.82)]:
		var beam:=f.translated_local(axis)
		beam=beam.rotated_local(Vector3.BACK,PI*.5)
		_part("timber","pole",beam,Vector3.ZERO,Vector3(.11,1.46,.11))
		_part("linen","pole",beam,Vector3.ZERO,Vector3(.15,.91,.15))
	for thread in 42:
		var x:=lerpf(-.45,.45,thread/41.)
		_beam("linen" if thread%9>1 else "indigo",f,Vector3(x,1.43,-.86),Vector3(x,.94,.41),.006,.006)
	_beam("linen",f,Vector3(0,.94,.41),Vector3(0,.828,.82),.92,.018)
	for z in [-.20,-.10]:
		_box("timber",f,Vector3(0,1.22,z),Vector3(1.09,.037,.037))
		_box("timber",f,Vector3(0,1.00,z),Vector3(1.09,.032,.032))
		for i in 16:
			_box("reed",f,Vector3(-.45+i*.06,1.11,z),Vector3(.006,.22,.006))
	_beam("timber",f,Vector3(-.20,.965,.44),Vector3(.16,.964,.52),.038,.033)
	_box("timber",f,Vector3(0,.45,1.21),Vector3(1.35,.080,.34),true)
	_collision(f,Vector3(0,.56,0),Vector3(1.32,1.12,1.72))


func _cart(f:Transform3D)->void:
	details.put("Cart",f,Vector3(.96,.96,.88),125.)
	_collision(f,Vector3(0,.82,0),Vector3(1.46,.16,1.87))

func _outer_villages(land,rank:int,layout:Dictionary)->void:
	# Ferry landing, south-road farms, and outlying settlements share the
	# county's timber construction, but follow the relief of their own site.
	var sites=[Vector2(land.river_x(-65.)-88.,-65.),Vector2(-31.,392.),
		Vector2(30.,780.),Vector2(-620.,330.),Vector2(920.,-290.),Vector2(-960.,-430.),Vector2(45.,-1350.)]
	for site in sites:
		if layout.walled and layout.bounds.grow(65.).has_point(site): continue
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
				_hall(f,w,4.5,_rng.randf_range(2.25,3.0),false,true,true,"reed")
				_yard_wall(f*_frame(0,0,-3.6),w+2.2)
