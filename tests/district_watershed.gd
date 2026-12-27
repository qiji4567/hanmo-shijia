extends SceneTree

const Archive = preload("res://atlas/atlas_save.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	var path := "user://test_watershed_%d.save" % OS.get_process_id()
	var archive := Archive.new(path)
	atlas.visit(20) # 永昌
	var district = atlas.district
	var watershed = district.land.watershed
	assert(district.viewpoint.get_item_text(district.viewpoint.get_item_index(13)) == "山溪瀑布" and district.land.stream.mesh != null)
	district.select_view(13)
	assert(district.land.observation_at(district.target.x,district.target.z) == "瀑布")
	var lip:float = watershed.FALL_RUN
	assert(watershed.water_y(lip+1.0)-watershed.water_y(lip-1.0) > 6.0)
	# A continuous wetted bed descends to the main river, including at the lip.
	var previous:float = watershed.RIVER_LEVEL
	for run in [0.0,8.0,140.0,lip-1.0,lip+1.0,540.0]:
		var level:float = watershed.water_y(run)
		assert(level >= previous and district.land.height_at(watershed.mouth_x+run,watershed.stream_z(run)) < level)
		previous = level
	district.street()
	assert(district.walker.position.y > watershed.water_y(lip-13.0))
	var foot:Vector3 = district.walker.position
	assert(archive.save_atlas(atlas) and archive.load_atlas(atlas))
	assert(atlas.district.selection == 13 and atlas.district.on_foot and atlas.district.walker.position == foot)
	atlas.return_to_map()
	atlas.visit(3) # 建业
	district = atlas.district
	# Regional bird watching is a separate menu entry. Its position in
	# the list is not the stable ID of the optional waterfall viewpoint.
	assert(district.land.stream == null and not district.land.watershed.has_stream)
	assert(district.viewpoint.get_item_index(13)==-1)
	assert(district.viewpoint.get_item_text(district.viewpoint.get_item_index(12))=="河湾沙滩")
	assert(district.viewpoint.get_item_index(district.HAWK_VIEW)>=0)
	district.select_view(12)
	assert(district.land.observation_at(district.target.x,district.target.z) == "沙滩")
	assert(district.target.y > district.land.watershed.RIVER_LEVEL)
	assert(archive.save_atlas(atlas) and archive.load_atlas(atlas))
	assert(atlas.district.selection == 12 and atlas.district.viewpoint.get_selected_id() == 12)
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("PASS stream descent, waterfall ledge, dry point bar, biome eligibility and saved viewpoints")
	quit()
