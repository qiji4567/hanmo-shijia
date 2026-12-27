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
var region
var region_center := Vector2.ZERO
var region_datum := 0.
var regional_samples := {}

var city_bounds:=Rect2()
var ground_material := ShaderMaterial.new()
var exposed_surfaces:Array[ShaderMaterial]=[]
var weather_roofs:Array[Dictionary]=[]
var last_surface_weather:=Vector2(-1.,-1.)
var water_material := ShaderMaterial.new()
var flood := 0.
var leafy_stands := Node3D.new()
var winter_stands := Node3D.new()
var evergreen_stands := Node3D.new()
var field_plants = preload("res://atlas/field_observations.gd").new()
var woodland_leaf := ShaderMaterial.new()
var woodland_materials:Array[ShaderMaterial]=[]
var terrain_x := PackedFloat32Array()
var terrain_z := PackedFloat32Array()
var terrain_vertices := PackedVector3Array()

# Keep the settlement's level building pads and bridge, then join their
# approaches to the same surveyed hills visible from the surrounding map.
func bind_region(source, location:Vector2, world_seed:int) -> void:
	region=preload("res://atlas/country_land.gd").new()
	add_child(region)
	region.setup(source,location,world_seed)
	region_center=region.from_map(location)
	region_datum=region.height_at(region_center.x,region_center.y)

func regional_weight(point:Vector2)->float:
	if region==null: return 0.
	var outside:=point.distance_to(point.clamp(city_bounds.position,city_bounds.end))
	return smoothstep(30.,150.,outside)*smoothstep(600.,1600.,point.length())

func landscape_height(point:Vector2)->float:
	# Sample the regional relief once per 32 m post during street construction.
	var cell:=Vector2i((point/32.).floor())
	var grid:=point/32.-Vector2(cell)
	var north:=lerpf(regional_post(cell),regional_post(cell+Vector2i.RIGHT),grid.x)
	var south:=lerpf(regional_post(cell+Vector2i.DOWN),regional_post(cell+Vector2i.ONE),grid.x)
	return lerpf(north,south,grid.y)

func regional_post(cell:Vector2i)->float:
	if not regional_samples.has(cell):
		var local:=region_center+Vector2(cell)*32.
		regional_samples[cell]=region.height_at(local.x,local.y)-region_datum
	return regional_samples[cell]

func weather_surfaces(wetness:float,snow:float)->void:
	var state:=Vector2(wetness,snow)
	if last_surface_weather.is_equal_approx(state): return
	last_surface_weather=state
	for material in exposed_surfaces:
		material.set_shader_parameter("surface_wet",wetness)
		material.set_shader_parameter("surface_snow",snow)

func river_x(z:float)->float:
	return watershed.river_x(z)

func flood_depth(x:float,z:float,bed:float) -> float:
	if flood <= 0. or absf(x-river_x(z)) > 26.+17.*flood: return 0.
	return maxf(0.,watershed.RIVER_LEVEL+1.36*flood-bed)

func observation_at(x:float,z:float) -> String:
	if flood_depth(x,z,height_at(x,z)) > .12: return "河水"
	return watershed.observation_at(x,z)

func height_at(x:float,z:float)->float:
	var point:=Vector2(x,z)
	var blend:=regional_weight(point)
	if blend>=1. and not watershed.near_stream(x,z,34.) and watershed.sand_fraction(x,z)==0.: return landscape_height(point)
	var distance=point.length()
	var h=noise.get_noise_2d(x,z)
	var fringe=smoothstep(350.,880.,distance)
	var ridges=smoothstep(1250.,2900.,distance)
	var rise=(.60+.48*h)*22.*fringe+(.54+.56*h)*ridges*(115.+clampf(altitude*.25,0.,260.))
	if distance>1700.:
		# Long, oblique crests interleave with valleys beyond the inhabited basin.
		var crest_field=range_noise.get_noise_2d(x*.68+z*.34,z-.32*x)
		var crest=1.-smoothstep(.035,.57,absf(crest_field+.075*h))
		rise+=smoothstep(1700.,5100.,distance)*(.16+.84*crest)*(285.+clampf(altitude*.30,0.,320.))
	var channel_distance=absf(x-river_x(z))
	# Tributary slopes descend gradually into the broad valley behind the city.
	# A narrow incised channel confined between high cliffs would break the skyline.
	var valley=smoothstep(42.,850.,channel_distance)
	rise*=lerpf(valley,1.,smoothstep(LIMIT,HORIZON_EXTENT*.64,absf(z)))
	var bank=smoothstep(16.,42.,channel_distance)
	# Beyond the playable valley the river drops behind the foothills.
	bank=lerpf(bank,1.,smoothstep(LIMIT,HORIZON_EXTENT*.65,absf(z)))
	var terrain=lerpf(-3.3,rise,bank)
	if city_bounds.has_area():
		var dx=maxf(maxf(city_bounds.position.x-x,x-city_bounds.end.x),0.)
		var dz=maxf(maxf(city_bounds.position.y-z,z-city_bounds.end.y),0.)
		var outside:=Vector2(dx,dz).length()
		var channel_influence:float=(1.-smoothstep(30.,160.,channel_distance))*smoothstep(6.,67.,outside)
		# Outside the river floodplain, leave an approach road beyond each gate.
		terrain*=lerpf(smoothstep(110.,640.,outside),1.,channel_influence)
	if blend>0.: terrain = lerpf(terrain,landscape_height(point),blend)
	terrain = lerpf(terrain,maxf(terrain,watershed.RIVER_LEVEL+0.85),watershed.sand_fraction(x,z))
	return watershed.stream_terrain(x,z,terrain)

