extends Node3D

# All houses share a small library of instanced meshes. Detail is culled by
# street block, while the simple roof and plaster shell remain visible from orbit.
const CELL:=170.
const BASE:=Vector2(12.,8.)
const Entry=preload("res://atlas/ward_entry.gd")
var fronts
var _batches:Dictionary={}
var _obstacles:Dictionary={}
var _reserved:Dictionary={}
var _builder:SurfaceTool
var _gardens:Array=[]
var _trees:Dictionary={}
var _rank:=3
var _belt:=0

func build(layout:Dictionary,land,seed_value:int,rank:int=3,belt:int=0)->void:
	_rank=rank
	_belt=belt
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value+61
	for group in [layout.sites,layout.lots]:
		for plot in group:
			var center:Vector2=plot.building
			var exclusion:=Rect2(center-plot.size*.5,plot.size).grow(3.)
			_reserve(exclusion)
			if plot.id.begins_with("home_"):
				_house(center,plot.size,plot.angle,land,rng)
	for block:Rect2 in layout.blocks:
		var pitch:=Vector2(20.,18.)
		var keep:=1.
		if _rank<=0:
			pitch=Vector2(32.,28.)
			keep=.40
		elif _rank==1:
			pitch=Vector2(27.,23.)
			keep=.55
		elif _rank==2:
			pitch=Vector2(23.,20.)
			keep=.72
		var cols:=maxi(1,floori(block.size.x/pitch.x))
		var rows:=maxi(1,floori(block.size.y/pitch.y))
		var garden_row:=rng.randi_range(0,maxi(rows-1,0))
		var garden_col:=rng.randi_range(0,maxi(cols-1,0))
		var has_garden:=rng.randf()<(.92 if _rank<3 else .78)
		var axis:=rng.randi_range(0,1)
		for row in rows:
			for col in cols:
				var center:=block.position+Vector2((col+.5)*block.size.x/cols,(row+.5)*block.size.y/rows)
				center+=Vector2(rng.randf_range(-1.35,1.35),rng.randf_range(-1.0,1.))
				var size:=Vector2(rng.randf_range(10.,14.),rng.randf_range(6.6,8.7))
				if _rank<3: size*=rng.randf_range(.78,.92)
				var angle:float=(PI if row%2 else 0.) if axis==0 else (PI*.5 if col%2 else -PI*.5)
				var envelope:=size if axis==0 else Vector2(size.y,size.x)
				var footprint:=Rect2(center-envelope*.5,envelope).grow(1.6)
				if _occupied(footprint): continue
				if rng.randf()>keep:
					_garden(center,land,rng)
					continue
				if has_garden and row==garden_row and absi(col-garden_col)<2:
					_garden(center,land,rng)
				else:
					_house(center,size,angle,land,rng)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://atlas/ward_house.gdshader")
	mat.set_shader_parameter("earth_plaster",preload("res://atlas/surfaces/rammed_earth.jpg"))
	mat.set_shader_parameter("timber_grain",preload("res://atlas/surfaces/brown_planks_03.jpg"))
	mat.set_shader_parameter("masonry",preload("res://luoyang/castle_brick_01_Diffuse.jpg"))
	mat.set_shader_parameter("patches",preload("res://luoyang/clay_plaster_Diffuse.jpg"))
	mat.set_shader_parameter("fired",preload("res://luoyang/grey_roof_tiles_Diffuse.jpg"))
	mat.set_shader_parameter("straw",preload("res://luoyang/thatch_roof_angled_Diffuse.jpg"))
	if land!=null: land.exposed_surfaces.append(mat)
	var shells:Array[ArrayMesh]=[]
	var trim_meshes:Array[ArrayMesh]=[]
	var fine:Array[ArrayMesh]=[]
	for variety in 5:
		var entry=Entry.new()
		entry.configure(variety,_rank,_belt)
		shells.append(_model(variety,false))
		trim_meshes.append(_model(variety,true,entry))
		fine.append(entry.fine())
	for key:Vector3i in _batches:
		var poses:Array=_batches[key]
		_instances(shells[key.z],poses,mat,false)
		_instances(trim_meshes[key.z],poses,mat,true)
	fronts=preload("res://atlas/ward_fronts.gd").new()
	fronts.name="WardFronts"
	add_child(fronts)
	fronts.build(_batches,CELL,fine,mat)
	_build_gardens()
	for cell:Vector2i in _obstacles:
		var shape:=ConcavePolygonShape3D.new()
		shape.backface_collision=true
		shape.set_faces(_obstacles[cell])
		var body:=StaticBody3D.new()
		body.collision_layer=1
		body.collision_mask=0
		add_child(body)
		var obstacle:=CollisionShape3D.new()
		obstacle.shape=shape
		body.add_child(obstacle)
	_batches.clear()
	_obstacles.clear()
	_reserved.clear()
	_gardens.clear()
	_trees.clear()

