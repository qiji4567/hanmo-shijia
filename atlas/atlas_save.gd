extends RefCounted
const HanScenario=preload("res://atlas/han_scenario.gd")

const Watershed = preload("res://atlas/district_watershed.gd")
const Journal = preload("res://atlas/field_journal.gd")
const Farms = preload("res://atlas/regional_farms.gd")
const Hazards = preload("res://atlas/regional_hazards.gd")
const Slot = preload("res://life/save_slot.gd")
const Campaign = preload("res://campaign_save.gd")
const Village = preload("res://life/village_world.gd")
const Roads = preload("res://atlas/post_roads.gd")
const Land = preload("res://atlas/country_land.gd")
const Fauna = preload("res://atlas/country_fauna.gd")
const RuralFarms = preload("res://atlas/rural_farms.gd")
const RuralHaul = preload("res://atlas/rural_haul.gd")
const MAP_FIELDS := ["focus", "distance", "yaw", "pitch", "view_focus", "view_distance", "view_yaw", "view_pitch"]
const TOWN_FIELDS := ["target", "radius", "heading", "elevation", "view_target", "view_radius", "view_heading", "view_elevation", "elapsed", "selection", "on_foot"]
const COUNTRY_FIELDS := ["target", "center", "radius", "view_radius", "heading", "elevation", "subject_height", "on_foot", "sailing"]
const Raptors = preload("res://atlas/meadow_raptors.gd")
const ANIMAL_GROUPS := {"鹿":"animals","狼":"wolves","幼狼":"pups","草甸鸟":"birds"}

const CAMERA_FIELDS := ["inspection_height", "view_inspection_height", "flight_elevation"]
const LEGACY_WATERFALL_VIEW := 10
const SANDBAR_VIEW := 12
const WATERFALL_VIEW := 13
const INVALID_TOWN_VIEW := -2

var message := ""
var _file_path: String
var _atlas
var _restored := false

func _init(file_path := "") -> void:
	_file_path = file_path

func _signature(atlas) -> String:
	var s = atlas.scenario
	return JSON.stringify([s.cities, s.routes, s.goods, s.weather_stations, s.overview_places, atlas.campaign_scene]).sha256_text()

func _slot(atlas) -> Slot:
	return Slot.new(_file_path if _file_path != "" else "user://atlas_%s.save" % _signature(atlas))

func available(atlas) -> bool:
	return _slot(atlas).available()

func supported(atlas) -> bool:
	return atlas.nature_layer == null and atlas.journal_layer == null and atlas.village_layer == null and (atlas.life_layer == null or not atlas.life_layer.visible) \
		and (atlas.campaign_layer == null or not atlas.campaign_layer.visible)

func _fields(subject, names: Array) -> Dictionary:
	var data := {}
	for key in names:
		data[key] = subject.get(key)
	return data

func _assign(subject, names: Array, data: Dictionary) -> void:
	for key in names:
		subject.set(key, data[key])

func _country_state(country) -> Dictionary:
	if country == null: return {}
	var state := _fields(country, COUNTRY_FIELDS + CAMERA_FIELDS)
	state.grid = country.land.grid_offset
	state.road = {}
	if not country.transport.followed.is_empty():
		var route: Dictionary = country.transport.followed_route
		state.road = {"a":route.a,"b":route.b,"id":country.transport.followed}
	var watched = country.observed.get_ref() if country.observed else null
	state.wildlife = watched.get_meta("animal_id","") if is_instance_valid(watched) else ""
	return state

func _district_animal(d) -> Dictionary:
	# Popup rows are filtered by life stage and survival. The species array
	# retains the original index even when an earlier deer has died.
	if d.tracked_animal.is_empty() or not is_instance_valid(d.following) or d.following.is_queued_for_deletion(): return {}
	var birds=d.nature.wildlife.avian
	if birds!=null:
		if is_same(d.tracked_animal,birds.hawk): return {"species":"雀鹰","index":0}
		if d.tracked_sparrow>=0 and d.sparrow_present(d.tracked_sparrow):
			return {"species":"树麻雀","index":d.tracked_sparrow}
	for species in ANIMAL_GROUPS:
		var group: Array = d.nature.wildlife.get(ANIMAL_GROUPS[species])
		for i in group.size():
			if is_same(group[i],d.tracked_animal) and group[i].get("body")==d.following:
				return {"species":species,"index":i}
	return {}

