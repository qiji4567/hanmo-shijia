extends SceneTree

const District = preload("res://atlas/district.gd")
const Country = preload("res://atlas/country.gd")
const Relief = preload("res://atlas/relief.gd")
const Places = preload("res://atlas/settlement_catalog.gd")

func _initialize() -> void: call_deferred("run")

func report(kind: String, at := Vector2.ZERO) -> Dictionary:
	return {"kind":kind, "severity":3, "position":at, "radius":2.}

func run() -> void:
	var district := District.new()
	root.add_child(district)
	district.build("汉中",190,800.,SystemFont.new())
	assert(district.traces.get_child_count() == 0)
	var insects := [report("locust"),report("pests")]
	district.set_hazards(insects)
	district.focus_hazard("locust")
	var swarm := district.traces.get_node("LocustSwarm") as MultiMeshInstance3D
	assert(swarm.position.distance_to(district.target) < 2.)
	assert(swarm.multimesh.instance_count > 300 and district.grain_material.get_shader_parameter("crop_loss") == 1.)
	district.select_view(1)
	district.set_hazards(insects)
	assert(is_instance_valid(swarm) and district.target.distance_to(swarm.position)>250.)
	district.set_hazards([report("drought")])
	assert(not is_instance_valid(swarm) and district.grain_material.get_shader_parameter("drought")==1.)
	district.set_hazards([report("flood")])
	district.focus_hazard("flood")
	var bar: Vector2 = district.land.watershed.sand_point()
	var depth:float = district.land.flood_depth(bar.x,bar.y,district.land.height_at(bar.x,bar.y))
	assert(depth > .12 and district.land.observation_at(bar.x,bar.y)=="河水")
	district.set_hazards([report("quake"),report("landslide"),report("snowstorm")])
	assert(district.land.flood == 0. and district.land.observation_at(bar.x,bar.y)=="沙滩")
	assert(district.traces.has_node("GroundFissure") and district.traces.has_node("FallenRock"))
	district.focus_hazard("landslide")
	assert(Vector2(district.target.x,district.target.z).distance_to(district.slide_site)<.1)
	district.set_hazards([])
	assert(district.traces.get_child_count()==0)
	var quake := report("quake")
	quake.start = 30
	district.set_hazards([],29)
	district.set_hazards([quake],30)
	var first_dust := district.get_node("QuakeDust")
	district.hazards.tremor(district.camera,.04)
	assert(absf(district.camera.v_offset)>.001 and district.traces.has_node("GroundFissure"))
	district.set_hazards([quake],30)
	district.hazards.tremor(district.camera,1.)
	assert(is_zero_approx(district.camera.v_offset))
	district.set_hazards([quake],30)
	assert(district.get_node("QuakeDust")==first_dust and district.hazards.shock_remaining==0.)
	district.set_hazards([quake],31)
	assert(district.hazards.shock_remaining==0. and district.traces.has_node("GroundFissure"))
	var restored := preload("res://atlas/disaster_scenery.gd").new()
	assert(restored.quake_onset([quake],30)==0. and restored.quake_onset([quake],31)==0.)
	district.free()
	var source:=Relief.new()
	source.build(190)
	var country:=Country.new()
	root.add_child(country)
	var point:=Vector2((114.-103.)*2.8,(34.-35.)*2.4)
	country.build(source,point,.004,.2,.5,190,SystemFont.new(),Places.CITIES)
	country.set_hazards([report("locust",point)])
	# Wait for the streamed neighbourhood before sampling its planted fields.
	country.update_tiles()
	while not country.pending.is_empty() or country.building_settlement != null:
		country.update_tiles()
	var found := false
	for tile in country.tiles.values():
		var plot = tile[0]
		if plot.field_crops.is_empty(): continue
		assert(plot.has_node("LocustSwarm") and plot.material.get_shader_parameter("crop_loss")==1.)
		found = true
	assert(found)
	country.set_hazards([])
	for tile in country.tiles.values(): assert(not tile[0].has_node("LocustSwarm"))
	country.free()
	print("PASS disaster scenery tied to planted fields, banks and slopes, clearing with the report")
	quit()
