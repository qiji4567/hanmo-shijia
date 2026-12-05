extends Node3D

const Region = preload("res://atlas/region_woodland.gd")
const LIMIT := 2000.0
const EXTENT := 3400.0
const HORIZON_EXTENT := 10000.0
const GRID := 256
const HILL_TREE_NAMES := {0: "阔叶树", 1: "松树", 6: "樟树", 7: "榕树"}
var noise := FastNoiseLite.new()
var range_noise := FastNoiseLite.new()
var watershed := preload("res://atlas/district_watershed.gd").new()
var stream:MeshInstance3D
var phase := 0.0
var altitude := 100.0
var ground_material := ShaderMaterial.new()
var river_material := ShaderMaterial.new()
var flood := 0.
var leafy_stands := Node3D.new()
var winter_stands := Node3D.new()
var evergreen_stands := Node3D.new()
var field_plants = preload("res://atlas/field_observations.gd").new()
var woodland_leaf := StandardMaterial3D.new()

func river_x(z:float)->float:
	return watershed.river_x(z)

func flood_depth(x:float,z:float,bed:float) -> float:
	if flood <= 0. or absf(x-river_x(z)) > 26.+17.*flood: return 0.
	return maxf(0.,watershed.RIVER_LEVEL+1.36*flood-bed)

func observation_at(x:float,z:float) -> String:
	if flood_depth(x,z,height_at(x,z)) > .12: return "河水"
	return watershed.observation_at(x,z)

func height_at(x:float,z:float)->float:
	var distance=Vector2(x,z).length()
	var h=noise.get_noise_2d(x,z)
	var fringe=smoothstep(350.,880.,distance)
	var ridges=smoothstep(1250.,2900.,distance)
	var rise=(.60+.48*h)*22.*fringe+(.54+.56*h)*ridges*(115.+clampf(altitude*.25,0.,260.))
	if distance>1700.:
		# Long, oblique crests interleave with valleys beyond the inhabited basin.
		var crest_field=range_noise.get_noise_2d(x*.68+z*.34,z-.32*x)
		var crest=1.-smoothstep(.035,.57,absf(crest_field+.075*h))
		rise+=smoothstep(1700.,5100.,distance)*(.16+.84*crest)*(285.+clampf(altitude*.30,0.,320.))
	var bank=smoothstep(16.,42.,absf(x-river_x(z)))
	var bed := lerpf(-3.3,rise,bank)
	var sand := watershed.sand_fraction(x,z)
	bed = lerpf(bed,maxf(bed,watershed.RIVER_LEVEL+0.85),sand)
	return watershed.stream_terrain(x,z,bed)

func build(seed_value:int,metres:float,town_name:String="")->void:
	noise.seed=seed_value
	noise.frequency=.00072
	noise.fractal_octaves=4
	range_noise.seed=seed_value+53
	range_noise.frequency=.00032
	range_noise.fractal_octaves=2
	altitude=metres
	phase=fposmod(float(seed_value)*.013,TAU)
	watershed.configure(town_name,altitude,phase)
	var vertices:=PackedVector3Array()
	var colors:=PackedColorArray()
	var normals:=PackedVector3Array()
	var indices:=PackedInt32Array()
	var columns:=PackedFloat32Array()
	var rows:=PackedFloat32Array()
	for i in GRID+1:
		columns.append(coordinate(i))
		rows.append(coordinate(i))
	if watershed.has_stream:
		# These rows follow both banks. Extra columns resolve the lip and pool
		# without increasing mesh density across the rest of the district.
		for run in [0., 8., 17., watershed.FALL_RUN-9., watershed.FALL_RUN-.5, watershed.FALL_RUN+.9, watershed.FALL_RUN+6., watershed.SPRING_RUN]:
			columns.append(watershed.mouth_x+run)
		for offset in [-16.,-8.,-5.,-3.,0.,3.,5.,8.,16.]:
			rows.append(watershed.MOUTH_Z+offset)
		columns.sort()
		rows.sort()
	var side:=columns.size()
	for row in rows.size():
		for col in side:
			var x:=columns[col]
			var z:=rows[row]
			var run:=x-watershed.mouth_x
			if watershed.has_stream and run > -50. and run < watershed.SPRING_RUN+80.:
				var influence:=smoothstep(-50.,0.,run)*(1.-smoothstep(watershed.SPRING_RUN,watershed.SPRING_RUN+80.,run))
				z+=(watershed.stream_z(run)-watershed.MOUTH_Z)*influence*(1.-smoothstep(25.,270.,absf(z-watershed.MOUTH_Z)))
			vertices.append(Vector3(x,height_at(x,z),z))
			var gravel:=0.0
			if watershed.near_stream(x,z,9.0):
				gravel=1.0-smoothstep(3.0,9.0,absf(z-watershed.stream_z(run))-watershed.width(run))
			colors.append(Color(watershed.sand_fraction(x,z),gravel,0.0))
			var i=row*side+col
			if row<rows.size()-1 and col<side-1: indices.append_array(PackedInt32Array([i,i+1,i+side,i+1,i+side+1,i+side]))
	# Use the sampled surface for normals, including where the distant grid widens.
	for row in rows.size():
		for col in side:
			var left=vertices[row*side+maxi(0,col-1)]
			var right=vertices[row*side+mini(side-1,col+1)]
			var north=vertices[maxi(0,row-1)*side+col]
			var south=vertices[mini(rows.size()-1,row+1)*side+col]
			normals.append((south-north).cross(right-left).normalized())
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var land=MeshInstance3D.new()
	land.mesh=mesh
	ground_material.shader=preload("res://atlas/district_ground.gdshader")
	ground_material.set_shader_parameter("meadow",preload("res://atlas/surfaces/aerial_grass_rock.jpg"))
	ground_material.set_shader_parameter("soil",preload("res://atlas/surfaces/brown_mud_dry.jpg"))
	ground_material.set_shader_parameter("loam",preload("res://atlas/surfaces/brown_mud.jpg"))
	ground_material.set_shader_parameter("river_phase",phase)
	land.material_override=ground_material
	add_child(land)
	make_water()
	if watershed.has_stream:
		stream = watershed.make_stream()
		add_child(stream)
		add_child(watershed.make_bank_rocks(self,seed_value))
	woodland(seed_value,town_name)