func _valid_tracking(town: Dictionary, herd: Dictionary, birds: Dictionary = {}) -> bool:
	var pack = town.get("watching_pack",false)
	if not pack is bool or not town.get("frame_pack_zoom",false) is bool: return false
	if pack and (town.on_foot or town.selection!=7): return false
	var ref = town.get("tracked_animal",{})
	if not ref is Dictionary: return false
	if ref.is_empty(): return true
	if pack or town.on_foot or not ref.get("species") is String: return false
	if ref.species=="雀鹰": return not birds.is_empty() and _integer(ref.get("index"),0,0)
	if ref.species=="树麻雀": return ref.get("index") is int and Raptors.live_slot(birds,ref.index)>=0
	if not ANIMAL_GROUPS.has(ref.species): return false
	var counts := {"鹿":herd.get("animals",[]).size(),"狼":2,"幼狼":herd.get("range_state",{}).get("pups",0),"草甸鸟":12}
	return _integer(ref.get("index"),0,counts[ref.species]-1)

func _restore_tracking(d, town: Dictionary) -> void:
	d.watching_pack = town.get("watching_pack",false)
	d.frame_pack_zoom = town.get("frame_pack_zoom",d.watching_pack)
	var ref: Dictionary = town.get("tracked_animal",{})
	if ref.is_empty(): return
	if ref.species in ["雀鹰","树麻雀"]:
		var birds=d.nature.wildlife.avian
		if birds==null: return
		if ref.species=="树麻雀":
			var slot:=Raptors.live_slot(birds.state,ref.index)
			if slot<0:return
			d.tracked_sparrow=ref.index
			d.tracked_animal=birds.flock[slot]
			d.following_name="树麻雀 %d 号" % (ref.index+1)
		else:
			d.tracked_animal=birds.hawk
			d.following_name="雀鹰"
		d.following=d.tracked_animal.body
		d.tracking_height=0.
		return
	var group: Array = d.nature.wildlife.get(ANIMAL_GROUPS[ref.species])
	if ref.index>=group.size(): return
	var member: Dictionary = group[ref.index]
	if not member.has("body"): return
	d.tracked_animal = member
	d.following = member.body
	d.tracking_height = {"鹿":.94,"狼":.74,"幼狼":.74,"草甸鸟":0.}[ref.species]
	d.following_name = "%s %d 号" % [ref.species,ref.index+1]
	if ref.species=="鹿":
		d.following_name = ("门外" if member.home.x>0 else "林缘")+d.following_name
		if member.stage=="幼年": d.following_name += "（幼鹿）"
	# present(0) places the restored camera on the reconstructed actor, while
	# preserving the saved radius and orbit, even if the actor has moved.

func _road_view(atlas) -> Dictionary:
	var panel = atlas.road_atlas
	return {"visible":panel.visible or panel in atlas.country_hidden or panel in atlas.hidden_during_visit,
		"route":panel.route_picker.selected,"party":panel.party_picker.selected}

