extends RefCounted

# The scenario uses 360-day years beginning at 立春. Its sky is an
# approximation in local horizontal coordinates (east +X, north -Z).
const TERM_DAYS := 15
const TERM_HOURS := TERM_DAYS * 24
const YEAR_HOURS := 24 * TERM_HOURS
const LUNATION := 29.53059
const TERMS := [
	"立春","雨水","惊蛰","春分","清明","谷雨",
	"立夏","小满","芒种","夏至","小暑","大暑",
	"立秋","处暑","白露","秋分","寒露","霜降",
	"立冬","小雪","大雪","冬至","小寒","大寒"
]
const PHASES := ["朔月","蛾眉月","上弦月","盈凸月","望月","亏凸月","下弦月","残月"]
const GRASS := [
	"#929773","#94a36e","#87a76b","#7ba65f","#72a063","#65985c",
	"#5b9157","#538c50","#4a864c","#467e49","#527c46","#678449",
	"#78904f","#8f9653","#9f9957","#aa9251","#b09764","#ac9a77",
	"#a2947a","#a7a08d","#abae9e","#b6bcad","#b7bcaf","#a7b19e"
]

static func term_at(hours:float) -> int:
	return posmod(floori(hours / TERM_HOURS), TERMS.size())

static func phase_at(hours:float) -> float:
	# Start a few nights before full moon so the opening night has moonlight.
	return fposmod(hours / 24.0 + 11.0, LUNATION) / LUNATION

static func summary(hours:float) -> String:
	var day := posmod(floori(hours / 24.0), TERM_DAYS) + 1
	var phase := posmod(roundi(phase_at(hours) * 8.0), 8)
	return "%s第%d日 · %s" % [TERMS[term_at(hours)], day, PHASES[phase]]

static func menu(select_term:Callable, next_season:Callable) -> MenuButton:
	var button := MenuButton.new()
	button.text = "节气"
	button.tooltip_text = "选择节气，查看物候与天象"
	var popup := button.get_popup()
	for period in 4:
		var group := PopupMenu.new()
		for offset in 6:
			var index := period * 6 + offset
			group.add_item(TERMS[index],index)
		group.id_pressed.connect(select_term)
		popup.add_submenu_node_item(["春","夏","秋","冬"][period],group)
	popup.add_separator()
	popup.add_item("下一季",30)
	popup.id_pressed.connect(func(id:int):
		if id == 30: next_season.call())
	return button

static func equatorial(longitude:float,latitude:float) -> Vector2:
	var tilt := deg_to_rad(23.44)
	var x := cos(latitude) * cos(longitude)
	var y := cos(latitude) * sin(longitude) * cos(tilt) - sin(latitude) * sin(tilt)
	var z := cos(latitude) * sin(longitude) * sin(tilt) + sin(latitude) * cos(tilt)
	return Vector2(atan2(y,x),asin(clampf(z,-1.0,1.0)))

static func horizontal(coords:Vector2,sidereal:float,latitude:float) -> Vector3:
	var angle := sidereal - coords.x
	var along_meridian := cos(coords.y) * cos(angle)
	return Vector3(-cos(coords.y)*sin(angle),
		sin(latitude)*sin(coords.y) + cos(latitude)*along_meridian,
		sin(latitude)*along_meridian - cos(latitude)*sin(coords.y))

static func sample(hours:float,lat_deg:float,lon_deg:float) -> Dictionary:
	var latitude := deg_to_rad(lat_deg)
	var solar_longitude := fposmod(hours,YEAR_HOURS) * TAU / YEAR_HOURS + deg_to_rad(315.0)
	var solar_coords := equatorial(solar_longitude,0.0)
	var hour_angle := (fposmod(hours,24.0) - 12.0) * TAU / 24.0 + deg_to_rad(lon_deg - preload("res://atlas/map_geography.gd").CLOCK_LONGITUDE)
	var sidereal := fposmod(hour_angle + solar_coords.x,TAU)
	var solar := horizontal(solar_coords,sidereal,latitude)
	var lunar_longitude := solar_longitude + phase_at(hours)*TAU
	var lunar_latitude := deg_to_rad(5.15)*sin(TAU*hours/(27.2122*24.0))
	var lunar := horizontal(equatorial(lunar_longitude,lunar_latitude),sidereal,latitude)
	var lunar_pole := horizontal(Vector2(-PI/2.0,deg_to_rad(66.56)),sidereal,latitude)
	return {"sun_dir":solar,"moon_dir":lunar,"moon_pole":lunar_pole,"sidereal":sidereal,"latitude":latitude,
		"daylight":smoothstep(-0.11,0.16,solar.y),"term_index":term_at(hours)}

