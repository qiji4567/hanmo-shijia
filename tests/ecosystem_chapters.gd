extends SceneTree

const Chapters = preload("res://atlas/ecosystem_chapters.gd")
const Populations = preload("res://atlas/field_populations.gd")
const Species = preload("res://atlas/field_species.gd")
const Geography = preload("res://atlas/planet_geography.gd")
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
		check(site.species.size() >= 4, "Chapter needs a food-web slice: "+site.name)
		for id in site.species:
			check(Species.ENTRIES.has(id), "Missing observation entry for "+id)
			check(Species.Fauna.ANIMALS.has(id), "Missing fauna profile for "+id)
			var note:Dictionary = Chapters.note_for(id)
			check(not note.is_empty() and note.has("food") and note.has("group"),
				"Chapter species needs food and group notes: "+id)
			var biomes:Array = Populations.CHAPTER_BIOMES.get(id, [])
			check(not biomes.is_empty(), "Chapter species needs biome tags: "+id)
		var near:Dictionary = Chapters.site_near(site.position, 0.5)
		check(near.get("id","") == site.id, "site_near failed for "+site.name)
		var pool:Array = Populations.global_pool("非洲" if site.id=="serengeti" else "亚洲", "", site.position, biomes_for(site)[0])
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
	for id in ["buffalo", "lion", "hyena", "zebra", "wildebeest"]:
		check(id in serengeti_pool, "Serengeti plain pool lacks "+id)
	if not failed:
		print("PASS ten ecosystem chapters, globe places, observation notes and chapter fauna pools")
	quit(int(failed))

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