func save_atlas(atlas) -> bool:
	if not supported(atlas):
		message = "请先返回聚落或全国地图"
		return false
	var town := {}
	if atlas.district != null:
		var d = atlas.district
		town = _fields(d, TOWN_FIELDS + CAMERA_FIELDS)
		town["foot"] = d.walker.position
		town["receipt"] = d.receipt_label.text
		town["route_menu"] = d.road_panel.visible
		town["destination"] = d.destination_picker.selected
		town["farm_plot"] = d.farmsteads.displayed
		town["watching_pack"] = d.watching_pack
		town["frame_pack_zoom"] = d.frame_pack_zoom
		town["tracked_animal"] = _district_animal(d)
	var campaign := {}
	var screen = atlas.campaign_screen
	if screen != null:
		campaign = {"world": Campaign.new().snapshot(screen.world), "playing": screen.playing}
	var overlay: bool = atlas.analysis_layer.visible or atlas.analysis_layer in atlas.hidden_during_visit or atlas.analysis_layer in atlas.country_hidden
	var data := {
		"version": 7, "farms": atlas.farms.snapshot(), "hazards": atlas.hazards.snapshot(), "journal": atlas.journal.snapshot(), "village": atlas.village_world.state if atlas.village_world != null else {},
		"country":_country_state(atlas.country), "rural":atlas.rural_farms.snapshot(), "fauna":atlas.country_fauna.snapshot(),
		"freight":atlas.roads.freight_snapshot(), "rural_haul":atlas.rural_haul.snapshot(), "road_view":_road_view(atlas),
		"scenario": _signature(atlas), "seed": atlas.relief.noise.seed,
		"input_seed": int(atlas.seed_input.value), "automatic": atlas.automatic,
		"time": atlas.time, "clock": atlas.atmosphere_time, "calendar": atlas.calendar,
		"weather": atlas.climate.snapshot(), "map": _fields(atlas, MAP_FIELDS),
		"selected": atlas.place_picker.selected, "habitats": atlas.showing_habitats,
		"overlay": overlay, "location": atlas.district_index, "town": town,
		"traffic":atlas.roads.traffic_snapshot(),
		"last_dispatch": atlas.roads.last_dispatch_day, "received": atlas.roads.received,
		"trip": atlas.trip, "travelled": atlas.travelled, "ticks": atlas.travel_ticks,
		"paused": atlas.travel_paused, "campaign": campaign
	}
	var saved := _slot(atlas).write(data)
	message = "已保存地图与驿路进度" if saved else "地图存档写入失败"
	return saved

func load_atlas(atlas) -> bool:
	if not supported(atlas):
		message = "请先返回聚落或全国地图"
		return false
	_atlas = atlas
	_restored = false
	message = _slot(atlas).read_into(self)
	_atlas = null
	return _restored

func _integer(value: Variant, low: int, high: int) -> bool:
	return value is int and value >= low and value <= high

func _number(value: Variant) -> bool:
	return value is float and is_finite(value)

func _valid_view(data: Dictionary, fields: Array, vectors: Array) -> bool:
	for field in fields:
		if field in vectors:
			if not data.get(field) is Vector3 or not data[field].is_finite():
				return false
		elif not _number(data.get(field)):
			return false
	return true

func _town_selection(atlas, data: Dictionary) -> int:
	var selection: Variant = data.town.get("selection")
	if not selection is int: return INVALID_TOWN_VIEW
	var city: Array = atlas.scenario.cities[data.location]
	var place: String = city[0]
	var point: Vector3 = atlas.relief.lonlat(city[1], city[2])
	var has_stream := Watershed.supports_stream(place, atlas.relief.metres_at(point.x, point.z))
	if data.version < 7:
		if selection == LEGACY_WATERFALL_VIEW:
			if not Watershed.supports_stream(place, atlas.relief.road_metres_at(point.x, point.z)):
				return INVALID_TOWN_VIEW
			return WATERFALL_VIEW if has_stream else SANDBAR_VIEW
		if selection >= 9: selection += 3
	if data.version >= 7 and selection in [preload("res://atlas/district.gd").DUSK_VIEW, preload("res://atlas/district.gd").RAIN_NIGHT_VIEW]:
		return selection
	if selection == preload("res://atlas/district.gd").HAWK_VIEW and (place == "柳溪村" or atlas.scenario is HanScenario):
		return selection
	if selection == preload("res://atlas/district.gd").YARD_VIEW and place == "柳溪村":
		return selection
	if _integer(selection, -1 if data.version >= 7 else 0, WATERFALL_VIEW if has_stream else SANDBAR_VIEW):
		return selection
	return INVALID_TOWN_VIEW

