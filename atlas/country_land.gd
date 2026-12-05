extends MeshInstance3D

# Geographic positions are expressed in atlas units. A global sinusoidal
# projection keeps longitudinal distances in metres at the local latitude.
const DEG_M := preload("res://atlas/map_geography.gd").METRES_PER_DEGREE
const GRID := 72
const HYDRO = preload("res://atlas/coasts_and_rivers.png")
const COVER = preload("res://atlas/surface_color.jpg")
static var hydro_image: Image
static var cover_image: Image
static var triangles := PackedInt32Array()
var relief
var map_origin := Vector2.ZERO
var grid_offset := Vector2i.ZERO
var scale_m := Vector2.ONE
var projected_origin := Vector2.ZERO
var terrain_seed := 0
var noise := FastNoiseLite.new()
var ground := ShaderMaterial.new()
var grid_center := Vector2.INF
var grid_span := -1.

static func project(p:Vector2) -> Vector2:
	var latitude := 34. - p.y/2.4
	return Vector2(p.x*(DEG_M/2.8)*cos(deg_to_rad(latitude)),p.y*(DEG_M/2.4))

func from_map(p:Vector2) -> Vector2:
	return project(p)-projected_origin

func to_map(p:Vector2) -> Vector2:
	return unproject(projected_origin+p)

static func unproject(p:Vector2) -> Vector2:
	var northing := p.y/(DEG_M/2.4)
	var parallel := maxf(.01,cos(deg_to_rad(34.-northing/2.4)))
	return Vector2(p.x/((DEG_M/2.8)*parallel),northing)

func seed_for_cell(cell:Vector2i) -> int:
	var key := cell+grid_offset
	return hash(Vector3i(key.x,terrain_seed,key.y))

func setup(source, location:Vector2, seed_value:int) -> void:
	relief = source
	terrain_seed = seed_value
	grid_offset = Vector2i((project(location)/512.).round())
	projected_origin = Vector2(grid_offset)*512.
	map_origin = to_map(Vector2.ZERO)
	scale_m = Vector2(DEG_M*cos(deg_to_rad(34.-map_origin.y/2.4))/2.8,DEG_M/2.4)
	noise.seed = seed_value
	noise.frequency = .00085
	noise.fractal_octaves = 3
	if not hydro_image: hydro_image = HYDRO.get_image()
	if not cover_image: cover_image = COVER.get_image()
	if triangles.is_empty():
		for z in GRID:
			for x in GRID:
				var k := z*(GRID+1)+x
				triangles.append_array(PackedInt32Array([k,k+1,k+GRID+1,k+1,k+GRID+2,k+GRID+1]))
	ground.shader = preload("res://atlas/country_ground.gdshader")
	ground.set_shader_parameter("biome",COVER)
	ground.set_shader_parameter("hydro",HYDRO)
	ground.set_shader_parameter("river_names",preload("res://atlas/major_rivers.png"))
	ground.set_shader_parameter("world_biome",preload("res://atlas/world_surface.jpg"))
	ground.set_shader_parameter("grass_scan",preload("res://atlas/surfaces/aerial_grass_rock.jpg"))
	ground.set_shader_parameter("soil_scan",preload("res://atlas/surfaces/brown_mud_dry.jpg"))
	ground.set_shader_parameter("loam_scan",preload("res://atlas/surfaces/brown_mud.jpg"))
	ground.set_shader_parameter("global_origin",projected_origin)
	# The repeating detail stays registered as the floating origin changes.
	ground.set_shader_parameter("detail_origin",Vector2(fposmod(projected_origin.x,65536.),fposmod(projected_origin.y,65536.)))
	material_override = ground
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grid_span = -1.

