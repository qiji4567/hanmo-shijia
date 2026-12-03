extends Node3D

# All houses share a small library of instanced meshes. Detail is culled by
# street block, while the simple roof and plaster shell remain visible from orbit.
const CELL:=170.
const BASE:=Vector2(12.,8.)
var _batches:Dictionary={}
var _obstacles:Dictionary={}
var _reserved:Dictionary={}
var _builder:SurfaceTool
var _gardens:Array=[]
var _trees:Dictionary={}

func build(layout:Dictionary,land,seed_value:int)->void:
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
		var cols:=floori(block.size.x/20.)
		var rows:=floori(block.size.y/18.)
		var garden_row:=rng.randi_range(0,maxi(rows-1,0))
		var garden_col:=rng.randi_range(0,maxi(cols-1,0))
		var has_garden:=rng.randf()<.78
		var axis:=rng.randi_range(0,1)
		for row in rows:
			for col in cols:
				var center:=block.position+Vector2((col+.5)*block.size.x/cols,(row+.5)*block.size.y/rows)
				center+=Vector2(rng.randf_range(-1.35,1.35),rng.randf_range(-1.0,1.))
				var size:=Vector2(rng.randf_range(10.,14.),rng.randf_range(6.6,8.7))
				var angle:float=(PI if row%2 else 0.) if axis==0 else (PI*.5 if col%2 else -PI*.5)
				var envelope:=size if axis==0 else Vector2(size.y,size.x)
				var footprint:=Rect2(center-envelope*.5,envelope).grow(1.6)
				if _occupied(footprint): continue
				if has_garden and row==garden_row and absi(col-garden_col)<2:
					_garden(center,land,rng)
				else:
					_house(center,size,angle,land,rng)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://atlas/ward_house.gdshader")
	mat.set_shader_parameter("earth_plaster",preload("res://atlas/surfaces/rammed_earth.jpg"))
	mat.set_shader_parameter("timber_grain",preload("res://atlas/surfaces/brown_planks_03.jpg"))
	if land!=null: land.exposed_surfaces.append(mat)
	var shells:Array[ArrayMesh]=[]
	var trim_meshes:Array[ArrayMesh]=[]
	for variety in 3:
		shells.append(_model(variety,false))
		trim_meshes.append(_model(variety,true))
	for key:Vector3i in _batches:
		var poses:Array=_batches[key]
		_instances(shells[key.z],poses,mat,false)
		_instances(trim_meshes[key.z],poses,mat,true)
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
	var key:=Vector3i(cell.x,cell.y,rng.randi_range(0,2))
	var y:float=land.height_at(center.x,center.y) if land!=null else 0.
	var pose:=Transform3D(Basis(Vector3.UP,angle).scaled_local(Vector3(size.x/BASE.x,rng.randf_range(.91,1.12),size.y/BASE.y)),Vector3(center.x,y,center.y))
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
	if trim:
		stand.visibility_range_end=220.
		stand.visibility_range_end_margin=18.
		stand.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

func _model(variety:int,trim:bool)->ArrayMesh:
	_builder=SurfaceTool.new()
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walls:Color=[Color("#a08967"),Color("#b3a286"),Color("#9f8d74")][variety]
	walls.a=.5
	var roof:Color=[Color("#535650"),Color("#65645b"),Color("#5d5d54")][variety]
	roof.a=.16
	var timber:=Color("#56473b")
	var sill:=Color("#786f61")
	var ridge_length:float=[4.6,5.45,6.5][variety]
	var ridge_height:float=[4.86,5.68,4.58][variety]
	if not trim:
		_box(Vector3(0,1.55,0),Vector3(12.,3.1,8.),walls)
		_box(Vector3(0,.16,0),Vector3(12.15,.34,8.17),sill)
		var a:=Vector3(-6.55,3.05,-4.65)
		var b:=Vector3(6.55,3.05,-4.65)
		var eave:=5.34 if variety==1 else 4.65
		var c:=Vector3(6.55,3.05,eave)
		var d:=Vector3(-6.55,3.05,eave)
		var left:=Vector3(-ridge_length,ridge_height,0)
		var right:=Vector3(ridge_length,ridge_height,0)
		_quad(a,b,right,left,Vector3.UP,roof)
		_quad(d,c,right,left,Vector3.UP,roof)
		_face(a,d,left,Vector3.UP,roof)
		_face(b,c,right,Vector3.UP,roof)
	else:
		var door:float=[0.,-1.2,1.03][variety]
		_box(Vector3(door,1.04,4.04),Vector3(1.51,2.08,.12),timber.darkened(.24))
		_box(Vector3(door,2.11,4.14),Vector3(1.76,.17,.19),timber)
		_box(Vector3(door,.12,4.33),Vector3(1.68,.24,.65),sill)
		for index in 6:
			var plank_tone:=timber.lightened(.03+float(index%3)*.055)
			_box(Vector3(door+(index-2.5)*.231,1.10,4.127),Vector3(.214,1.88,.044),plank_tone)
		for side in [-1.,1.]:
			_box(Vector3(door+side*.78,1.12,4.145),Vector3(.13,2.10,.20),timber)
			_box(Vector3(door+side*.14,1.19,4.174),Vector3(.079,.13,.045),Color("#846e49"))
		_box(Vector3(0,3.02,4.01),Vector3(12.16,.18,.18),timber)
		for col in 11:
			_box(Vector3((col-5)*1.10,2.94,4.26),Vector3(.12,.17,.48),timber)
		for side:float in [-1.,1.]:
			var x:=side*3.64
			_box(Vector3(x,1.73,4.06),Vector3(1.65,.96,.13),timber)
			_box(Vector3(x,1.73,4.14),Vector3(1.43,.77,.025),Color("#bda985"))
			for offset:float in [-.42,0.,.42]:
				_box(Vector3(x+offset,1.73,4.17),Vector3(.05,.78,.05),timber)
			_box(Vector3(x,1.73,4.17),Vector3(1.45,.055,.05),timber)
			_box(Vector3(x,1.18,4.125),Vector3(1.79,.11,.24),timber)
			_box(Vector3(side*5.77,1.72,4.035),Vector3(.13,2.67,.14),timber)
			_box(Vector3(side*5.07,.18,4.36),Vector3(.81,.32,.52),sill)
			_box(Vector3(side*5.07,.33,4.36),Vector3(.92,.069,.61),timber)
		_box(Vector3(0,ridge_height+.035,0),Vector3(ridge_length*2.+.25,.18,.22),roof)
		if variety==1:
			for x:float in [-5.52,5.52]:
				_box(Vector3(x,1.48,5.03),Vector3(.17,2.95,.17),timber)
			_box(Vector3(0,2.91,5.03),Vector3(11.71,.15,.16),timber)
	return _builder.commit()