func _valid_data(atlas, data: Dictionary) -> bool:
	if data.get("version") not in [1,2,3,4,5,6,7] or data.get("scenario") != _signature(atlas):
		return false
	var count: int = atlas.scenario.cities.size()
	if not _integer(data.get("seed"), 1, 999999) or not _integer(data.get("input_seed"), 1, 999999):
		return false
	if not _integer(data.get("selected"), -1, count) or not _integer(data.get("location"), 0, count - 1):
		return false
	for key in ["automatic", "habitats", "overlay", "paused"]:
		if not data.get(key) is bool: return false
	for key in ["time", "clock", "calendar", "ticks"]:
		if not _number(data.get(key)) or data[key] < 0.0: return false
	if not data.get("travelled") is int or data.travelled < 0 or (data.version < 7 and data.calendar >= atlas.SEASON_HOURS):
		return false
	for key in ["map", "town", "campaign", "weather", "last_dispatch", "received", "trip"]:
		if not data.get(key) is Dictionary: return false
	if not atlas.climate.valid_snapshot(data.weather):
		return false
	if absf(float(data.weather.hours) + data.weather.fraction - data.clock) > 0.0001:
		return false
	if not _valid_view(data.map, MAP_FIELDS, ["focus", "view_focus"]) or data.map.distance <= 0.0 or data.map.view_distance <= 0.0:
		return false
	if data.has("traffic") and not atlas.roads.valid_traffic_snapshot(data.traffic,data.clock+10.): return false
	if data.version >= 6:
		if not atlas.roads.valid_freight_snapshot(data.get("freight"),data.clock+10.): return false
		if not _valid_country(atlas, data): return false
	if data.version >= 6 and data.has("road_view"):
		var panel: Variant = data.get("road_view")
		if not panel is Dictionary or not panel.get("visible") is bool: return false
		if not _integer(panel.get("route"),-1,atlas.roads.services.size()-1): return false
		var crew_count: int = atlas.roads.services[panel.route].crews.size() if panel.route>=0 else 0
		if not _integer(panel.get("party"),-1,crew_count-1): return false
	var day := floori((float(data.clock) + 10.0) / 24.0)
	for origin in data.last_dispatch:
		if not atlas.scenario.goods.has(origin) or not _integer(data.last_dispatch[origin], 0, day):
			return false
	for city in data.received:
		if not atlas.roads.sites.has(city) or not data.received[city] is int or data.received[city] < 1:
			return false
	var town: Dictionary = data.town
	if not town.is_empty():
		if not data.trip.is_empty() or _town_selection(atlas, data) == INVALID_TOWN_VIEW:
			return false
		var local_name: String = atlas.scenario.cities[data.location][0]
		var names := TOWN_FIELDS.duplicate()
		if data.version >= 7: names.append_array(CAMERA_FIELDS)
		names.erase("selection")
		names.erase("on_foot")
		names.append("foot")
		if not _valid_view(town, names, ["target", "view_target", "foot"]):
			return false
		if not _integer(town.get("destination"), -1, atlas.roads.neighbors[local_name].size() - 1):
			return false
		if not town.get("receipt") is String or not town.get("on_foot") is bool or not town.get("route_menu") is bool:
			return false
	return true