func build(seed_value:int,metres:float,layout_or_town:Variant={},town_name:String="")->void:
	if layout_or_town is Dictionary and layout_or_town.has("bounds"):
		city_bounds=layout_or_town.bounds
	elif layout_or_town is String:
		town_name = layout_or_town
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
	var axis_x:=PackedFloat32Array()
	var axis_z:=PackedFloat32Array()
	for i in GRID+1:
		axis_x.append(coordinate(i))
		axis_z.append(coordinate(i))
	if city_bounds.has_area():
		# Explicit outer samples keep the sparse foothill mesh from clipping the
		# walls or covering houses at the northern edge of the 3.8 km capital.
		for pad in [12.,70.,110.,145.,195.,270.,355.,460.,570.,640.]:
			axis_x.append(city_bounds.position.x-pad)
			axis_x.append(city_bounds.end.x+pad)
			axis_z.append(city_bounds.position.y-pad)
			axis_z.append(city_bounds.end.y+pad)
		axis_x.sort()
		axis_z.sort()
	if watershed.has_stream:
		# These axis_z follow both banks. Extra axis_x resolve the lip and pool
		# without increasing mesh density across the rest of the district.
		for run in [0., 8., 17., watershed.FALL_RUN-9., watershed.FALL_RUN-.5, watershed.FALL_RUN+.9, watershed.FALL_RUN+6., watershed.SPRING_RUN]:
			axis_x.append(watershed.mouth_x+run)
		for offset in [-16.,-8.,-5.,-3.,0.,3.,5.,8.,16.]:
			axis_z.append(watershed.MOUTH_Z+offset)
		axis_x.sort()
		axis_z.sort()
	var side:=axis_x.size()
	for row in axis_z.size():
		for col in side:
			var x:=axis_x[col]
			var z:=axis_z[row]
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
			if row<axis_z.size()-1 and col<side-1: indices.append_array(PackedInt32Array([i,i+1,i+side,i+1,i+side+1,i+side]))
	# Use the sampled surface for normals, including where the distant grid widens.
	for row in axis_z.size():
		for col in side:
			var left=vertices[row*side+maxi(0,col-1)]
			var right=vertices[row*side+mini(side-1,col+1)]
			var north=vertices[maxi(0,row-1)*side+col]
			var south=vertices[mini(axis_z.size()-1,row+1)*side+col]
			normals.append((south-north).cross(right-left).normalized())
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	terrain_x = axis_x
	terrain_z = axis_z
	terrain_vertices = vertices
	var land=MeshInstance3D.new()
	land.mesh=mesh
	ground_material.shader=preload("res://atlas/district_ground.gdshader")
	ground_material.set_shader_parameter("meadow",preload("res://atlas/surfaces/aerial_grass_rock.jpg"))
	ground_material.set_shader_parameter("soil",preload("res://atlas/surfaces/brown_mud_dry.jpg"))
	ground_material.set_shader_parameter("soil_height",preload("res://atlas/surfaces/brown_mud_dry_height.jpg"))
	ground_material.set_shader_parameter("loam",preload("res://atlas/surfaces/brown_mud.jpg"))
	ground_material.set_shader_parameter("river_phase",phase)
	if city_bounds.has_area():
		ground_material.set_shader_parameter("city_bounds",Vector4(city_bounds.position.x,city_bounds.position.y,city_bounds.end.x,city_bounds.end.y))
	land.material_override=ground_material
	add_child(land)
	make_water()
	if watershed.has_stream:
		stream = watershed.make_stream()
		add_child(stream)
		add_child(watershed.make_bank_rocks(self,seed_value))
	woodland(seed_value,town_name)

var street_surfaces: Array[Transform3D] = []

func street_height_at(x:float,z:float) -> float:
	var height:=drawn_height_at(x,z)
	if absf(z+65.)<2.65 and absf(x-river_x(-65.))<39.: height=maxf(height,.08)
	var point:=Vector3(x,0.,z)
	for surface in street_surfaces:
		var local:=surface.affine_inverse()*point
		if absf(local.x)<=.5 and absf(local.z)<=.5:
			height=maxf(height,(surface*Vector3(local.x,.5,local.z)).y)
	return height

