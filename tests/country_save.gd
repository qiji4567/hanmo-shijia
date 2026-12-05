extends SceneTree

const Atlas = preload("res://atlas/atlas.tscn")
const Archive = preload("res://atlas/atlas_save.gd")
const Land = preload("res://atlas/country_land.gd")
const Layout = preload("res://atlas/road_layout.gd")
const Geo = preload("res://atlas/map_geography.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var path := "user://test_country_archive_%d.save" % OS.get_process_id()
	var archive := Archive.new(path)
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.advance_time(16.125)
	atlas.map_slot = archive
	atlas.toggle_overlay()
	atlas.focus = atlas.relief.lonlat(115.25,35.38)
	atlas.open_country(.003)
	var c = atlas.country
	# Walk several streamed cells beyond the original floating origin.
	c.move_target(c.target+Vector2(1787.375,-512.625))
	c.center = c.target
	c.toggle_foot()
	assert(c.on_foot and not c.sailing)
	c.heading = -.82
	c.elevation = .13
	atlas.present_country(0.)
	var snapshot: Dictionary = archive._country_state(c)
	var geo: Vector2 = c.land.to_map(c.target)
	var camera: Transform3D = c.camera.transform
	var slot = archive._slot(atlas)
	var save_button = c.actions.find_children("*","Button",false,false).filter(func(b):return b.text=="游历存档")[0]
	save_button.pressed.emit()
	assert(archive.message=="已保存地图与驿路进度")
	var saved: Dictionary = slot._read(path)
	assert(saved.version==6 and saved.country==snapshot and saved.overlay)
	var damaged := saved.duplicate(true)
	damaged.country.center = Vector2(NAN,0.)
	archive._atlas = atlas
	assert(not archive.restore(damaged) and atlas.country==c)
	damaged = saved.duplicate(true)
	damaged.freight.hour += 2.
	assert(not archive.restore(damaged) and atlas.country==c)
	archive._atlas = null
	atlas.close_country()
	atlas.seed_input.value = 239
	atlas.regenerate()
	assert(archive.load_atlas(atlas) and archive.message=="已读取上次存档")
	c = atlas.country
	assert(archive._country_state(c)==snapshot and c.camera.transform.is_equal_approx(camera))
	assert(c.land.to_map(c.target)==geo and c.camera.current and c.controls.visible)
	assert(atlas.rural_farms.snapshot()==saved.rural and atlas.country_fauna.snapshot()==saved.fauna)
	assert(atlas.farms.snapshot()==saved.farms and atlas.roads.freight_snapshot()==saved.freight)
	# Visit an actual homestead and disturb a nearby herd at walking height.
	var deer: Dictionary = {}
	while not c.pending.is_empty():
		atlas.present_country(0.)
		for tile: Array in c.tiles.values():
			if not tile[1].herd.is_empty(): deer = tile[1].herd[0]
		if not deer.is_empty() and not c.nearest_farmstead().is_empty(): break
	assert(not deer.is_empty() and not c.nearest_farmstead().is_empty())
	c.find_household()
	var farm: Dictionary = c.register_farmstead(c.nearest_farmstead())
	assert(not farm.is_empty() and farm.book.plot_count(farm.place)>1)
	var animal_at: Vector3 = deer.body.global_position
	c.look_at_site(Vector2(animal_at.x,animal_at.z),12.,0.,.2)
	c.toggle_foot()
	atlas.present_country(0.)
	assert(atlas.country_fauna.encounters.has(deer.id))
	c.watch_wildlife()
	atlas.present_country(0.)
	snapshot = archive._country_state(c)
	assert(not snapshot.wildlife.is_empty() and archive.save_atlas(atlas))
	saved = slot._read(path)
	assert(saved.rural.has(farm.cell) and saved.fauna.has(deer.id) and not saved.freight.loads.is_empty())
	assert(archive.load_atlas(atlas) and archive._country_state(atlas.country)==snapshot)
	assert(atlas.country_fauna.snapshot()==saved.fauna and atlas.rural_farms.snapshot()==saved.rural)
	atlas.close_country()
	assert(atlas.analysis_layer.visible)

	# Save from a town entered through the country, then return to this exact visit.
	atlas.jump(1)
	atlas.open_country(.025)
	c = atlas.country
	c.enter_place()
	assert(atlas.district != null and not c.active)
	atlas.district.focus_farm(2)
	snapshot = archive._country_state(c)
	assert(archive.save_atlas(atlas))
	atlas.return_to_map()
	atlas.close_country()
	assert(archive.load_atlas(atlas) and atlas.district != null and atlas.country != null)
	assert(not atlas.country.active and atlas.district.return_button.text=="返回郊野")
	assert(atlas.district.farmsteads.displayed==2)
	atlas.district.leave()
	assert(atlas.country.active and atlas.country.controls.visible and archive._country_state(atlas.country)==snapshot)
	atlas.close_country()
	atlas.visit(atlas.scenario.cities.find(atlas.roads.sites["柳溪村"]))
	for item: int in [atlas.district.HAWK_VIEW,atlas.district.YARD_VIEW]:
		atlas.district.select_view(item)
		assert(archive.save_atlas(atlas))
		atlas.return_to_map()
		assert(archive.load_atlas(atlas) and archive.message=="已读取上次存档")
		assert(atlas.district.viewpoint.get_selected_id()==item and atlas.district.selection==item)
		var brief: String = atlas.district.poultry.brief() if item==atlas.district.YARD_VIEW else atlas.district.nature.wildlife.avian_brief()
		assert(not brief.is_empty() and brief in atlas.district.caption.text)
	atlas.return_to_map()

	# The crew's ID and the load on its vehicle survive a replay at the same hour.
	var route: Dictionary = atlas.road_atlas.layout.routes[0]
	var crew: Dictionary = atlas.roads.traffic_on(route.a,route.b,atlas.atmosphere_time+10.)[0]
	atlas.inspect_party(route,crew)
	snapshot = archive._country_state(atlas.country)
	assert(snapshot.road.id==crew.id and archive.save_atlas(atlas))
	atlas.advance_time(8.)
	assert(archive.load_atlas(atlas) and archive._country_state(atlas.country)==snapshot)
	assert(atlas.country.transport.actors.has(crew.id))
	atlas.close_country()

	atlas.focus = atlas.relief.lonlat(126.,30.)
	atlas.open_country(.002)
	atlas.country.toggle_foot()
	assert(atlas.country.sailing)
	atlas.present_country(0.)
	snapshot = archive._country_state(atlas.country)
	assert(archive.save_atlas(atlas) and archive.load_atlas(atlas))
	assert(atlas.country.boat.visible and atlas.country.boat.mesh and archive._country_state(atlas.country)==snapshot)
	atlas.close_country()
	check_farm_cart(atlas,archive,path)

	# Version five held one field per place. Migrate all stores once, including
	# after another save/load, without dispatching old voyages retroactively.
	var legacy := slot._read(path)
	legacy.version = 5
	for key in ["country","freight","fauna","rural","rural_haul"]: legacy.erase(key)
	legacy.farms = atlas.farms.fields.duplicate(true)
	legacy.farms["洛阳"].harvested = 48
	legacy.farms["洛阳"].store = 48
	assert(slot.write(legacy) and archive.load_atlas(atlas) and archive.message=="已读取上次存档")
	assert(atlas.country==null and atlas.farms.public_grain("洛阳")==48 and atlas.roads.freight.loads.is_empty())
	assert(archive.save_atlas(atlas) and archive.load_atlas(atlas) and atlas.farms.public_grain("洛阳")==48)
	atlas.free()
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	print("PASS archived country walker and camera, nested town return, road crew, boat, full ledgers, atomic rejection and v5 migration")
	quit()

func check_farm_cart(atlas, archive: Archive, path: String) -> void:
	var route: Dictionary = atlas.road_atlas.layout.routes[0]
	var share: float = 4200./route.distances[-1]
	var junction := Layout.point_at(route,share)
	var pickup := Land.unproject(Land.project(junction)+Vector2(0.,130.))
	var cell := Vector2i((Land.project(pickup)/512.).round())
	var site: Dictionary = atlas.rural_farms.visit_site(cell,220.,2,3,floori(atlas.atmosphere_time+10.))
	site.pickup = pickup
	site.book.deposit_grain(site.place,180)
	assert(atlas.rural_haul.register(site,junction,0,share,130.))
	var now := Geo.local_hour(atlas.atmosphere_time+10.,Geo.longitude(site.point.x))
	atlas.advance_time(fposmod(7.60-now,24.))
	assert(atlas.rural_haul.links[cell].units==12)
	assert(archive.save_atlas(atlas))
	var original: Dictionary = archive._slot(atlas)._read(path)
	var damaged := original.duplicate(true)
	damaged.rural_haul.links[cell].delivered += 1
	archive._atlas = atlas
	assert(not archive.restore(damaged) and atlas.rural_haul.snapshot()==original.rural_haul)
	archive._atlas = null
	atlas.advance_time(2.0)
	var delivered: int = atlas.roads.freight.grain_at(route.a)
	assert(atlas.rural_haul.links[cell].units==0 and atlas.rural_haul.links[cell].delivered==12)
	assert(archive.load_atlas(atlas) and atlas.rural_haul.snapshot()==original.rural_haul)
	atlas.advance_time(2.0)
	assert(atlas.roads.freight.grain_at(route.a)==delivered and atlas.rural_haul.links[cell].delivered==12)
	original.erase("rural_haul")
	assert(archive._slot(atlas).write(original) and archive.load_atlas(atlas))
	assert(atlas.rural_haul.links.is_empty() and atlas.rural_haul.hour==atlas.atmosphere_time+10.)
