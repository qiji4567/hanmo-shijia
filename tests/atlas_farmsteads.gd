extends SceneTree

const Atlas = preload("res://atlas/atlas.tscn")
const Archive = preload("res://atlas/atlas_save.gd")
const Register = preload("res://atlas/rural_farms.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	var name := "洛阳"
	var city: int = atlas.scenario.cities.find(atlas.roads.sites[name])
	atlas.jump(city+1)
	atlas.open_farms()
	var panel = atlas.nature_panel.farm_almanac
	var last: int = atlas.farms.plot_count(name)-1
	panel.plot_picker.select(last)
	panel.plot_picker.item_selected.emit(last)
	var f: Dictionary = atlas.farms.plot_view(name,last)
	assert(panel.ledger.text.contains(f.household_name) and panel.ledger.text.contains(f.worker_name))
	atlas.visit_farm(false)
	var district = atlas.district
	assert(district.farmsteads.displayed==last)
	var location: Vector2 = district.farmsteads.center_of(last)
	assert(Vector2(district.target.x,district.target.z).distance_to(location)<.1)
	assert(district.farmsteads.plots[last].material!=district.farmsteads.plots[0].material)
	assert(district.farmsteads.workers.size()==2*atlas.farms.house_count(name))
	var adults := {}
	for r: Dictionary in district.households.street_evening.routines:
		if r.has("worker_id"):
			assert(not adults.has(r.worker_id))
			adults[r.worker_id] = true
	assert(adults.size()==district.farmsteads.workers.size() and adults.has(f.worker_id))
	assert(not district.warehouse_label.text.is_empty())
	atlas.return_to_map()
	atlas.focus = Vector3(30.8,0.,-2.4)
	atlas.open_country(.004)
	var country = atlas.country
	country.synchronous_tile = true
	while not country.pending.is_empty() or country.building_settlement != null: country.update_tiles()
	country.synchronous_tile = false
	country.find_household()
	country.show_farm_book()
	var book_panel = country.farm_book
	assert(book_panel.visible and book_panel.picker.item_count>=1)
	var site: Dictionary = book_panel.current
	var index: int = site.book.plot_count(site.place)-1
	book_panel.select_plot(index)
	var plot: Dictionary = site.book.plot_view(site.place,index)
	assert(book_panel.account.text.contains(plot.worker_name))
	var key: Vector2i = site.cell
	var position: Vector2 = country.target
	var land_plot: Dictionary = country.tiles[key-country.land.grid_offset][0].parcels[index]
	assert(position.distance_to(Vector2(key-country.land.grid_offset)*512.+Vector2(land_plot.center))<.1)
	var initial: Dictionary = site.book.snapshot()
	atlas.close_country()
	atlas.advance_time(32.)
	assert(site.book.snapshot()!=initial)
	var copy := Register.new()
	assert(copy.restore(atlas.rural_farms.snapshot(),190,atlas.atmosphere_time+10.))
	assert(copy.sites[key].book.snapshot()==site.book.snapshot())
	var balance: Dictionary = site.book.snapshot()
	atlas.world_register.toggle.button_pressed = true
	atlas.world_register.refresh(atlas)
	assert(atlas.world_register.visits.visible)
	atlas.world_register.visit_requested.emit(key)
	assert(atlas.country.farm_book.current.cell==key)
	country = atlas.country
	country.synchronous_tile = true
	while not country.pending.is_empty() or country.building_settlement != null: country.update_tiles()
	country.synchronous_tile = false
	var tile: Array = country.tiles[key-country.land.grid_offset]
	assert(tile[0].get_meta("farm_cell")==key and site.book.snapshot()==balance)
	assert(tile[2].farm_book==site.book and tile[2].farm_place==site.place)
	print("PASS registered city and country plots, named workers, field book, local warehouses, offline work and reentry; sampled hamlet ",site.place," has ",site.book.house_count(site.place)," households and ",site.book.plot_count(site.place)," fields.")
	atlas.close_country()
	test_market_lane(atlas)
	atlas.free()
	quit()

func test_market_lane(atlas) -> void:
	# The expanded road network runs through the former lot. Seed 190
	# has a working access lane from 吕家庄 southeast of the city.
	var cell := Vector2i(1690,-134)
	var point := preload("res://atlas/country_land.gd").unproject(Vector2(cell)*512.)
	atlas.focus = Vector3(point.x,0,point.y)
	atlas.open_country(.004)
	var scene = atlas.country
	scene.synchronous_tile = true
	while not scene.pending.is_empty() or scene.building_settlement != null: scene.update_tiles()
	scene.synchronous_tile = false
	var tile: Array = scene.tiles[cell-scene.land.grid_offset]
	var site: Dictionary = scene.register_farmstead(tile)
	assert(not site.is_empty() and atlas.rural_haul.links.has(cell))
	var link: Dictionary = atlas.rural_haul.links[cell]
	assert(link.market=="洛阳" and link.km<1. and link.access>0. and link.access<=190.)
	var reserve: int = 12 * site.book.house_count(site.place)
	site.book.deposit_grain(site.place, maxi(0, reserve + 12 - site.book.public_grain(site.place)))
	var offset: float = (atlas.Geography.longitude(site.point.x)-atlas.Geography.CLOCK_LONGITUDE)/15.
	# The carter waits at the depot until a morning with an open road.
	for day in 10:
		var local: float = atlas.atmosphere_time+10.+offset
		atlas.advance_time(24.-fposmod(local-7.,24.)+.30)
		if link.units>0: break
	atlas.present_country(0.)
	scene.farm_book.open(site)
	assert(scene.farm_book.cart.visible and link.units>0)
	scene.farm_book.locate_cart()
	atlas.present_country(0.)
	var wagon: Dictionary = atlas.rural_haul.party_points(site.point,2.,atlas.atmosphere_time+10.).filter(func(w):return w.cell==cell)[0]
	assert(wagon.moving and scene.transport.actors.has(wagon.id))
	var actor = scene.transport.actors[wagon.id]
	assert(actor.load_bags.visible and actor.position.distance_to(scene.observation_focus())<4.)
	var cargo: int = wagon.units
	var driver: String = wagon.driver
	atlas.advance_time(1.)
	assert(link.units==0 and link.delivered==cargo and link.worked<0.)
	print("PASS ",driver," took ",cargo," grain units from ",site.place," to ",link.market," by the built ",roundi(link.access)," m lane, finished ",roundi(link.km*1000.)," m outward and returned empty.")

