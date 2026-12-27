extends MeshInstance3D

# Geographic positions are expressed in atlas units. A global sinusoidal
# projection keeps longitudinal distances in metres at the local latitude.
const DEG_M := preload("res://atlas/map_geography.gd").METRES_PER_DEGREE
const Ring = preload("res://atlas/terrain_clip_ring.gd")
const WorldClimate = preload("res://atlas/world_weather.gd")
const MIN_TERRAIN_SPACING := .001953125
const SKYLINE_RANGE := 98304.0
const STREAM_MAP := Vector2((118.62 - 103.) * 2.8, (34. - 31.95) * 2.4)
const HYDRO = preload("res://atlas/coasts_and_rivers.png")
const COVER = preload("res://atlas/surface_color.jpg")
static var hydro_image: Image
static var cover_image: Image
var relief
var map_origin := Vector2.ZERO
var grid_offset := Vector2i.ZERO
var scale_m := Vector2.ONE
var projected_origin := Vector2.ZERO
var terrain_seed := 0
var noise := FastNoiseLite.new()
var ground := ShaderMaterial.new()
var rings := {}
var finest_step := 0.
var finest_morph := 0.
var stream_origin := Vector2.ZERO
var stream_level := 0.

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
	ground.shader = preload("res://atlas/country_ground.gdshader")
	ground.set_shader_parameter("biome",COVER)
	ground.set_shader_parameter("lake_sky",preload("res://atlas/surfaces/day_sky.hdr"))
	ground.set_shader_parameter("hydro",HYDRO)
	ground.set_shader_parameter("world_biome",preload("res://atlas/planet_summer.jpg"))
	ground.set_shader_parameter("land_height_map",preload("res://atlas/planet_relief.png"))
	ground.set_shader_parameter("river_names",preload("res://atlas/major_rivers.png"))
	ground.set_shader_parameter("grass_scan",preload("res://atlas/surfaces/aerial_grass_rock.jpg"))
	ground.set_shader_parameter("soil_scan",preload("res://atlas/surfaces/brown_mud_dry.jpg"))
	ground.set_shader_parameter("soil_height_scan",preload("res://atlas/surfaces/brown_mud_dry_height.jpg"))
	ground.set_shader_parameter("loam_scan",preload("res://atlas/surfaces/brown_mud.jpg"))
	ground.set_shader_parameter("water_sky",preload("res://atlas/surfaces/day_sky.hdr"))
	ground.set_shader_parameter("global_origin",projected_origin)
	# The repeating detail stays registered as the floating origin changes.
	ground.set_shader_parameter("detail_origin",Vector2(fposmod(projected_origin.x,65536.),fposmod(projected_origin.y,65536.)))
	configure_stream()
	reset_rings()

static func sample_image(image:Image, p:Vector2) -> Color:
	var size := image.get_size()-Vector2i.ONE
	var xy := ((p+Vector2(84,48))/Vector2(168,96)).clamp(Vector2.ZERO,Vector2.ONE)*Vector2(size)
	var lo := Vector2i(xy.floor()).min(size-Vector2i.ONE)
	var t := xy-Vector2(lo)
	var a := image.get_pixel(lo.x,lo.y).lerp(image.get_pixel(lo.x+1,lo.y),t.x)
	var b := image.get_pixel(lo.x,lo.y+1).lerp(image.get_pixel(lo.x+1,lo.y+1),t.x)
	return a.lerp(b,t.y)

func base_height(map:Vector2) -> float:
	return relief.signed_metres(map.x,map.y)

func hydro_at(map:Vector2,base:float) -> Color:
	var global := Color(smoothstep(-1.,1.,base),0.,0.,clampf(-base/190.,0.,1.))
	if absf(map.x)>84. or absf(map.y)>48.:
		return global
	var edge := maxf(smoothstep(82.4,84.,absf(map.x)),smoothstep(46.4,48.,absf(map.y)))
	return sample_image(hydro_image,map).lerp(global,edge)

static func water_amount(h:Color) -> float:
	return maxf(1.-h.r,maxf(h.b,smoothstep(.57,.91,h.g)))

func water_level(map:Vector2, base:float, h:Color) -> float:
	if h.r<.5: return 0.
	if h.b>.25:
		var k:int = relief.idx(map.x,map.y)
		if relief.hydro[k]==3: return maxf(0.,relief.heights[k]*620.-55.8)
	return maxf(0.,base-1.2)

func water_height_at(x:float,z:float) -> float:
	var point := Vector2(x,z)
	if stream_bank_distance(point) <= 0.:
		return stream_level
	var map := to_map(point)
	var base := base_height(map)
	return water_level(map,base,stream_hydro(hydro_at(map,base),stream_apron(point)))

func is_marine(x:float,z:float) -> bool:
	var point := Vector2(x,z)
	var map := to_map(point)
	return stream_hydro(hydro_at(map,base_height(map)),stream_apron(point)).r < .5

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