func _reserve(rect:Rect2)->void:
	for ix in range(floori(rect.position.x/CELL),floori(rect.end.x/CELL)+1):
		for iz in range(floori(rect.position.y/CELL),floori(rect.end.y/CELL)+1):
			var cell:=Vector2i(ix,iz)
			if not _reserved.has(cell): _reserved[cell]=[]
			_reserved[cell].append(rect)

func _occupied(rect:Rect2)->bool:
	for ix in range(floori(rect.position.x/CELL),floori(rect.end.x/CELL)+1):
		for iz in range(floori(rect.position.y/CELL),floori(rect.end.y/CELL)+1):
			for reserved:Rect2 in _reserved.get(Vector2i(ix,iz),[]):
				if reserved.intersects(rect): return true
	return false

func _house(center:Vector2,size:Vector2,angle:float,land,rng:RandomNumberGenerator)->void:
	var cell:=Vector2i((center/CELL).floor())
	var key:=Vector3i(cell.x,cell.y,rng.randi_range(0,4))
	var y:float=land.height_at(center.x,center.y) if land!=null else 0.
	var pose:=Transform3D(Basis(Vector3.UP,angle).scaled_local(Vector3(size.x/BASE.x,rng.randf_range(.91,1.12),size.y/BASE.y)),Vector3(center.x,y,center.y))
	if land!=null:
		var axis:=Vector2(pose.basis.x.x,pose.basis.x.z).normalized()
		var eave_pad:=1.55 if _belt==1 else (.92 if _belt==2 else 1.2)
		var roof_rise:=2.08 if _belt==1 else (1.36 if _belt==2 else 1.7)
		land.weather_roofs.append({"center":Vector3(center.x,y+3.2,center.y),"axis":axis,
			"rise":roof_rise*pose.basis.y.length(),"half":Vector2(size.x,size.y)*.5+Vector2(eave_pad,eave_pad)})
	if not _batches.has(key): _batches[key]=[]
	_batches[key].append(pose)
	if not _obstacles.has(cell): _obstacles[cell]=PackedVector3Array()
	var half:=size*.5 if absf(cos(angle))>.5 else Vector2(size.y,size.x)*.5
	var corners:=[Vector3(center.x-half.x,y-.18,center.y-half.y),Vector3(center.x+half.x,y-.18,center.y-half.y),Vector3(center.x+half.x,y-.18,center.y+half.y),Vector3(center.x-half.x,y-.18,center.y+half.y)]
	var walls:=PackedVector3Array()
	for j in 4:
		var a:Vector3=corners[j]
		var b:Vector3=corners[(j+1)%4]
		walls.append_array(PackedVector3Array([a,b,a+Vector3.UP*3.3,b,b+Vector3.UP*3.3,a+Vector3.UP*3.3]))
	_obstacles[cell].append_array(walls)

func _garden(center:Vector2,land,rng:RandomNumberGenerator)->void:
	var y:float=land.height_at(center.x,center.y) if land!=null else 0.
	var cell:=Vector2i((center/CELL).floor())
	_gardens.append(Transform3D(Basis.IDENTITY,Vector3(center.x,y+.012,center.y)))
	if not _trees.has(cell): _trees[cell]=[]
	for i in rng.randi_range(2,4):
		var at:=Vector3(center.x+rng.randf_range(-5.8,5.8),y,center.y+rng.randf_range(-4.1,4.1))
		var scale_value:=rng.randf_range(3.7,6.8)
		_trees[cell].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3.ONE*scale_value),at))

