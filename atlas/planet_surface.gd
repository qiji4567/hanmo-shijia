extends Node3D
## The sphere has a mean radius of one world unit. Longitude is east-positive.
## July 2004 surface: NASA Earth Observatory, Reto Stöckli (Blue Marble Next Generation).
## Cloud composite: NASA/GSFC MODIS, Reto Stöckli; image processing by Robert Simmon.
## https://science.nasa.gov/earth/earth-observatory/blue-marble-next-generation/
## https://science.nasa.gov/earth/earth-observatory/the-blue-marble-true-color-global-imagery-at-1km-resolution/
## Relief uses the project's ETOPO 20' grid, shifted to a -180° seam and
## north-up row order. Each byte represents round((metres + 11000) * 255 / 20000).

const LAND_SHADER = preload("res://atlas/planet_ground.gdshader")
const CLOUD_SHADER = preload("res://atlas/planet_clouds.gdshader")
const AIR_SHADER = preload("res://atlas/planet_air.gdshader")
const SPACE_SHADER = preload("res://atlas/planet_space.gdshader")
const SURFACE_MAP = preload("res://atlas/planet_summer.jpg")
const CLOUD_MAP = preload("res://atlas/planet_clouds.jpg")
const RELIEF_MAP = preload("res://atlas/planet_relief.png")

static var _sphere: SphereMesh
var _sun := unit(Vector2(62.0, 32.0))
var _moon := -_sun
var _lunar_phase := 1.0
var _ground: ShaderMaterial
var _clouds: ShaderMaterial
var _air: ShaderMaterial
var _cloud_offset := 0.0

static func unit(lonlat: Vector2) -> Vector3:
	var longitude := deg_to_rad(lonlat.x)
	var latitude := deg_to_rad(lonlat.y)
	return Vector3(sin(longitude) * cos(latitude), sin(latitude), cos(longitude) * cos(latitude))

static func space_environment() -> Environment:
	var space := Environment.new()
	var backdrop := Sky.new()
	var stars := ShaderMaterial.new()
	stars.shader = SPACE_SHADER
	backdrop.sky_material = stars
	backdrop.radiance_size = Sky.RADIANCE_SIZE_32
	space.background_mode = Environment.BG_SKY
	space.sky = backdrop
	space.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	space.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	return space

func _ready() -> void:
	_ground = _shell("地表与海洋", 1.0, LAND_SHADER)
	_ground.set_shader_parameter("surface_map", SURFACE_MAP)
	_ground.set_shader_parameter("relief_map", RELIEF_MAP)
	_ground.set_shader_parameter("cloud_map", CLOUD_MAP)
	_clouds = _shell("对流层云系", 1.0017, CLOUD_SHADER)
	_clouds.set_shader_parameter("cloud_map", CLOUD_MAP)
	_air = _shell("大气散射", 1.012, AIR_SHADER)
	_air.render_priority = -2
	_apply_sun()
	_apply_moon()

func set_sun_direction(direction: Vector3) -> void:
	if direction.is_zero_approx():
		return
	var normalized := direction.normalized()
	if _sun.is_equal_approx(normalized):
		return
	_sun = normalized
	_apply_sun()

func _apply_sun() -> void:
	for material: ShaderMaterial in [_ground, _clouds, _air]:
		if material:
			material.set_shader_parameter("sun_direction", _sun)

func set_moonlight(direction:Vector3, illuminated_fraction:float) -> void:
	if direction.is_zero_approx(): return
	_moon = direction.normalized()
	_lunar_phase = clampf(illuminated_fraction,0.,1.)
	_apply_moon()

func _apply_moon() -> void:
	for material:ShaderMaterial in [_ground,_clouds]:
		if material:
			material.set_shader_parameter("moon_direction",_moon)
			material.set_shader_parameter("moon_phase",_lunar_phase)

func set_weather_texture(texture:Texture2D) -> void:
	_clouds.set_shader_parameter("weather_map",texture)

func set_weather_visible(enabled:bool) -> void:
	_clouds.set_shader_parameter("weather_visible",enabled)

func _shell(label: String, radius: float, shader: Shader) -> ShaderMaterial:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 1.
		_sphere.height = 2.
		_sphere.radial_segments = 256
		_sphere.rings = 127
	var material := ShaderMaterial.new()
	material.shader = shader
	var surface := MeshInstance3D.new()
	surface.name = label
	surface.mesh = _sphere
	surface.scale = Vector3.ONE*radius
	surface.material_override = material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	return material

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_cloud_offset = fposmod(_cloud_offset + delta * 0.000006, 1.0)
	_clouds.set_shader_parameter("cloud_offset", _cloud_offset)
	_ground.set_shader_parameter("cloud_offset", _cloud_offset)
