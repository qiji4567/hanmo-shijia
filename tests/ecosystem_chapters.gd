extends SceneTree

const Chapters = preload("res://atlas/ecosystem_chapters.gd")
const Populations = preload("res://atlas/field_populations.gd")
const Species = preload("res://atlas/field_species.gd")
const Geography = preload("res://atlas/planet_geography.gd")
const EcologySim = preload("res://atlas/ecosystem_sim.gd")
var failed := false

func check(ok:bool, reason:String) -> void:
	if not ok:
		failed = true
		printerr(reason)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	check(Chapters.SITES.size() == 10, "Design document lists ten ecosystem chapters")
	var place_names := {}
	for entry in Geography.PLACES:
		place_names[entry.name] = entry
	for site in Chapters.SITES:
		check(place_names.has(site.place), "Missing globe destination for "+site.name)
		check(place_names[site.place].kind == "生境", "Globe place should remain a habitat destination: "+site.place)
		check(site.species.size() >= 6, "Chapter cast should expand beyond the first slice: "+site.name)
		for id in site.species:
			check(Species.ENTRIES.has(id), "Missing observation entry for "+id)
			check(Species.Fauna.ANIMALS.has(id), "Missing fauna profile for "+id)
			var note:Dictionary = Chapters.note_for(id)
			check(not note.is_empty() and note.has("food") and note.has("group"),
				"Chapter species needs food and group notes: "+id)
			var biomes:Array = Populations.CHAPTER_BIOMES.get(id, [])
			check(not biomes.is_empty(), "Chapter species needs biome tags: "+id)
			check(Populations.RANGES.has(id) or id in ["deer", "boar"],
				"Chapter species needs range: "+id)
		var near:Dictionary = Chapters.site_near(site.position, 0.5)
		check(near.get("id","") == site.id, "site_near failed for "+site.name)
		var region := region_for(site)
		var pool:Array = Populations.global_pool(region, "", site.position, biomes_for(site)[0])
		var hit := false
		for id in site.species:
			if id in pool:
				hit = true
				break
		check(hit, "Chapter pool should prefer local species at "+site.name+": "+str(pool))
		var lines := Chapters.observation_lines(site.species[0], 10)
		check(lines.contains("食物关系") and lines.contains("群体关系"), "Observation text incomplete for "+site.species[0])
	var field_names := {}
	for region in preload("res://atlas/field_sites.gd").REGIONS:
		field_names[region[0]] = true
	check(field_names.has("东北虎豹林区"), "Chinese field itinerary should include the Northeast tiger park stop")
	var ne := Chapters.site_by_place("东北虎豹林区")
	check(not ne.is_empty() and "amur_tiger" in ne.species, "Northeast chapter should list Amur tiger")
	var serengeti_pool := Populations.global_pool("非洲", "", Vector2(34.83, -2.33), "plain")
	for id in ["buffalo", "lion", "hyena", "zebra", "wildebeest", "giraffe", "cheetah", "warthog", "vulture"]:
		check(id in serengeti_pool, "Serengeti plain pool lacks "+id)
	check_ecology_sim()
	check_chapter_cast_pools()
	check_chapter_pool_rotation()
	await check_kanha_stays_global()
	if not failed:
		print("PASS ten ecosystem chapters, expanded casts, ecology sim and chapter fauna pools")
	quit(int(failed))

func check_chapter_cast_pools() -> void:
	var yellowstone := Chapters.site_by_place("黄石河谷")
	var ys_pool: Array = Populations.global_pool("北美洲", "", yellowstone.position, "plain")
	check("brown_bear" in ys_pool, "Yellowstone plain pool should keep listed brown_bear")
	var svalbard := Chapters.site_by_place("斯瓦尔巴峡湾")
	var sv_pool: Array = Populations.global_pool("欧洲", "", svalbard.position, "plain")
	check("caribou" in sv_pool, "Svalbard pool should keep listed caribou despite North-American range box")
	for id in yellowstone.species:
		if Populations.fits_biome(id, "plain"):
			check(id in ys_pool, "Yellowstone cast member missing from plain pool: "+id)
	var katmai := Chapters.site_by_place("布鲁克斯鲑鱼河")
	var bear_ys := Chapters.season_hint("brown_bear", 12, yellowstone)
	var bear_km := Chapters.season_hint("brown_bear", 12, katmai)
	check(bear_ys != "" and bear_km != "" and bear_ys != bear_km,
		"Shared species must use the visited chapter's phenology, not the first cast match")
	check(Chapters.season_hint("brown_bear", 12) == "",
		"Ambiguous phenology without a site must stay blank")
	for id in ["amur_tiger", "amur_leopard", "siberian_roe", "deer", "black_bear", "sable", "river_otter", "boar"]:
		check(id in Species.POOLS.woodland, "Northeast field woodland pool needs "+id)

func region_for(site:Dictionary) -> String:
	match str(site.id):
		"serengeti":
			return "非洲"
		"kanha", "ne_tiger":
			return "亚洲"
		"yellowstone", "katmai", "monterey", "saguaro":
			return "北美洲"
		"barro", "pantanal":
			return "南美洲"
		"svalbard":
			return "欧洲"
	return "亚洲"

