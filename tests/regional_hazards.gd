extends SceneTree

const Hazards = preload("res://atlas/regional_hazards.gd")
const Relief = preload("res://atlas/relief.gd")
const Cities = preload("res://atlas/settlement_catalog.gd").CITIES

class ClimateFixture:
	var conditions := {"wetness":.9, "humidity":.9, "snow":0., "temp":25., "kind":2, "precip":.8, "wind":Vector2(7.,0.)}
	func sample_at(_x: float, _z: float) -> Dictionary: return conditions

func _initialize(): call_deferred("run")

func run():
	var relief := Relief.new()
	relief.hydro = FileAccess.get_file_as_bytes("res://atlas/hydro.bin")
	relief.source_heights = FileAccess.get_file_as_bytes("res://atlas/elevation_i16.bin")
	var model := Hazards.new()
	var replay := Hazards.new()
	model.setup(relief, Cities, 190)
	replay.setup(relief, Cities, 190)
	var fixture := ClimateFixture.new()
	model.advance(12, 1, fixture)
	assert(not model.active().is_empty())
	var snapshot := model.snapshot()
	assert(replay.restore(snapshot, 12))
	var first: Dictionary = model.active()[0]
	assert(model.active_at(first.position).has(first) and not model.active_at(first.position + Vector2(8.,8.)).has(first))
	for stem in ["洛阳", "汉中"]:
		assert(model.stations[stem].terrain != "" and model.stations[stem].altitude >= 0)
	assert(Hazards.landscape(relief, Vector2(65,12)).terrain == "海面")
	var seen := {}
	var ended_by_weather := false
	var at_quake_hour: Array = []
	for h in range(13, 290):
		if h == 85:
			fixture.conditions.merge({"temp":28., "humidity":.30, "precip":0., "kind":0, "wetness":.02}, true)
		if h == 205:
			fixture.conditions.merge({"temp":-3., "humidity":.90, "precip":.9, "kind":4, "snow":.82, "wetness":.7}, true)
		var season := 3 if h >= 205 else 1
		model.advance(h, season, fixture)
		replay.advance(h, season, fixture)
		# On the expanded map, newer disasters can evict an earlier event
		# from the bounded journal. Compare both runs at the same hour.
		if h == 223: at_quake_hour = model.active().duplicate(true)
		for past in model.recent():
			if past.end - past.start < Hazards.DURATION[past.kind] * past.severity: ended_by_weather = true
		for event in model.active():
			seen[event.kind] = true
			var station: Dictionary = model.stations[event.place]
			if event.kind == "landslide": assert(station.steep)
			if event.kind == "flood": assert(station.floodplain)
			if event.kind == "locust": assert(station.waterside and station.fields)
	assert(seen.has_all(Hazards.NAMES.keys()), str(seen.keys()))
	assert(model.snapshot() == replay.snapshot() and model.recent().size() <= Hazards.HISTORY_LIMIT)
	var previous_end := model.hour
	for event in model.recent():
		assert(event.end <= previous_end)
		previous_end = event.end
	assert(ended_by_weather)
	var before := model.snapshot()
	model.advance(model.hour, 3, fixture)
	assert(model.snapshot() == before and replay.restore(before, before.hour))
	var corrupt := before.duplicate(true)
	corrupt.progress["洛阳"].load.drought = NAN
	assert(not model.restore(corrupt, before.hour) and model.snapshot() == before)
	corrupt = before.duplicate(true)
	corrupt.active[0].position += Vector2.ONE
	assert(not model.restore(corrupt, before.hour) and model.snapshot() == before)
	assert(not model.restore(before, before.hour + 1))
	# Same earthquake on the same clock, including when an older save begins
	# tracking hazards partway through the year, in completely different weather.
	var migrated := Hazards.new()
	migrated.setup(relief, Cities, 190, 222)
	fixture.conditions.merge({"temp":18., "humidity":.5, "precip":0., "kind":0, "snow":0., "wetness":.4}, true)
	migrated.advance(223, 0, fixture)
	var quake: Dictionary = migrated.active()[0]
	assert(quake.kind == "quake" and quake.place == "南海")
	assert(at_quake_hour.has(quake))
	print("PASS seven local hazards, terrain and weather conditions, recession, seismic independence, bounded history and save replay")
	quit()