func configure_stream() -> void:
	stream_origin = from_map(STREAM_MAP) + Vector2(310.,0.)
	stream_level = maxf(.08, base_height(to_map(stream_origin)) - 2.8)
	ground.set_shader_parameter("stream_origin",stream_origin)

func stream_bank_distance(point:Vector2) -> float:
	var offset := point - stream_origin
	var reach := absf(offset.y)
	if reach >= 1770. or absf(offset.x) > 100.:
		return INF
	var axis := 14. * sin(offset.y / 158.) + 4. * sin(offset.y / 49.)
	var bank := 7. * (1. - smoothstep(1110.,1770.,reach))
	return absf(offset.x - axis) - bank

func stream_apron(point:Vector2) -> float:
	# The original regional river strokes represent several kilometres at this
	# latitude. Resolve a connected embanked shore around the playable town.
	var offset := point - stream_origin
	if offset.x < -1100. or offset.x > 3500. or absf(offset.y) > 2300.:
		return 0.
	var spine := clampf(offset.x,-260.,2620.)
	var bend := clampf((offset.x-480.)*.62,0.,1350.)
	var width := lerpf(1550.,780.,smoothstep(350.,2620.,offset.x))
	var shore := Vector2((offset.x-spine)/680.,(offset.y-bend)/width).length()
	return 1. - smoothstep(.73,1.16,shore)

static func stream_hydro(waters:Color,apron:float) -> Color:
	return waters.lerp(Color(1.,0.,0.,0.),apron)

func terrain_coordinates(local:Vector2,_map:Vector2)->Vector2:
	return projected_origin+local

func surface_height(p:Vector2,map:Vector2,base:float,h:Color,n:float,dry:float,wp:Vector2) -> float:
	var e := smoothstep(180.,2400.,base)
	var hill := noise.get_noise_2d(wp.x*.14,wp.y*.14)
	var crest_field := noise.get_noise_2d((wp.x+wp.y*.41)*.08,(wp.y-wp.x*.32)*.16)
	var crest := pow(1.-absf(crest_field),3.)-.49
	var detail := noise.get_noise_2d(wp.x*5.4,wp.y*5.4)
	var dune_warp := sin(wp.y*.0062) + 1.8*sin((wp.x-wp.y)*.0023)
	var dune := pow(.5+.5*sin(wp.x*.038+wp.y*.016+dune_warp),3.)
	var dune_field := smoothstep(-.12,.39,noise.get_noise_2d(wp.x*.33,wp.y*.33))
	# Keep the scalar sums in double precision for millimetre clods far from
	# the geographic origin. A world-space Vector2 would round away the grain.
	var fine_x := p.x+projected_origin.x
	var fine_z := p.y+projected_origin.y
	var grains := sin(fine_x*164.+sin(fine_z*86.))*sin(fine_z*186.+sin(fine_x*59.))
	var clods := sin(fine_x*43.+fine_z*27.)*sin(fine_z*31.-fine_x*19.)
	var dry_height := maxf(0.,base) + (7.+e*54.)*n + (.28+e*4.)*detail
	dry_height += (13.+e*83.)*hill + crest*(8.+e*300.) + dune*dune_field*dry*16.
	var apron := stream_apron(p)
	var water := smoothstep(.12,.49,water_amount(stream_hydro(h,apron)))
	var surface := lerpf(dry_height,water_level(map,base,h),water)
	if apron > .45:
		surface = lerpf(surface,maxf(surface,stream_level+.48),smoothstep(.45,.88,apron))
	surface += (grains*.0015 + clods*.0045*(1.-dry*.77)) * (1.-water)
	var bank := stream_bank_distance(p)
	if bank < 18.:
		var end_fade := 1. - smoothstep(1640.,1770.,absf(p.y-stream_origin.y))
		var bank_weight := (1. - smoothstep(-.5,18.,bank)) * end_fade
		surface = lerpf(surface,stream_level,bank_weight)
	return surface

func height_at(x:float,z:float) -> float:
	var p := Vector2(x,z)
	var map := to_map(p)
	var base := base_height(map)
	var h := hydro_at(map,base)
	var wp := terrain_coordinates(p,map)
	var n := noise.get_noise_2d(wp.x,wp.y)
	return surface_height(p,map,base,h,n,cover_at(map,base,n,h).g,wp)

# Cover bands are continuous for lighting. Object placement uses thresholds
# of these same bands, so highland, scrub and woods carry across tile edges.
func cover_at(map:Vector2,base:float,n:float,h:=Color(0.,0.,0.,-1.)) -> Color:
	var lon_lat := Vector2(103.+map.x/2.8,34.-map.y/2.4)
	var c := WorldClimate.surface_color(lon_lat) if absf(map.x)>84. or absf(map.y)>48. else sample_image(cover_image,map)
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
	var steppe := steppe_from(lon_lat,arid,high)
	return Color(wooded*(1.-arid)*(1.-high)*(1.-steppe*.81),arid,high,water_amount(h if h.a>=0. else hydro_at(map,base)))

