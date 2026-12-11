extends SceneTree

const District = preload("res://atlas/district.gd")
const Region = preload("res://atlas/region_woodland.gd")
const Seed := 190

func _initialize() -> void:
	call_deferred("run")

func census(parent: Node, mat: Material = null, lod: int = -1) -> int:
	var count := 0
	for child in parent.get_children():
		if child is MultiMeshInstance3D:
			if mat != null and child.material_override != mat:
				continue
			if lod >= 0 and child.visibility_range_begin != lod:
				continue
			count += child.multimesh.instance_count
	return count

func sample(name_value: String) -> Dictionary:
	var d := District.new()
	root.add_child(d)
	d.build(name_value, Seed, 150.0, SystemFont.new())
	d.select_view(0)
	var nature = d.nature
	var pines := census(nature, nature.needles, 0)
	var evergreen := census(nature, nature.evergreen_leaf, 0)
	assert(census(nature, nature.evergreen_leaf, 170) == evergreen)
	var far := census(d.land.evergreen_stands)
	var material_tint = nature.evergreen_leaf.get_shader_parameter("season_tint")
	d.present(1.0, {"snow": 0.0, "wetness": 0.3, "humidity": 0.5, "fog": 0.0, "cloud": 0.0, "precip": 0.0, "kind": 0, "wind": Vector2.ZERO, "temp": 1.0}, "冬", "晴", 12.0)
	assert(not nature.deciduous_crowns.visible and d.land.winter_stands.visible)
	assert(nature.evergreen_leaf.get_shader_parameter("season_tint") == material_tint)
	for group in nature.get_children():
		if group is MultiMeshInstance3D and group.material_override == nature.evergreen_leaf:
			assert(group.is_visible_in_tree())
	assert(d.land.evergreen_stands.is_visible_in_tree())
	if name_value == "南海":
		var climate = preload("res://atlas/regional_weather.gd").new()
		var relief = preload("res://atlas/relief.gd").new()
		relief.build(Seed)
		climate.setup(relief,Seed,3)
		var station: Vector3 = relief.lonlat(113.26,23.13)
		var local: Dictionary = climate.sample_at(station.x,station.z)
		d.present(1.0,local,"冬","雨",10.0)
		assert("暖地凉季" in d.caption.text and nature.deciduous_crowns.visible)
		assert(d.land.leafy_stands.visible and not d.land.winter_stands.visible)
		assert(nature.meadow.get_shader_parameter("dormancy") == 0.0)
		assert(d.land.ground_material.get_shader_parameter("snow") == 0.0)
	var result := {"pine": pines, "evergreen": evergreen, "far": far, "eye": d.camera.position}
	d.free()
	return result

func run() -> void:
	var north := sample("辽东")
	var south_river := sample("会稽")
	var far_south := sample("南海")
	assert(north.eye == south_river.eye and south_river.eye == far_south.eye)
	assert(north.pine > south_river.pine and north.evergreen == 0 and north.far == 0)
	assert(south_river.evergreen > 0 and far_south.evergreen > south_river.evergreen)
	assert(south_river.far > 0 and far_south.far > south_river.far)
	assert(sample("南海") == far_south)
	assert(Region.gate("辽东", 1) == 2 and Region.gate("会稽", 0) == 4 and Region.gate("南海", 0) == 7)
	print("PASS regional gate and hillside winter trees at the same camera and seed: ", north, south_river, far_south)
	quit()