static func sample_image(image:Image, p:Vector2) -> Color:
	var size := image.get_size()-Vector2i.ONE
	var xy := ((p+Vector2(84,48))/Vector2(168,96)).clamp(Vector2.ZERO,Vector2.ONE)*Vector2(size)
	var lo := Vector2i(xy.floor()).min(size-Vector2i.ONE)
	var t := xy-Vector2(lo)
	var a := image.get_pixel(lo.x,lo.y).lerp(image.get_pixel(lo.x+1,lo.y),t.x)
	var b := image.get_pixel(lo.x,lo.y+1).lerp(image.get_pixel(lo.x+1,lo.y+1),t.x)
	return a.lerp(b,t.y)

func base_height(map:Vector2) -> float:
	if absf(map.x)>84. or absf(map.y)>48.: return relief.world_metres(map.x,map.y)
	var uv := (map/.4+Vector2(210,120)).clamp(Vector2.ZERO,Vector2(420,240))
	var lo := Vector2i(uv.floor()).min(Vector2i(419,239))
	var frac := uv-Vector2(lo)
	var k := (lo.y*421+lo.x)*2
	var bytes:PackedByteArray = relief.source_heights
	return lerpf(lerpf(bytes.decode_s16(k),bytes.decode_s16(k+2),frac.x),
		lerpf(bytes.decode_s16(k+842),bytes.decode_s16(k+844),frac.x),frac.y)

func hydro_at(map:Vector2,base:float) -> Color:
	if absf(map.x)>84. or absf(map.y)>48.:
		return Color(smoothstep(-1.,1.,base),0.,0.,clampf(-base/190.,0.,1.))
	return sample_image(hydro_image,map)

static func water_amount(h:Color) -> float:
	return maxf(1.-h.r,maxf(h.b,smoothstep(.57,.91,h.g)))

func water_level(map:Vector2, base:float, h:Color) -> float:
	if h.r<.5: return 0.
	if h.b>.25:
		var k:int = relief.idx(map.x,map.y)
		if relief.hydro[k]==3: return maxf(0.,relief.heights[k]*620.-55.8)
	return maxf(0.,base-1.2)

func water_height_at(x:float,z:float) -> float:
	var map := to_map(Vector2(x,z))
	var base := base_height(map)
	return water_level(map,base,hydro_at(map,base))

func is_marine(x:float,z:float) -> bool:
	var map := to_map(Vector2(x,z))
	return hydro_at(map,base_height(map)).r < .5

func fish_species_at(x:float,z:float) -> String:
	var map := to_map(Vector2(x,z))
	var base := base_height(map)
	var hydro := hydro_at(map,base)
	if hydro.r < .5 or water_amount(hydro) < .5: return ""
	if preload("res://atlas/natural_world.gd").is_qinghai_lake(map,hydro):
		return "青海湖裸鲤"
	# Omit unmodelled high plateau fish assemblages from these lowland schools.
	if base >= 3000.: return ""
	return "鲤鱼"

func surface_height(p:Vector2,map:Vector2,base:float,h:Color,n:float) -> float:
	var e := smoothstep(180.,2400.,base)
	var wp := p+projected_origin
	var detail := noise.get_noise_2d(wp.x*5.4,wp.y*5.4)
	var dry_height := maxf(0.,base) + (3.1+e*24.)*n + (.28+e*4.)*detail
	return lerpf(dry_height,water_level(map,base,h),smoothstep(.12,.49,water_amount(h)))

func height_at(x:float,z:float) -> float:
	var p := Vector2(x,z)
	var map := to_map(p)
	var base := base_height(map)
	var h := hydro_at(map,base)
	var wp := p+projected_origin
	return surface_height(p,map,base,h,noise.get_noise_2d(wp.x,wp.y))

