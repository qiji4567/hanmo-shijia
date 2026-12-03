extends Node3D

const Weather = preload("res://atlas/world_weather.gd")
const CLOUD_SHADER = preload("res://atlas/flight_weather.gdshader")
const CLOUD_NOISE = preload("res://atlas/flight_cloud_noise.tres")
const PRECIPITATION_SHADER = preload("res://atlas/flight_precipitation.gdshader")

var clouds := MeshInstance3D.new()
var drops := MultiMeshInstance3D.new()
var cloud_material := ShaderMaterial.new()
var drop_material := ShaderMaterial.new()
var layer_base := 0.
var layer_top := 0.
var rain_ceiling := 0.
var cloud_cover := 0.
var precipitation_rate := 0.
var precipitation_kind := 0
var drift := Vector2.ZERO
var initialized := false

func _ready()->void:
	var screen := QuadMesh.new()
	screen.size=Vector2(2.,2.)
	clouds.mesh=screen
	clouds.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.extra_cull_margin=2400.
	cloud_material.shader=CLOUD_SHADER
	cloud_material.render_priority=2
	cloud_material.set_shader_parameter("noise_map",CLOUD_NOISE)
	clouds.material_override=cloud_material
	clouds.hide()
	add_child(clouds)

	var lattice:=MultiMesh.new()
	lattice.transform_format=MultiMesh.TRANSFORM_3D
	lattice.mesh=QuadMesh.new()
	lattice.instance_count=9*9*9
	for index in lattice.instance_count:
		lattice.set_instance_transform(index,Transform3D.IDENTITY)
	lattice.custom_aabb=AABB(Vector3.ONE*-22.,Vector3.ONE*44.)
	drops.multimesh=lattice
	drops.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drop_material.shader=PRECIPITATION_SHADER
	drop_material.render_priority=3
	drops.material_override=drop_material
	drops.hide()
	add_child(drops)

func set_column(dt:float,local:Dictionary,terrain_level:float)->void:
	precipitation_kind=Weather.precipitation_kind(local)
	var wet:float=local.get("precip",0.) if precipitation_kind in [2,4] else 0.
	var cover:float=maxf(local.get("cloud",0.),smoothstep(.035,.7,wet)*.91)
	var moisture:float=maxf(float(local.get("humidity",0.))*.85,smoothstep(.06,.9,wet)*.96)
	var floor_height:=terrain_level+lerpf(2200.,520.,moisture)
	var thickness:=lerpf(440.,1720.,cover)+1680.*smoothstep(.12,.92,wet)
	var weight:=1. if not initialized or dt<=0. else 1.-exp(-2.6*dt)
	initialized=true
	cloud_cover=lerpf(cloud_cover,cover,weight)
	precipitation_rate=lerpf(precipitation_rate,wet,weight)
	layer_base=lerpf(layer_base,floor_height,weight)
	layer_top=lerpf(layer_top,floor_height+thickness,weight)
	rain_ceiling=lerpf(rain_ceiling,floor_height+thickness*.30,weight)

func present(dt:float,camera:Camera3D,altitude:float,origin:Vector2,tangent:Vector2,heavens:Dictionary,wind:Vector2,flash:float)->void:
	drift+=wind*maxf(dt,0.)
	clouds.visible=cloud_cover>.085
	if clouds.visible:
		clouds.global_position=camera.global_position-camera.global_basis.z*maxf(camera.near+2.,8.)
		cloud_material.set_shader_parameter("layer_base",layer_base)
		cloud_material.set_shader_parameter("layer_top",layer_top)
		cloud_material.set_shader_parameter("cloud_cover",cloud_cover)
		cloud_material.set_shader_parameter("precipitation",precipitation_rate)
		cloud_material.set_shader_parameter("sun_direction",heavens.sun_dir)
		cloud_material.set_shader_parameter("moon_direction",heavens.moon_dir)
		cloud_material.set_shader_parameter("lightning",flash)
		cloud_material.set_shader_parameter("weather_origin",origin)
		cloud_material.set_shader_parameter("weather_drift",drift)
		cloud_material.set_shader_parameter("tangent_origin",tangent)
	var eye:=camera.global_position
	var near_layer:=smoothstep(58.,161.,altitude)
	drops.visible=precipitation_rate>.035 and near_layer>.005 and eye.y<rain_ceiling+18.
	if drops.visible:
		drops.global_position=eye
		drop_material.set_shader_parameter("intensity",precipitation_rate)
		drop_material.set_shader_parameter("visibility",near_layer)
		drop_material.set_shader_parameter("wind_mps",wind)
		drop_material.set_shader_parameter("snow",precipitation_kind==4)
		drop_material.set_shader_parameter("precipitation_ceiling",rain_ceiling)

func phase(eye_height:float)->String:
	if cloud_cover<=.085: return "下降"
	if eye_height>=layer_top: return "云上"
	if eye_height>=layer_base: return "穿云"
	if precipitation_rate>.035 and eye_height<rain_ceiling:
		return "降雪中" if precipitation_kind==4 else "穿过雨幕"
	return "云下"