func _valid_country(atlas, data: Dictionary) -> bool:
	var country: Variant = data.get("country")
	if not country is Dictionary: return false
	if country.is_empty(): return true
	if not data.trip.is_empty() or not country.get("grid") is Vector2i: return false
	var origin := Vector2(country.grid)*512.
	for name: String in ["target","center"]:
		if not country.get(name) is Vector2 or not country[name].is_finite(): return false
	# Include the outer loaded cell as well as points directly on a map edge.
	for p: Vector2 in [origin,origin+country.target,origin+country.center]:
		var map := Land.unproject(p)
		if not map.is_finite() or absf(map.x)>84.1 or absf(map.y)>48.1: return false
	for name: String in ["radius","view_radius","heading","elevation","subject_height"]:
		if not _number(country.get(name)): return false
	if data.version >= 7:
		for key in CAMERA_FIELDS:
			if not _number(country.get(key)): return false
	if country.radius <= 0. or country.view_radius <= 0.: return false
	if not country.get("on_foot") is bool or not country.get("sailing") is bool: return false
	if country.sailing and not country.on_foot: return false
	if not country.get("road") is Dictionary or not country.get("wildlife") is String: return false
	if not country.wildlife.is_empty() and Fauna.locate(country.wildlife,data.seed)==null: return false
	var road: Dictionary = country.road
	if road.is_empty(): return true
	if country.on_foot or not country.wildlife.is_empty() or not road.get("id") is String: return false
	var service = atlas.roads.links.get(road.get("a"),{}).get(road.get("b"))
	if service == null or service.start != road.a or service.end != road.b: return false
	for crew: Dictionary in service.crews:
		if crew.id == road.id: return true
	return false

func _legacy_trip(trip: Dictionary, world) -> Dictionary:
	if trip.is_empty() or world == null or world.month != 12 or world.finished() or world.owner[0] != world.player:
		return trip
	var campaign: Dictionary = world.grain_campaign
	if campaign.is_empty(): return trip
	var tag := ""
	if trip.get("collect_month") is int and trip.collect_month == 12:
		if trip.get("origin") == "柳溪村" and trip.get("destination") == "洛阳" and trip.get("cargo") == "粟米" \
				and campaign.atlas_supply.is_empty() and not Roads.Market.sold(campaign, 12) \
				and trip.get("supply_note") == "抵洛后可转运许县，折军粮 %d" % Roads.ARMY_GRAIN_PER_BATCH:
			tag = "collect_month"
	elif trip.get("transfer_month") is int and trip.transfer_month == 12:
		if trip.get("origin") == "洛阳" and trip.get("destination") == "许县" and campaign.atlas_supply.get("month") == 12 \
				and trip.get("supply_note") == "随车转运许县军粮 %d" % Roads.ARMY_GRAIN_PER_BATCH:
			tag = "transfer_month"
	if tag.is_empty(): return trip
	# Resume the journey and cargo at the saved point, without authorizing a new military delivery.
	var restored := trip.duplicate()
	restored.erase(tag)
	restored.erase("supply_note")
	return restored

func _valid_trip(atlas, data: Dictionary, world, trip: Dictionary) -> bool:
	if trip.is_empty():
		return true
	if not trip.get("origin") is String or not trip.get("destination") is String:
		return false
	if not _integer(trip.get("day"), 0, floori((float(data.clock) + 10.0) / 24.0)):
		return false
	if trip.origin != atlas.scenario.cities[data.location][0] or not trip.get("hours") is int or data.travelled >= trip.hours:
		return false
	var book := Roads.new(atlas.scenario.cities, atlas.scenario.routes, atlas.scenario.goods)
	var departure := -1.
	if trip.has("departure_hour"):
		if not _number(trip.departure_hour) or absf(trip.departure_hour+data.travelled-data.clock-10.)>.0001:
			return false
		departure = trip.departure_hour
		if trip.day != floori(departure/24.): return false
		var service = atlas.roads.links[trip.origin].get(trip.destination)
		if service == null: return false
		book.set_route_distance(trip.origin,trip.destination,service.distance_km)
	book.last_dispatch_day = data.last_dispatch
	book.campaign_world = world
	# Weather may have changed since departure. One of the five valid departure
	# quotes must match every stored field, including any signed campaign transfer.
	var expected := trip.duplicate()
	var cargo = trip.get("cargo")
	if not cargo is String: return false
	var route_cargo: bool = atlas.scenario.goods.get(trip.origin,[]) == [trip.destination,cargo]
	if trip.has("grain_units"):
		if data.version < 5 or not route_cargo or cargo not in Roads.Ledger.GRAINS or not _integer(trip.grain_units, Roads.VILLAGE_GRAIN_PER_BATCH, Roads.VILLAGE_GRAIN_PER_BATCH):
			return false
		if departure < 0. and (atlas.village_world == null or trip.origin != "柳溪村" or cargo != "粟米"):
			return false
		expected.erase("grain_units")
	if trip.has("merch_units"):
		if data.version < 6 or departure < 0. or not route_cargo or cargo in Roads.Ledger.GRAINS or not _integer(trip.merch_units, Roads.MERCH_PER_BATCH, Roads.MERCH_PER_BATCH):
			return false
		expected.erase("merch_units")
	for kind in Roads.WEATHER_COST.size():
		if data.version >= 5 and cargo.is_empty() and book.quote(trip.origin, trip.destination, kind, trip.day, 0, departure) == expected:
			return true
		if book.quote(trip.origin, trip.destination, kind, trip.day, -1, departure) == expected:
			return true
	return false