# Cover bands are continuous for lighting. Object placement uses thresholds
# of these same bands, so highland, scrub and woods carry across tile edges.
func cover_at(map:Vector2,base:float,n:float) -> Color:
	var c := sample_image(cover_image,map)
	var high := smoothstep(2100.,3800.,base+n*90.)
	# Low, warm-coloured inland basins support desert and steppe; the
	# surrounding snow peaks can be just as bright in the source imagery.
	var longitude := 103.+map.x/2.8
	var latitude := 34.-map.y/2.4
	var inland := (1.-smoothstep(102.,116.,longitude))*smoothstep(30.,38.,latitude)
	var basin := 1.-smoothstep(1900.,3500.,base)
	var sand := smoothstep(.012,.087,c.r-c.g)*smoothstep(.27,.60,c.r)
	var arid := clampf(sand*(.44+1.27*inland)*basin,0.,1.)
	var wooded := clampf(.37+n*.69+(c.g-c.r)*2.1 + smoothstep(220.,1450.,base)*.25,0.,1.)
	# The northern interior grades from bare basins into open grassland and
	# then into woodland. Keep the ecotone continuous across terrain tiles.
	var grass_belt := smoothstep(38.,43.,latitude) * smoothstep(98.,108.,longitude) * (1.-smoothstep(120.,125.,longitude))
	var steppe := grass_belt*(1.-smoothstep(.36,.64,arid))*(1.-high)
	return Color(wooded*(1.-arid)*(1.-high)*(1.-steppe*.81),arid,high,steppe)

func habitat_at(x:float,z:float) -> String:
	var map := to_map(Vector2(x,z))
	var base := base_height(map)
	var h := hydro_at(map,base)
	var water := water_amount(h)
	if water>=.50: return "water"
	if water>.10 or h.g>.36: return "shore"
	var wp := projected_origin+Vector2(x,z)
	var cover := cover_at(map,base,noise.get_noise_2d(wp.x,wp.y))
	if cover.b>.55: return "highland"
	if cover.g>.52: return "arid"
	if cover.a>.48: return "steppe"
	if cover.r>.56: return "woodland"
	return "plain"

func refresh(center:Vector2,view_radius:float) -> void:
	# Doubling levels prevent mesh rebuilds on every wheel notch. The central
	# two thirds resolve the camera's surroundings, the rim reaches the horizon.
	var span := pow(2.,ceilf(log(maxf(24.,view_radius))/log(2.)))
	var snap := maxf(8.,span*.22)
	var focus := center.snapped(Vector2.ONE*snap)
	if span==grid_span and focus==grid_center: return
	grid_span = span
	grid_center = focus
	var axis := PackedFloat32Array()
	for i in GRID+1:
		var f := i*2./GRID-1.
		var tail := maxf(0.,(absf(f)-.64)/.36)
		axis.append(f*span*2.8 + signf(f)*pow(tail,3.)*maxf(12000.,span*4.))
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	for z in axis:
		for x in axis:
			var p := focus + Vector2(x,z)
			var map := to_map(p)
			var wp := projected_origin+p
			var base := base_height(map)
			var n := noise.get_noise_2d(wp.x,wp.y)
			var h := hydro_at(map,base)
			var y := surface_height(p,map,base,h,n)
			verts.append(Vector3(p.x,y,p.y))
			uv.append((map+Vector2(84,48))/Vector2(168,96))
			colors.append(cover_at(map,base,n))
	for z in GRID+1:
		for x in GRID+1:
			var a := verts[z*(GRID+1)+maxi(0,x-1)]
			var b := verts[z*(GRID+1)+mini(GRID,x+1)]
			var c := verts[maxi(0,z-1)*(GRID+1)+x]
			var d := verts[mini(GRID,z+1)*(GRID+1)+x]
			normals.append((d-c).cross(b-a).normalized())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = triangles
	var next := ArrayMesh.new()
	next.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh = next

func set_conditions(season:int,weather:Dictionary) -> void:
	ground.set_shader_parameter("season",weather.get("foliage_season",season))
	ground.set_shader_parameter("wet",float(weather.get("wetness",0.)))
	ground.set_shader_parameter("rain_rate",weather.get("precip",0.) if weather.get("kind",0)==2 else 0.)
	ground.set_shader_parameter("snow",float(weather.get("snow",0.)))