# Look ahead without ticking the simulation. The westward sun distinguishes
# the descending twilight band from the same height at dawn.
static func hours_until_dusk(hours:float, lat_deg:float, lon_deg:float) -> float:
	for quarter in range(97):
		var delay := quarter * 0.25
		var sun: Vector3 = sample(hours + delay, lat_deg, lon_deg).sun_dir
		if sun.x < 0.0 and sun.y > -0.12 and sun.y < 0.02:
			return delay
	return -1.0

static func install_sky(environment:Environment, ground_view:bool=false) -> void:
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://atlas/district_sky.gdshader")
	surface.set_shader_parameter("panorama",preload("res://atlas/surfaces/day_sky.hdr"))
	surface.set_shader_parameter("moon_albedo",preload("res://atlas/surfaces/moon_lroc.jpg"))
	surface.set_shader_parameter("catalog_stars",preload("res://atlas/surfaces/hyg_stars.png"))
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	# Only the background and aerial fog sample this sky. Updating a small
	# radiance map incrementally avoids a 256-pixel reflection bake every frame.
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.sky_material = surface
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.fog_aerial_perspective = .64
	if ground_view and RenderingServer.get_current_rendering_method()=="forward_plus":
		environment.tonemap_mode = Environment.TONE_MAPPER_ACES
		environment.tonemap_exposure = 1.12
		environment.tonemap_white = 5.0
		environment.ssao_enabled = true
		environment.ssao_radius = .80
		environment.ssao_intensity = 1.45
		environment.ssao_detail = .65
		environment.ssao_light_affect = .13
		install_cinematic_ground(environment)
		sky.radiance_size = Sky.RADIANCE_SIZE_64

static func install_cinematic_ground(environment:Environment) -> void:
	# Forward+ only. Keep the haze close to the walker so distant maps stay readable.
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.ssil_enabled = true
	environment.ssil_radius = 5.2
	environment.ssil_intensity = 1.22
	environment.ssil_sharpness = .98
	environment.ssil_normal_rejection = 1.0
	environment.ssr_enabled = true
	environment.ssr_max_steps = 64
	environment.ssr_fade_in = .12
	environment.ssr_fade_out = 3.4
	environment.ssr_depth_tolerance = .22
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = .0035
	environment.volumetric_fog_albedo = Color("#c5d0d4")
	environment.volumetric_fog_length = 96.0
	environment.volumetric_fog_anisotropy = .58
	environment.volumetric_fog_gi_inject = .48
	environment.volumetric_fog_ambient_inject = .42
	environment.volumetric_fog_sky_affect = .18
	environment.volumetric_fog_temporal_reprojection_enabled = true
	environment.glow_enabled = true
	environment.glow_intensity = .38
	environment.glow_bloom = .06
	environment.glow_hdr_threshold = .94
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.07
	environment.adjustment_saturation = 1.03

static func set_sky_position(environment:Environment,height:float,frame:Basis=Basis.IDENTITY)->void:
	var surface:=environment.sky.sky_material as ShaderMaterial
	surface.set_shader_parameter("observer_frame",frame.transposed())
	surface.set_shader_parameter("thin_air",smoothstep(3500.,115000.,height))

static func show_sky(environment:Environment,sky:Dictionary,cloud:float,flash:float=0.,bolt_azimuth:float=0.)->void:
	var surface := environment.sky.sky_material as ShaderMaterial
	for parameter in ["sun_dir","moon_dir","moon_pole","sidereal","latitude"]:
		surface.set_shader_parameter(parameter,sky[parameter])
	surface.set_shader_parameter("overcast",cloud)
	surface.set_shader_parameter("storm_flash",flash)
	surface.set_shader_parameter("bolt_azimuth",bolt_azimuth)