func coordinate(i:int)->float:
	var value=float(i)*2./GRID-1.
	var local=EXTENT*(absf(value)*.16+pow(absf(value),2.2)*.84)
	var outer=maxf(0.,(local-LIMIT)/(EXTENT-LIMIT))
	return signf(value)*(local+(HORIZON_EXTENT-EXTENT)*outer*outer)

func make_water()->void:
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in int(2.*HORIZON_EXTENT/20.):
		var z=-HORIZON_EXTENT+20*i
		var points=[Vector3(river_x(z)-26,-1.5,z),Vector3(river_x(z)+26,-1.5,z),
			Vector3(river_x(z+20)-26,-1.5,z+20),Vector3(river_x(z+20)+26,-1.5,z+20)]
		for j in [0,1,2,1,3,2]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(points[j])
	var water=MeshInstance3D.new()
	water.mesh=tool.commit()
	river_material.shader=preload("res://atlas/district_water.gdshader")
	river_material.set_shader_parameter("river_phase",phase)
	water.material_override=river_material
	add_child(water)

func woodland(seed_value:int,town_name:String="")->void:
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	var groves:Dictionary={}
	for i in 24000:
		var x=rng.randf_range(-2700,2700)
		var z=rng.randf_range(-2700,2700)
		var r=Vector2(x,z).length()
		var grove_threshold=.09+.92*smoothstep(2000.,2700.,r)
		if r<325 or abs(x-river_x(z))<35 or abs(x)<50 or noise.get_noise_2d(x*2.2,z*2.2)<grove_threshold: continue
		if watershed.near_stream(x,z,7.0): continue
		var size=rng.randf_range(4.0,7.6)
		var pos=Vector3(x,height_at(x,z)-.35,z)
		var tree_kind: int
		if Region.MIX.has(town_name):
			var species := Region.grove(town_name, rng)
			tree_kind = species if species >= 6 else int(species in [2,3])
		else:
			tree_kind = int(noise.get_noise_2d(x*4.7+310.,z*4.7)>.18)
		# Keep hill stands in independent batches so ridges outside the camera are culled.
		var cell:=Vector3i(floori(x/600.),tree_kind,floori(z/600.))
		if not groves.has(cell): groves[cell]=[]
		field_plants.add_plant(HILL_TREE_NAMES[tree_kind], pos)
		groves[cell].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3.ONE*size),pos))
	add_child(evergreen_stands)
	add_child(leafy_stands)
	add_child(winter_stands)
	var botany=preload("res://atlas/botany.gd")
	var broadleaf:Mesh=botany.new().distant_tree(false)
	var pine_crown:Mesh=botany.new().distant_tree(true)
	var bare_branches:Mesh=botany.new().distant_boughs()
	woodland_leaf.albedo_texture=preload("res://atlas/foliage_sprigs.png")
	woodland_leaf.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	woodland_leaf.alpha_scissor_threshold=.32
	woodland_leaf.cull_mode=BaseMaterial3D.CULL_DISABLED
	var needles:StandardMaterial3D=woodland_leaf.duplicate()
	needles.albedo_color=Color("#66816f")
	var bark:=StandardMaterial3D.new()
	bark.albedo_color=Color("#615446")
	bark.cull_mode=BaseMaterial3D.CULL_DISABLED
	var evergreen:StandardMaterial3D=woodland_leaf.duplicate()
	evergreen.albedo_color=Color("#50835c")
	var evergreen_meshes := {}
	for cell in groves:
		if cell.y >= 6:
			if not evergreen_meshes.has(cell.y):
				evergreen_meshes[cell.y] = botany.new().distant_evergreen(cell.y == 7)
			scatter_stand(evergreen_stands,groves[cell],evergreen_meshes[cell.y],evergreen)
		elif cell.y==1:
			scatter_stand(self,groves[cell],pine_crown,needles)
		else:
			scatter_stand(leafy_stands,groves[cell],broadleaf,woodland_leaf)
			scatter_stand(winter_stands,groves[cell],bare_branches,bark)
	set_woodland_season(0)

func set_woodland_season(season:int)->void:
	leafy_stands.visible=season!=3
	winter_stands.visible=season==3
	ground_material.set_shader_parameter("dormancy",preload("res://atlas/seasonal_climate.gd").GRASS_DORMANCY[season])
	var tints=[Color("#aaca88"),Color("#799a6b"),Color("#d9a15d"),Color.WHITE]
	woodland_leaf.albedo_color=tints[clampi(season,0,3)]

func scatter_stand(parent:Node3D,stands:Array,mesh:Mesh,material:Material)->void:
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=stands.size()
	for i in stands.size(): mm.set_instance_transform(i,stands[i])
	var distant=MultiMeshInstance3D.new()
	distant.multimesh=mm
	distant.material_override=material
	distant.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(distant)