static func steppe_from(lonlat:Vector2,arid:float,high:float) -> float:
	var belt := smoothstep(38.,43.,lonlat.y)*smoothstep(98.,108.,lonlat.x)*(1.-smoothstep(120.,125.,lonlat.x))
	return belt*(1.-smoothstep(.36,.64,arid))*(1.-high)

func habitat_at(x:float,z:float) -> String:
	var point := Vector2(x,z)
	var bank := stream_bank_distance(point)
	if bank <= 0.: return "water"
	if bank < 5.: return "shore"
	var map := to_map(point)
	var base := base_height(map)
	var h := stream_hydro(hydro_at(map,base),stream_apron(point))
	var water := water_amount(h)
	if water>=.50: return "water"
	if water>.10 or h.g>.36: return "shore"
	var wp := terrain_coordinates(point,map)
	var cover := cover_at(map,base,noise.get_noise_2d(wp.x,wp.y),h)
	if cover.b>.55: return "highland"
	if cover.g>.52: return "arid"
	if steppe_from(Vector2(103.+map.x/2.8,34.-map.y/2.4),cover.g,cover.b)>.48: return "steppe"
	if cover.r>.56: return "woodland"
	return "plain"

static func curve_drop(point:Vector2,center:Vector2)->float:
	var half_sine:=sin(point.distance_to(center)/12742017.6)
	return 12742017.6*half_sine*half_sine

func refresh(center:Vector2,view_radius:float) -> void:
	ground.set_shader_parameter("tangent_origin",center)
	# The finest ring resolves the camera, while the surrounding rings keep
	# independent, shared boundaries up to the horizon. Their spacing changes
	# only in powers of two, and the finest geometry morphs into its parent.
	var requested := maxf(MIN_TERRAIN_SPACING,view_radius / 20.)
	finest_step = pow(2.,floorf(log(requested) / log(2.) + .0000001))
	finest_morph = smoothstep(1.32,2.,requested / finest_step)
	ground.set_shader_parameter("finest_terrain_step",finest_step)
	ground.set_shader_parameter("terrain_morph",finest_morph)
	var horizon := maxf(SKYLINE_RANGE,view_radius * 6.8)
	var step := finest_step
	var previous_focus := Vector2.ZERO
	while true:
		var focus := center.snapped(Vector2.ONE * Ring.RECENTER_STEPS * step)
		var hole := Rect2i()
		if step > finest_step:
			var offset := Vector2i(((previous_focus - focus) / step).round())
			@warning_ignore("integer_division")
			var quarter := Ring.HALF / 2
			hole = Rect2i(Vector2i.ONE * quarter + offset,Vector2i.ONE * Ring.HALF)
		var ring = rings.get(step)
		if ring == null:
			ring = Ring.new()
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring.material_override = ground
			add_child(ring)
			rings[step] = ring
		ring.rebuild(self,step,focus,hole)
		ring.visible = true
		previous_focus = focus
		if (Ring.HALF-Ring.RECENTER_STEPS*.5) * step >= horizon:
			break
		step *= 2.
	for level in rings:
		if level < finest_step or level > step:
			rings[level].visible = false

func drawn_height_at(x:float,z:float) -> float:
	var point := Vector2(x,z)
	var step := finest_step
	while rings.has(step) and rings[step].visible:
		var ring = rings[step]
		if ring.contains(point):
			return ring.height_at(point,finest_morph if step == finest_step else 0.)
		step *= 2.
	return height_at(x,z)

func reset_rings() -> void:
	for ring in rings.values():
		ring.hide()
		ring.queue_free()
	rings.clear()
	finest_step = 0.

func set_conditions(season:int,weather:Dictionary) -> void:
	ground.set_shader_parameter("lake_wind",weather.get("wind",Vector2.ZERO))
	ground.set_shader_parameter("season",weather.get("foliage_season",season))
	ground.set_shader_parameter("wet",float(weather.get("wetness",0.)))
	var snow := float(weather.get("snow",0.))
	ground.set_shader_parameter("snow",snow)
	if snow > .001:
		var origin = ground.get_shader_parameter("tangent_origin")
		if origin is Vector2:
			var air_freezing_height := drawn_height_at(origin.x,origin.y)+float(weather.get("temp",0.))/.0065
			ground.set_shader_parameter("weather_snowline",air_freezing_height)
	ground.set_shader_parameter("water_sun",weather.get("sun_dir",Vector3(.3,.7,.3).normalized()))
	ground.set_shader_parameter("water_moon",weather.get("moon_dir",Vector3.DOWN))
	ground.set_shader_parameter("water_wind",weather.get("surface_wind",weather.get("wind",Vector2(2.,1.))))
	ground.set_shader_parameter("water_cloud",float(weather.get("cloud",.2)))
	ground.set_shader_parameter("water_rain",float(weather.get("precip",0.)))
	ground.set_shader_parameter("rain_rate",weather.get("precip",0.) if weather.get("kind",0)==2 else 0.)