func _build_gardens()->void:
	if _gardens.is_empty(): return
	var soil:=StandardMaterial3D.new()
	soil.albedo_color=Color("#80936a")
	soil.albedo_texture=preload("res://atlas/surfaces/aerial_grass_rock.jpg")
	soil.uv1_scale=Vector3(4.,4.,1.)
	var plot:=PlaneMesh.new()
	plot.size=Vector2(15.,11.6)
	_instances(plot,_gardens,soil,false)
	var boughs=preload("res://atlas/botany.gd").new().distant_tree(true)
	var needles:=StandardMaterial3D.new()
	needles.albedo_texture=preload("res://atlas/foliage_sprigs.png")
	needles.albedo_color=Color("#5e7959")
	needles.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	needles.alpha_scissor_threshold=.38
	needles.cull_mode=BaseMaterial3D.CULL_DISABLED
	var trunk:=CylinderMesh.new()
	trunk.top_radius=.022
	trunk.bottom_radius=.048
	trunk.height=1.15
	trunk.radial_segments=5
	trunk.rings=0
	var bark:=StandardMaterial3D.new()
	bark.albedo_color=Color("#695844")
	for cell in _trees:
		var foliage:Array=_trees[cell]
		_instances(boughs,foliage,needles,false)
		var trunks:Array=[]
		for tree:Transform3D in foliage:
			trunks.append(tree.translated_local(Vector3.UP*.575))
		_instances(trunk,trunks,bark,false)

func _instances(mesh:Mesh,poses:Array,material:Material,trim:bool)->void:
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=poses.size()
	for i in poses.size(): mm.set_instance_transform(i,poses[i])
	var stand:=MultiMeshInstance3D.new()
	stand.multimesh=mm
	stand.material_override=material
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
	if primed: stand.custom_aabb=bounds.grow(1.5)
	if trim:
		stand.visibility_range_end=192.
		stand.visibility_range_end_margin=18.
	add_child(stand)

func _face(a:Vector3,b:Vector3,c:Vector3,outward:Vector3,color:Color)->void:
	var normal:=(b-a).cross(c-a)
	var points:=[a,b,c]
	if normal.dot(outward)>0.: points=[a,c,b]
	else: normal=-normal
	for p:Vector3 in points:
		_builder.set_color(color)
		_builder.set_normal(normal.normalized())
		_builder.add_vertex(p)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3,color:Color)->void:
	_face(a,b,c,n,color)
	_face(a,c,d,n,color)

func _box(at:Vector3,size:Vector3,color:Color)->void:
	var lo:=at-size*.5
	var hi:=at+size*.5
	var a:=Vector3(lo.x,lo.y,lo.z)
	var b:=Vector3(hi.x,lo.y,lo.z)
	var c:=Vector3(hi.x,lo.y,hi.z)
	var d:=Vector3(lo.x,lo.y,hi.z)
	var up:=Vector3.UP*size.y
	_quad(a,b,b+up,a+up,Vector3.FORWARD,color)
	_quad(b,c,c+up,b+up,Vector3.RIGHT,color)
	_quad(c,d,d+up,c+up,Vector3.BACK,color)
	_quad(d,a,a+up,d+up,Vector3.LEFT,color)
	_quad(a+up,b+up,c+up,d+up,Vector3.UP,color)