func check_ecology_sim() -> void:
	var wind_fail:Dictionary = EcologySim.simulate_waterside(11, true, false)
	check(wind_fail.stage == "fail" or wind_fail.success == false, "Wind to prey should often abort the hunt")
	check(float(wind_fail.energy_spent) >= 0.0, "Failed approaches still track spent energy")
	var kill:Dictionary = EcologySim.simulate_waterside(3, false, false)
	check(kill.balanced, "Population ledger must balance begin+births+in-deaths-out")
	if kill.success:
		check(int(kill.deaths) >= 1 and int(kill.carcasses) >= 1, "Successful kill registers carcass and death")
		check(str(kill.owner) in ["lion", "hyena"], "Contest should assign carcass owner")
	var lion_keeps:Dictionary = EcologySim.simulate_waterside(3, false, true)
	if lion_keeps.success:
		check(str(lion_keeps.owner) == "lion", "Without hyenas contest should leave ownership with lion")
	var sim = EcologySim.new()
	sim.reset({"id":"serengeti","species":["buffalo","lion"]}, 1)
	sim.ensure_ledger("buffalo", 10)
	sim.ledger.buffalo.births = 2
	sim.ledger.buffalo.deaths = 1
	sim.ledger.buffalo.emigrated = 1
	sim._balance_ledger()
	check(int(sim.ledger.buffalo.end) == 10, "Ledger end equals begin+births-deaths-emigrated")
	# Hour slots must be discrete: many fractional hours in the same clock hour advance once.
	sim.reset({"id":"serengeti","species":["buffalo","lion","hyena"]}, 9)
	sim.habitat.cover = 0.55
	var body := Node3D.new()
	var records: Array = [{"id":"lion","body":body,"condition":1.0,"energy":1.0,"age_stage":"adult"},
		{"id":"buffalo","body":body,"condition":0.5,"energy":1.0,"age_stage":"juvenile","dead":false}]
	sim.tick(records, 18.1, 10, 0.016)
	var stage_after_first = str(sim.hunt.get("stage", ""))
	sim.tick(records, 18.7, 10, 0.016)
	check(str(sim.hunt.get("stage", "")) == stage_after_first,
		"Fractional hours inside the same clock hour must not advance hunt stages")
	sim.tick(records, 19.0, 10, 0.016)
	if stage_after_first != "":
		check(str(sim.hunt.get("stage", "")) != stage_after_first,
			"Crossing into the next clock hour should advance the hunt")
	body.free()
	# Freed quarry must abort rather than killing another buffalo.
	var orphan = EcologySim.new()
	orphan.reset({"id":"serengeti","species":["buffalo","lion"]}, 4)
	orphan.habitat.cover = 0.7
	var hunter_body := Node3D.new()
	var live_prey := Node3D.new()
	var gone_prey := Node3D.new()
	var orphan_records: Array = [
		{"id":"lion","body":hunter_body,"condition":1.0,"energy":1.0,"age_stage":"adult","population":1},
		{"id":"buffalo","body":gone_prey,"condition":0.4,"energy":1.0,"age_stage":"juvenile","population":2},
		{"id":"buffalo","body":live_prey,"condition":1.0,"energy":1.0,"age_stage":"adult","population":2},
	]
	orphan._try_start_hunt(orphan_records, 18.0)
	gone_prey.free()
	orphan._advance_hunt(orphan_records, 19.0)
	check(str(orphan.hunt.get("stage", "")) == "fail", "Hunt must fail when quarry body was freed")
	check(not orphan_records[2].get("dead", false), "Surviving buffalo must not be killed as a substitute")
	hunter_body.free()
	live_prey.free()

func check_chapter_pool_rotation() -> void:
	var saguaro := Chapters.site_by_place("萨瓜罗仙人掌林")
	var pool:Array = Populations.global_pool("北美洲", "", saguaro.position, "arid")
	check(pool.size() >= 4, "Saguaro arid pool should expose the chapter cast")
	var seen := {}
	for key_index in 6:
		var cursor := absi(key_index + key_index * 3)
		for step in mini(4, pool.size()):
			seen[pool[(cursor + step) % pool.size()]] = true
	for id in saguaro.species:
		if Populations.fits_biome(id, "arid"):
			check(seen.has(id), "Chunk rotation should eventually select "+id)

func check_kanha_stays_global() -> void:
	var atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	for i in 8:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_WHEEL_DOWN
		event.position = root.get_visible_rect().size * 0.5
		event.global_position = event.position
		event.pressed = true
		root.push_input(event, true)
		atlas._process(.2)
	var globe = atlas.planet
	check(globe != null, "Globe must open before Kanha landing")
	if globe == null:
		atlas.free()
		return
	for i in globe.menu.item_count:
		if globe.menu.get_item_text(i) == "卡纳季风林":
			globe.menu.select(i)
			globe.menu.item_selected.emit(i)
			break
	for node in globe.find_children("*", "Button", true, false):
		if node.text == "进入此地":
			node.pressed.emit()
			break
	await process_frame
	var country = atlas.country
	check(country != null and atlas.global_ground, "Kanha must land on global terrain")
	if country == null or not atlas.global_ground:
		atlas.free()
		return
	var before:Vector2 = country.target
	country.move_target(before + Vector2(12., -8.))
	await process_frame
	check(atlas.global_ground and atlas.country == country,
		"Walking near Kanha must keep global chapter terrain")
	atlas.free()
	await process_frame

func biomes_for(site:Dictionary) -> Array:
	match str(site.id):
		"serengeti", "yellowstone":
			return ["plain"]
		"kanha", "ne_tiger", "barro":
			return ["woodland"]
		"katmai":
			return ["fresh", "shore"]
		"pantanal":
			return ["shore", "fresh"]
		"monterey":
			return ["sea"]
		"svalbard":
			return ["shore", "plain"]
		"saguaro":
			return ["arid"]
	return ["plain"]
