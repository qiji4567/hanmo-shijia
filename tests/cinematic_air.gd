extends SceneTree

const Almanac = preload("res://atlas/almanac.gd")
var failed := false

func check(ok:bool,message:String) -> void:
	if not ok:
		printerr(message)
		failed = true

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var ground := Environment.new()
	Almanac.install_sky(ground,true)
	check(ground.sky != null and ground.background_mode == Environment.BG_SKY,
		"Ground views must keep the shared sky")
	var forward := RenderingServer.get_current_rendering_method()=="forward_plus"
	if forward:
		check(ground.ssao_enabled and ground.ssil_enabled and ground.ssr_enabled,
			"Forward+ ground views must enable contact shadows, bounce light and reflections")
		check(ground.volumetric_fog_enabled and ground.glow_enabled,
			"Forward+ ground views must enable near haze and lamp bloom")
		check(ground.sky.radiance_size >= Sky.RADIANCE_SIZE_64,
			"Ground reflections need a larger sky radiance map")
	var map := Environment.new()
	Almanac.install_sky(map)
	check(not map.volumetric_fog_enabled and not map.ssil_enabled,
		"The national map must keep the lighter sky path")

	ground.volumetric_fog_enabled = true
	ground.ssil_enabled = true
	ground.adjustment_enabled = true
	var clear := {"fog":0.0,"precip":0.0,"cloud":0.08}
	var mist := {"fog":0.86,"precip":0.42,"cloud":0.70}
	Almanac.present_air(ground,clear,1.0,true,1.68)
	var clear_density := ground.volumetric_fog_density
	Almanac.present_air(ground,mist,.22,true,1.68)
	check(ground.volumetric_fog_density > clear_density,
		"Fog and rain must thicken the near-ground haze")
	check(clear_density < .01,"Clear street air must stay thin enough for night lamps")
	check(ground.ssr_enabled and ground.adjustment_contrast > 1.07,
		"A dusk street walk must keep wet reflections and a slightly firmer grade")
	Almanac.present_air(ground,mist,1.0,false,420.0)
	check(ground.volumetric_fog_density < clear_density,
		"High overview cameras must thin the volumetric haze")
	check(not ground.ssr_enabled,"High overview cameras must drop screen-space reflections")

	var atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	for i in atlas.scenario.cities.size():
		if atlas.scenario.cities[i][0]=="洛阳":
			atlas.visit(i)
			break
	check(atlas.district != null,"Luoyang visit must open the walkable district")
	if atlas.district != null:
		atlas.district.select_view(11)
		atlas.district.street()
		atlas._process(.016)
		if forward:
			check(atlas.district.atmosphere.volumetric_fog_enabled and atlas.district.atmosphere.glow_enabled,
				"Walking Luoyang must keep the cinematic ground stack")
			check(atlas.district.atmosphere.volumetric_fog_density > 0.0,
				"A street walk must keep a visible near-ground haze")
	if not failed: print("PASS cinematic ground lighting, weather haze and overview fade")
	quit(1 if failed else 0)