func _model(variety:int,trim:bool,entry=null)->ArrayMesh:
	_builder=SurfaceTool.new()
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walls:Color=[Color("#a08967"),Color("#b3a286"),Color("#9f8d74"),Color("#ab9778"),Color("#96856c")][variety]
	if _belt==2: walls=[Color("#9a8460"),Color("#a8906c"),Color("#8f7a58"),Color("#a38b64"),Color("#877456")][variety]
	elif _belt==1: walls=[Color("#8f7d62"),Color("#9d8b70"),Color("#86755c"),Color("#948266"),Color("#7f6e56")][variety]
	walls.a=.5
	var thatch:=_rank<3
	var roof:Color=[Color("#535650"),Color("#65645b"),Color("#5d5d54"),Color("#4b4e4a"),Color("#6a675c")][variety]
	if _belt==1: roof=[Color("#3e4744"),Color("#4a524c"),Color("#454c48"),Color("#38423f"),Color("#525850")][variety]
	elif _belt==2: roof=[Color("#6a675c"),Color("#757266"),Color("#615e55"),Color("#5a584f"),Color("#7a7668")][variety]
	if thatch: roof=[Color("#8f7848"),Color("#846f42"),Color("#9a8450"),Color("#7c6a3c"),Color("#a08a54")][variety]
	if thatch and _belt==2: roof=[Color("#9a8450"),Color("#8f7a48"),Color("#a89058"),Color("#867444"),Color("#b09660")][variety]
	roof.a=.78 if thatch else .16
	var timber:=Color("#56473b")
	var sill:=Color("#786f61")
	sill.a=.344
	var ridge_length:float=[4.6,5.45,6.5,3.9,5.85][variety]
	var ridge_height:float=[5.05,5.62,4.78,5.28,4.92][variety] if thatch else [4.86,5.68,4.58,5.12,4.72][variety]
	if not trim:
		var floor_y:=.96 if _belt==1 else (.10 if _belt==2 else .16)
		var wall_w:=12.72 if _belt==2 else 12.
		var wall_d:=8.58 if _belt==2 else 8.
		_box(Vector3(0,1.55+floor_y*.35,0),Vector3(wall_w,3.1,wall_d),walls)
		_box(Vector3(0,floor_y,0),Vector3(wall_w+.15,.34+floor_y,wall_d+.17),sill)
		if _belt==1:
			for x:float in [-5.15,5.15]:
				for z:float in [-3.15,3.15]:
					_box(Vector3(x,floor_y*.5,z),Vector3(.32,floor_y,.32),timber)
			_box(Vector3(0,.18,wall_d*.5+.42),Vector3(2.4,.36,.72),sill)
		# Common houses use a timber-and-earth shell under an overhanging gable roof.
		var eave:=5.85 if _belt==1 else (4.18 if _belt==2 else 4.85)
		var eave_x:=7.18 if _belt==1 else (6.38 if _belt==2 else 6.7)
		var ridge_z:=0.
		var eave_y:=3.02+floor_y*.35
		var ridge_y:=ridge_height+(.42 if _belt==1 else (-.46 if _belt==2 else 0.))
		if _rank>=3 and (variety==2 or variety==4) and not thatch:
			var hip:=ridge_length*.5+1.1
			_quad(Vector3(-eave_x,eave_y,-eave),Vector3(eave_x,eave_y,-eave),Vector3(hip,ridge_y,ridge_z),Vector3(-hip,ridge_y,ridge_z),Vector3.UP,roof)
			_quad(Vector3(-eave_x,eave_y,eave),Vector3(eave_x,eave_y,eave),Vector3(hip,ridge_y,ridge_z),Vector3(-hip,ridge_y,ridge_z),Vector3.UP,roof)
			_face(Vector3(-eave_x,eave_y,-eave),Vector3(-eave_x,eave_y,eave),Vector3(-hip,ridge_y,0),Vector3.LEFT,roof)
			_face(Vector3(eave_x,eave_y,-eave),Vector3(eave_x,eave_y,eave),Vector3(hip,ridge_y,0),Vector3.RIGHT,roof)
		else:
			_quad(Vector3(-eave_x,eave_y,-eave),Vector3(eave_x,eave_y,-eave),Vector3(eave_x,ridge_y,ridge_z),Vector3(-eave_x,ridge_y,ridge_z),Vector3.UP,roof)
			_quad(Vector3(-eave_x,eave_y,eave),Vector3(eave_x,eave_y,eave),Vector3(eave_x,ridge_y,ridge_z),Vector3(-eave_x,ridge_y,ridge_z),Vector3.UP,roof)
			_face(Vector3(-eave_x,eave_y,-eave),Vector3(-eave_x,eave_y,eave),Vector3(-eave_x,ridge_y,ridge_z),Vector3.LEFT,walls)
			_face(Vector3(eave_x,eave_y,-eave),Vector3(eave_x,eave_y,eave),Vector3(eave_x,ridge_y,ridge_z),Vector3.RIGHT,walls)
			if thatch:
				var drop:=Vector3.DOWN*.18
				var under:=roof.darkened(.22)
				_quad(Vector3(-eave_x,eave_y,-eave)+drop,Vector3(eave_x,eave_y,-eave)+drop,Vector3(eave_x,ridge_y,ridge_z)+drop,Vector3(-eave_x,ridge_y,ridge_z)+drop,Vector3.DOWN,under)
				_quad(Vector3(-eave_x,eave_y,eave)+drop,Vector3(eave_x,eave_y,eave)+drop,Vector3(eave_x,ridge_y,ridge_z)+drop,Vector3(-eave_x,ridge_y,ridge_z)+drop,Vector3.DOWN,under)
		var yard:=Color("#8d7a5c")
		yard.a=.5
		_box(Vector3(-7.15,0.92,0.2),Vector3(.38,1.84,11.4),yard)
		_box(Vector3(7.15,0.92,0.2),Vector3(.38,1.84,11.4),yard)
		_box(Vector3(0,0.92,-5.55),Vector3(14.6,1.84,.38),yard)
		_box(Vector3(-4.55,0.92,5.75),Vector3(5.3,1.84,.38),yard)
		_box(Vector3(4.55,0.92,5.75),Vector3(5.3,1.84,.38),yard)
	else:
		if entry:entry.street(_builder)
		var door:float=[0.,-1.2,1.03,.62,-.74][variety]
		var front:=4.04 if _belt!=2 else 4.33
		_box(Vector3(door,1.04,front),Vector3(1.51,2.08,.12),timber.darkened(.24))
		_box(Vector3(door,2.11,front+.10),Vector3(1.76,.17,.19),timber)
		_box(Vector3(door,.12,front+.29),Vector3(1.68,.24,.65),sill)
		for index in 6:
			var plank_tone:=timber.lightened(.03+float(index%3)*.055)
			_box(Vector3(door+(index-2.5)*.231,1.10,front+.087),Vector3(.214,1.88,.044),plank_tone)
		for side in [-1.,1.]:
			_box(Vector3(door+side*.78,1.12,front+.105),Vector3(.13,2.10,.20),timber)
			_box(Vector3(door+side*.14,1.19,front+.134),Vector3(.079,.13,.045),Entry.BRONZE)
		_box(Vector3(0,3.02,front-.03),Vector3(12.16,.18,.18),timber)
		for col in 11:
			_box(Vector3((col-5)*1.10,2.94,front+.22),Vector3(.12,.17,.48),timber)
		for side:float in [-1.,1.]:
			var x:=side*3.64
			_box(Vector3(x,1.73,front+.02),Vector3(1.65,.96,.13),timber)
			_box(Vector3(x,1.73,front+.10),Vector3(1.43,.77,.025),Color(.721,.582,.405,.672))
			for offset:float in [-.42,0.,.42]:
				_box(Vector3(x+offset,1.73,front+.13),Vector3(.05,.78,.05),timber)
			_box(Vector3(x,1.73,front+.13),Vector3(1.45,.055,.05),timber)
			_box(Vector3(x,1.18,front+.085),Vector3(1.79,.11,.24),timber)
			_box(Vector3(side*5.77,1.72,front-.005),Vector3(.13,2.67,.14),timber)
			_box(Vector3(side*5.07,.18,front+.32),Vector3(.81,.32,.52),sill)
			_box(Vector3(side*5.07,.33,front+.32),Vector3(.92,.069,.61),timber)
		var ridge_y:=ridge_height+(.42 if _belt==1 else (-.46 if _belt==2 else 0.))
		_box(Vector3(0,ridge_y+.035,0),Vector3(13.5,.34 if thatch else .18,.36 if thatch else .22),roof)
		if thatch:
			var eave_z:=5.45 if _belt==1 else (4.38 if _belt==2 else 4.85)
			_box(Vector3(0,3.08,-eave_z),Vector3(13.3,.26,.34),roof)
			_box(Vector3(0,3.08,eave_z),Vector3(13.3,.26,.34),roof)
		_box(Vector3(0,.08,5.75),Vector3(2.15,.16,.72),sill)
		if variety==1:
			for x:float in [-5.52,5.52]:
				_box(Vector3(x,1.48,5.03),Vector3(.17,2.95,.17),timber)
			_box(Vector3(0,2.91,5.03),Vector3(11.71,.15,.16),timber)
		else:
			for x:float in [-4.85,4.85]:
				_box(Vector3(x,1.42,front+.92),Vector3(.15,2.72,.15),timber)
			_box(Vector3(0,2.78,front+.92),Vector3(10.1,.14,.15),timber)
			_box(Vector3(0,.10,front+1.05),Vector3(10.4,.16,.72),sill)
	_builder.index()
	return _builder.commit()