# The upper sky still scatters light after direct sun leaves the ground.
# Use local solar altitude across the campaign, including dawn and polar days.
static func twilight_fill(elevation_y:float,cloud:float)->float:
	var twilight:=smoothstep(-.258,-.057,elevation_y)*(1.-smoothstep(-.057,.205,elevation_y))
	return twilight*lerpf(.196,.128,clampf(cloud,0.,1.))

static func illuminate(environment:Environment,light:DirectionalLight3D,sky:Dictionary,cloud:float,flash:float=0.,bolt_azimuth:float=0.) -> void:
	show_sky(environment,sky,cloud,flash,bolt_azimuth)
	var solar:Vector3 = sky.sun_dir
	var lunar:Vector3 = sky.moon_dir
	var daylight:float = sky.daylight
	var moonlight := maxf(0.0,lunar.y) * (1.0 - solar.dot(lunar)) * 0.5
	var sunlight := smoothstep(-0.015,0.22,solar.y)
	var direction := solar if solar.y > -0.012 else lunar
	var up := Vector3.UP if absf(direction.y) < 0.999 else Vector3.FORWARD
	light.basis = Basis.looking_at(-direction,up)
	light.light_energy = lerpf(0.11 * moonlight,sunlight * (1.22 - cloud * 0.62),daylight)
	var warm := Color("#ffb070").lerp(Color("#fff6e8"),smoothstep(0.04,0.52,solar.y))
	light.light_color = Color("#a7bcdf").lerp(warm,daylight)
	var skylight := Color("#c3d3e6").lerp(Color("#d2d9dc"),cloud)
	var fill:=twilight_fill(solar.y,cloud)
	environment.ambient_light_color = Color("#a0b3d2").lerp(skylight,daylight).lerp(Color("#d2cde1"),fill*2.35)
	environment.ambient_light_energy = lerpf(0.23 + moonlight * 0.07,0.40 + cloud*.16,daylight)+fill+flash
	var dusk := 1.0 - smoothstep(0.0,0.22,absf(solar.y))
	environment.fog_light_color = Color("#364761").lerp(Color("#95a9b7"),daylight).lerp(Color("#c48a6a"),dusk*.48)
	environment.fog_sun_scatter = (.06 + .22*dusk)*daylight*(1.-cloud)
	if environment.volumetric_fog_enabled:
		# Night fog must stay lighter than the sky fill, otherwise lamp light disappears in covered streets.
		environment.volumetric_fog_albedo = environment.fog_light_color.lightened(lerpf(.34,.08,daylight))
		environment.glow_intensity = lerpf(.52,.30,daylight)+flash*.12

static func present_air(environment:Environment,weather:Dictionary,daylight:float,near_ground:bool,altitude:float=0.) -> void:
	if not environment.volumetric_fog_enabled and not environment.ssil_enabled:
		return
	var fog := float(weather.get("fog",0.0))
	var precip := float(weather.get("precip",0.0))
	var cloud := float(weather.get("cloud",0.0))
	var height_fade := 1.0-smoothstep(16.0,92.0,altitude)
	if not near_ground:
		height_fade *= .28
	environment.volumetric_fog_density = lerpf(.0024,.018,clampf(fog*.82+precip*.40+cloud*.07,0.0,1.0))*height_fade
	environment.volumetric_fog_length = lerpf(70.0,112.0,1.0-fog)
	environment.volumetric_fog_sky_affect = lerpf(.12,.30,fog)
	environment.volumetric_fog_anisotropy = lerpf(.64,.30,clampf(fog*.7+precip*.4+cloud*.25,0.0,1.0))
	environment.ssr_enabled = near_ground and altitude<42.0
	environment.ssil_enabled = near_ground or altitude<70.0
	if environment.adjustment_enabled:
		environment.adjustment_saturation = 1.03-cloud*.09
		environment.adjustment_contrast = 1.07+(.03 if daylight<.35 else 0.0)