func _legacy_hazards(relief, hazards: Hazards, snapshot: Dictionary) -> Dictionary:
	var migrated := snapshot.duplicate(true)
	for group in ["active", "recent"]:
		if not migrated.get(group) is Array: return {}
		for event in migrated[group]:
			if not event is Dictionary: return {}
			var site: Dictionary = hazards.stations.get(event.get("place"), {})
			if site.is_empty(): return {}
			if event.get("terrain") == site.terrain: continue
			# Only migrate classifications that the old elevation raster produced.
			var old_site := Hazards.landscape(relief, site.position, true)
			if event.get("terrain") != old_site.terrain: return {}
			event.terrain = site.terrain
	return migrated

func restore(data: Dictionary) -> bool:
	var atlas = _atlas
	if atlas == null or not _valid_data(atlas, data):
		return false
	var journal := Journal.new()
	if data.version >= 3 and (not data.get("journal") is Dictionary or not journal.restore(data.journal,int(data.weather.hours)+10)): return false
	if not data.town.is_empty():
		var local_name: String = atlas.scenario.cities[data.location][0]
		var birds: Dictionary = journal.meadow_birds if local_name=="柳溪村" else journal.regional_flocks.get(local_name,{})
		if not _valid_tracking(data.town,journal.deer_populations.get(local_name,{}),birds): return false
	var hazards := Hazards.new()
	hazards.setup(atlas.relief, atlas.scenario.cities, data.seed, data.weather.hours)
	if data.version >= 4:
		if not data.get("hazards") is Dictionary: return false
		var hazard_snapshot: Dictionary = data.hazards
		if data.version < 7: hazard_snapshot = _legacy_hazards(atlas.relief, hazards, hazard_snapshot)
		if not hazards.restore(hazard_snapshot, data.weather.hours): return false
	var village: Village
	if data.version >= 2 and not data.get("village") is Dictionary: return false
	if atlas.village_world != null:
		village = Village.new()
		var current_hour := int(data.weather.hours) + 10
		if data.version == 1:
			village.setup(data.seed, current_hour)
		elif not village.restore(data.village) or village.state.hour != current_hour or village.state.seed != data.seed:
			return false
	elif data.version >= 2 and not data.village.is_empty():
		return false
	var farms := Farms.new()
	farms.setup(atlas.scenario.cities, hazards.stations, "柳溪村" if village != null else "",data.seed)
	if data.version >= 5 and not farms.restore(data.get("farms"), floori((data.clock+10.)/24.)): return false
	var fauna := Fauna.new()
	var rural := RuralFarms.new()
	rural.seed_value = data.seed
	if data.version >= 6:
		if not data.farms.has("format"): return false
		if not data.town.is_empty():
			var place: String = atlas.scenario.cities[data.location][0]
			if not _integer(data.town.get("farm_plot",0),0,maxi(0,farms.plot_count(place)-1)): return false
		if not fauna.restore(data.get("fauna"),data.seed,data.clock+10.): return false
		if not rural.restore(data.get("rural"),data.seed,data.clock+10.): return false
	var haul := RuralHaul.new()
	var loads: Variant = data.get("rural_haul",{}) if data.version >= 6 else {}
	# Route IDs and endpoints come from the signed scenario. Access lanes and
	# prior debits must match the rural farms reconstructed from this save.
	haul.setup(atlas.roads,atlas.road_atlas.layout,rural)
	if not haul.restore(loads,data.clock+10.): return false
	var world = null
	if not data.campaign.is_empty():
		if atlas.campaign_scene != "res://main.tscn" or not data.campaign.get("world") is Dictionary or not data.campaign.get("playing") is bool:
			return false
		world = Campaign.new().world_from(data.campaign.world)
		if world == null:
			return false
	var trip: Dictionary = _legacy_trip(data.trip, world) if data.version < 7 else data.trip
	if not _valid_trip(atlas, data, world, trip):
		return false

	# Validate before altering the live world. Neither unloading a scene nor
	# rebuilding a route should issue a receipt or advance time.
	if atlas.district != null:
		atlas.return_to_map()
	if atlas.country != null:
		atlas.close_country()
	atlas.close_ride()
	atlas.short_ride = false
	atlas.short_ride_home = -1
	atlas.trip = {}
	atlas.itinerary.hide()
	atlas.travel_ui.hide()
	atlas.atlas_ui.show()
	if atlas.showing_habitats:
		atlas.toggle_habitats()
	if atlas.analysis_layer.visible:
		atlas.toggle_overlay()
	if world != null:
		atlas.open_campaign()
		var screen = atlas.campaign_screen
		screen.reset_controls()
		screen.world = world
		screen.playing = data.campaign.playing
		screen.selected = maxi(0, world.capital(world.player))
		screen.grain_view = not world.grain_campaign.is_empty()
		screen.refresh()
		atlas.close_campaign()
	elif atlas.campaign_layer != null:
		atlas.remove_child(atlas.campaign_layer)
		atlas.campaign_layer.queue_free()
		atlas.campaign_layer = null
		atlas.campaign_screen = null
		atlas.roads.campaign_world = null
	atlas.seed_input.value = data.seed
	var restored_calendar: float = data.calendar
	if data.version < 7:
		# The old calendar counted time within the season, separately from the clock.
		var season_day := floori(data.calendar / 24.)
		restored_calendar = atlas.SEASON_HOURS * data.weather.season + season_day * 24. + fposmod(data.clock + 10., 24.)
	atlas.calendar = restored_calendar
	atlas.season = data.weather.season
	atlas.regenerate()
	# Restore recorded road delays before constructing the dispatch schedule.
	atlas.roads.freight = null
	atlas.seed_input.value = data.input_seed
	atlas.climate.restore_snapshot(data.weather)
	atlas.hazards = hazards
	atlas.atmosphere_time = data.clock
	atlas.sync_hazard_areas()
	if data.has("traffic"): atlas.roads.restore_traffic(data.traffic)
	atlas.village_world = village
	atlas.roads.source_village = village
	atlas.farms = farms
	atlas.country_fauna = fauna
	atlas.rural_farms = rural
	atlas.roads.bind_freight(farms,data.clock+10.)
	if data.version >= 6: atlas.roads.restore_freight(data.freight)
	haul.setup(atlas.roads,atlas.road_atlas.layout,rural)
	haul.restore(loads,data.clock+10.)
	atlas.rural_haul = haul
	atlas.journal = journal
	atlas.sync_village_weather()
	atlas.roads.last_dispatch_day = data.last_dispatch.duplicate(true)
	atlas.roads.received = data.received.duplicate(true)
	atlas.calendar = restored_calendar
	atlas.apply_season()
	atlas.climate.advance(0., atlas.season, atlas.Almanac.term_at(restored_calendar))
	atlas.time = data.time
	if atlas.automatic != data.automatic:
		atlas.toggle_clock()
	if data.habitats: atlas.toggle_habitats()
	if data.overlay: atlas.toggle_overlay()
	if data.selected == -1:
		atlas.select_free_view()
	else:
		atlas.place_picker.select(data.selected)
	_assign(atlas, MAP_FIELDS, data.map)
	atlas.camera_update(0.0)
	atlas.update_reports()
	atlas.district_index = data.location
	atlas.travelled = data.travelled
	atlas.travel_ticks = data.ticks
	atlas.travel_paused = data.paused
	if data.version >= 6 and data.has("road_view"):
		var panel = atlas.road_atlas
		if panel.visible != data.road_view.visible: atlas.toggle_roads()
		panel.route_picker.select(data.road_view.route)
		panel.refresh(data.clock+10.,atlas.view_distance)
		if not panel.visible: panel.refresh_picker()
		panel.party_picker.select(data.road_view.party)
		panel.show_waybill(data.road_view.party)
	if data.version >= 6 and not data.country.is_empty():
		_restore_country(atlas,data.country)
	if not trip.is_empty():
		atlas.trip = trip.duplicate(true)
		atlas.arrival_index = atlas.scenario.cities.find(atlas.roads.sites[atlas.trip.destination])
		atlas.draw_itinerary(atlas.labels[atlas.district_index].position, atlas.labels[atlas.arrival_index].position)
		atlas.atlas_ui.hide()
		atlas.travel_ui.show()
		atlas.show_travel_progress()
	elif not data.town.is_empty():
		atlas.visit(data.location, data.town.receipt)
		var d = atlas.district
		if data.version >= 6: d.farmsteads.displayed = data.town.get("farm_plot",0)
		_assign(d, TOWN_FIELDS, data.town)
		if data.version >= 7: _assign(d, CAMERA_FIELDS, data.town)
		d.selection = _town_selection(atlas, data)
		if data.version < 7 and data.town.selection == LEGACY_WATERFALL_VIEW and d.selection == SANDBAR_VIEW and not d.on_foot:
			d.select_view(SANDBAR_VIEW)
		_restore_tracking(d,data.town)
		d.walker.position = data.town.foot
		d.viewpoint.select(d.viewpoint.get_item_index(d.selection) if d.selection >= 0 else -1)
		d.destination_picker.select(data.town.destination)
		d.road_panel.visible = data.town.route_menu
		d.refresh_quote()
		d.refresh_camera(0.0)
		var site: Array = atlas.scenario.cities[data.location]
		var point: Vector3 = atlas.relief.lonlat(site[1],site[2])
		var w: Dictionary = atlas.climate.sample_at(point.x,point.z)
		var local_hour := preload("res://atlas/map_geography.gd").local_hour(data.clock+10.,site[1])
		atlas.add_almanac(w,site[2],site[1])
		d.present(0.,w,atlas.SEASONS[atlas.season],atlas.SKIES[w.kind],local_hour)
	_restored = true
	return true

func _restore_country(atlas, state: Dictionary) -> void:
	var saved_focus: Vector3 = atlas.focus
	var origin := Land.unproject(Vector2(state.grid)*512.)
	atlas.focus = Vector3(origin.x,atlas.relief.elevation(origin.x,origin.y),origin.y)
	# The player can have travelled a long way from the floating origin. Opening
	# above the detail range avoids visiting farms there on the way to the walker.
	atlas.open_country(5.)
	atlas.focus = saved_focus
	var country = atlas.country
	# Reconstructing a camera is not another visit by a walker. This also
	# matters when the saved player has spent time inside a town above this view.
	country.active = false
	_assign(country,COUNTRY_FIELDS,state)
	if state.has_all(CAMERA_FIELDS): _assign(country,CAMERA_FIELDS,state)
	if country.sailing:
		country.build_boat()
		country.boat.show()
	if not state.road.is_empty():
		var line = atlas.roads.links[state.road.a][state.road.b]
		country.transport.watch(atlas.road_atlas.layout.routes[line.index],state.road.id)
	country.update_help()
	country.hud_timer = 0.
	atlas.present_country(0.)
	if not state.wildlife.is_empty():
		country.resume_wildlife(state.wildlife)
	country.active = true