func drawn_height_at(x:float,z:float) -> float:
	if terrain_vertices.is_empty() or absf(x)>HORIZON_EXTENT or absf(z)>HORIZON_EXTENT:
		return height_at(x,z)
	var col := grid_interval(terrain_x,x)
	var tx := inverse_lerp(terrain_x[col],terrain_x[col+1],x)
	var side := terrain_x.size()
	# Stream-bank samples curve with the channel. Find the two rendered edges
	# at this x so the centimetre camera rests on the actual mesh triangle.
	var row := 0
	var high := terrain_z.size()-1
	while high-row>1:
		var mid := (row+high)>>1
		var start := mid*side+col
		if lerpf(terrain_vertices[start].z,terrain_vertices[start+1].z,tx)<=z: row=mid
		else: high=mid
	var index := row*side+col
	var north := terrain_vertices[index].lerp(terrain_vertices[index+1],tx)
	var diagonal := terrain_vertices[index+side].lerp(terrain_vertices[index+1],tx)
	var south := terrain_vertices[index+side].lerp(terrain_vertices[index+side+1],tx)
	var edge := north if z<diagonal.z else south
	var y := diagonal.y
	if not is_equal_approx(edge.z,diagonal.z):
		y = lerpf(edge.y,diagonal.y,inverse_lerp(edge.z,diagonal.z,z))
	var river_row := floorf(z/20.)*20.
	var rendered_axis := lerpf(river_x(river_row),river_x(river_row+20.),(z-river_row)/20.)
	var reach := 1.-regional_weight(Vector2(rendered_axis,z))
	return maxf(y,-1.5) if absf(x-rendered_axis)<42.*reach else y

static func grid_interval(axis:PackedFloat32Array,point:float) -> int:
	var low := 0
	var high := axis.size()-1
	while high-low>1:
		var mid := (low+high) >> 1
		if axis[mid]<=point: low=mid
		else: high=mid
	return low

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
		var axis:=river_x(z)
		var next_axis:=river_x(z+20)
		var width:=42.*(1.-regional_weight(Vector2(axis,z)))
		var next_width:=42.*(1.-regional_weight(Vector2(next_axis,z+20)))
		if width==0. and next_width==0.: continue
		var points=[Vector3(axis-width,-1.5,z),Vector3(axis+width,-1.5,z),
			Vector3(next_axis-next_width,-1.5,z+20),Vector3(next_axis+next_width,-1.5,z+20)]
		for j in [0,1,2,1,3,2]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(points[j])
	var water=MeshInstance3D.new()
	water.mesh=tool.commit()
	water_material.shader=preload("res://atlas/district_water.gdshader")
	water_material.set_shader_parameter("river_phase",phase)
	water_material.set_shader_parameter("water_sky",preload("res://atlas/surfaces/day_sky.hdr"))
	water.material_override=water_material
	add_child(water)

func woodland(seed_value:int,town_name:String="")->void:
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value
	var groves:Dictionary={}
	for i in 24000:
		var x=rng.randf_range(-2700,2700)
		var z=rng.randf_range(-2700,2700)
		var r=Vector2(x,z).length()
		if city_bounds.has_area() and city_bounds.grow(8.).has_point(Vector2(x,z)): continue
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
	woodland_leaf.shader=preload("res://atlas/local_leaves.gdshader")
	woodland_leaf.set_shader_parameter("sprigs",preload("res://atlas/foliage_sprigs.png"))
	woodland_leaf.set_shader_parameter("broadleaf",preload("res://atlas/oak_bough.png"))
	woodland_leaf.set_shader_parameter("needles",preload("res://atlas/surfaces/spruce_bough.png"))
	var needles:ShaderMaterial=woodland_leaf.duplicate()
	needles.set_shader_parameter("season_tint",Color("#63865d"))
	var bark:=ShaderMaterial.new()
	bark.shader=preload("res://atlas/local_bark.gdshader")
	bark.set_shader_parameter("bark_map",preload("res://luoyang/bark_willow_Diffuse.jpg"))
	var evergreen:ShaderMaterial=woodland_leaf.duplicate()
	evergreen.set_shader_parameter("season_tint",Color("#386d50"))
	woodland_materials=[woodland_leaf,needles,bark,evergreen]
	var trunk:Mesh=botany.new().distant_trunk()
	var evergreen_meshes := {}
	for cell in groves:
		scatter_stand(leafy_stands if cell.y==0 else self,groves[cell],trunk,bark)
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

func set_woodland_season(season:int,weather:Dictionary={})->void:
	leafy_stands.visible=season!=3
	winter_stands.visible=season==3
	ground_material.set_shader_parameter("dormancy",preload("res://atlas/seasonal_climate.gd").GRASS_DORMANCY[season])
	var tints=[Color("#6e8c4e"),Color("#557346"),Color("#b4904c"),Color.WHITE]
	woodland_leaf.set_shader_parameter("season_tint",tints[clampi(season,0,3)])
	for mat in woodland_materials:
		mat.set_shader_parameter("plant_wind",weather.get("wind",Vector2.ZERO))
		mat.set_shader_parameter("damp",weather.get("wetness",0.))
		mat.set_shader_parameter("snow",weather.get("snow",0.))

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


