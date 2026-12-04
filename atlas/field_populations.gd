extends RefCounted

const Species = preload("res://atlas/field_species.gd")
const Chapters = preload("res://atlas/ecosystem_chapters.gd")
const ANIMALS = Species.Fauna.ANIMALS
const GLOBAL_POOLS := {
	"亚洲": {"woodland":["boar","macaque","chital","peafowl","tiger","dhole","gaur","sambar","langur","sloth_bear","amur_tiger","amur_leopard","siberian_roe","black_bear","sable"],
		"plain":["chital","peafowl","sparrow","quail","gaur"],
		"arid":["jerboa","gazelle","sandgrouse"],"highland":["pika","blue_sheep","yak","snowcock"],
		"shore":["egret","mallard","dragonfly","river_otter"],"fresh":["mallard","teal","river_otter"]},
	"欧洲": {"woodland":["roe","boar","tit"],"plain":["roe","starling","quail"],"arid":["sandgrouse"],
		"highland":["chamois"],"shore":["egret","goose","mallard"],"fresh":["goose","mallard"]},
	"非洲": {"woodland":["egret"],"plain":["zebra","wildebeest","buffalo","thomson_gazelle","lion","hyena","giraffe","cheetah","warthog","vulture","egret"],
		"arid":["meerkat","sandgrouse","thomson_gazelle"],
		"shore":["flamingo","egret"],"fresh":["flamingo"]},
	"马达加斯加岛": {"woodland":["lemur"],"plain":["lemur"],"arid":["lemur"],"shore":["egret","flamingo"]},
	"北美洲": {"woodland":["caribou","elk","wolf","raven","brown_bear","beaver"],
		"plain":["bison","pronghorn","prairie_dog","elk","coyote","wolf","vole"],
		"arid":["pronghorn","prairie_dog","cottontail","coyote","cactus_wren","gila_woodpecker","longnose_bat","whitewing_dove","elf_owl","harris_hawk"],
		"highland":["caribou","muskox","elk","wolf"],
		"shore":["mallard","bald_eagle","sea_otter","brown_bear","beaver","osprey"],"fresh":["mallard","sockeye","brown_bear","rainbow_trout","beaver"]},
	"南美洲": {"woodland":["macaw","howler","agouti","ocelot","jaguar","fruit_bat","peccary"],
		"plain":["capybara","guanaco","jaguar","jabiru","marsh_deer"],"arid":["guanaco"],
		"highland":["guanaco"],"shore":["capybara","flamingo","caiman","jabiru","jaguar","marsh_deer","giant_otter"],
		"fresh":["capybara","caiman","jabiru","pacu","giant_otter"]},
	"大洋洲": {"woodland":["cockatoo","kangaroo"],"plain":["kangaroo","emu","cockatoo"],
		"arid":["emu","wallaroo"],"highland":["wallaroo"],"shore":["cockatoo"]},
	"南极洲": {"shore":["adelie"]},
	"太平洋": {"sea":["tern","sardine","skipjack","kelp","urchin","sea_otter","sockeye","abalone","wolf_eel"]},
	"大西洋": {"sea":["tern","herring","skipjack"]},
	"印度洋": {"sea":["tern","skipjack"]},
	"北冰洋": {"sea":["arctic_cod","ringed_seal","polar_bear","bearded_seal"],"shore":["ringed_seal","polar_bear","arctic_fox","caribou","bearded_seal","little_auk","ptarmigan"],
		"plain":["caribou","arctic_fox","polar_bear","ptarmigan","little_auk"],"highland":["caribou","arctic_fox","ptarmigan"]},
	"南大洋": {"sea":["krill","petrel"]},
}
# Biomes each chapter species may occupy when a named site is nearby.
const CHAPTER_BIOMES := {
	"buffalo":["plain"], "wildebeest":["plain"], "zebra":["plain"], "thomson_gazelle":["plain","arid"],
	"lion":["plain"], "hyena":["plain","arid"],
	"gaur":["woodland","plain"], "chital":["woodland","plain"], 	"tiger":["woodland","plain"], "dhole":["woodland","plain"],
	"boar":["woodland","plain"], "amur_tiger":["woodland"], "amur_leopard":["woodland"], "siberian_roe":["woodland","plain"],
	"deer":["woodland","plain"], "bison":["plain","highland","woodland"], "elk":["plain","highland","woodland"],
	"wolf":["plain","woodland","highland"], "raven":["plain","woodland","highland"], "coyote":["plain","arid"],
	"sockeye":["fresh","sea"], "brown_bear":["shore","fresh","woodland","plain","highland"], "bald_eagle":["shore","fresh"],
	"gull":["shore","sea"], "agouti":["woodland"], "howler":["woodland"], "ocelot":["woodland"],
	"macaw":["woodland"], "capybara":["shore","fresh","plain"], "jaguar":["shore","woodland","plain"],
	"caiman":["shore","fresh"], "jabiru":["shore","fresh"], "kelp":["sea"], "urchin":["sea"],
	"sea_otter":["sea","shore"], "tern":["sea","shore"], "ringed_seal":["sea","shore"],
	"polar_bear":["shore","plain","sea"], "arctic_fox":["plain","shore","highland"],
	"caribou":["plain","highland","shore"], "arctic_cod":["sea"],
	"longnose_bat":["arid"], "cottontail":["arid"], "cactus_wren":["arid"], "gila_woodpecker":["arid"],
	"giraffe":["plain","woodland"],
	"cheetah":["plain","arid"],
	"warthog":["plain","arid"],
	"vulture":["plain","arid","shore"],
	"sambar":["woodland"],
	"langur":["woodland"],
	"sloth_bear":["woodland","plain"],
	"black_bear":["woodland"],
	"sable":["woodland"],
	"river_otter":["shore","fresh"],
	"vole":["plain","shore"],
	"beaver":["shore","fresh","woodland"],
	"rainbow_trout":["fresh"],
	"osprey":["shore","fresh"],
	"fruit_bat":["woodland"],
	"peccary":["woodland"],
	"marsh_deer":["shore","plain","fresh"],
	"giant_otter":["shore","fresh"],
	"pacu":["fresh","shore"],
	"abalone":["sea"],
	"wolf_eel":["sea"],
	"bearded_seal":["sea","shore"],
	"little_auk":["shore","plain"],
	"ptarmigan":["plain","highland","shore"],
	"whitewing_dove":["arid"],
	"elf_owl":["arid"],
	"harris_hawk":["arid","plain"],
}
# These coarse ranges combine with terrain and the geographic region grid.
const RANGES := {
	"chital":Rect2(67,5,26,25), "peafowl":Rect2(60,5,35,29), "macaque":Rect2(65,5,77,38),
	"yak":Rect2(76,26,28,18), "snowcock":Rect2(69,26,36,16), "blue_sheep":Rect2(70,25,40,19),
	"gazelle":Rect2(38,23,76,28), "jerboa":Rect2(20,20,102,36),
	"muntjac":Rect2(90,17,35,19), "lemur":Rect2(43,-26,6,8),
	"zebra":Rect2(14,-35,29,45), "wildebeest":Rect2(13,-35,29,37), "meerkat":Rect2(12,-35,22,21),
	"buffalo":Rect2(12,-15,38,20), "thomson_gazelle":Rect2(28,-10,18,18),
	"lion":Rect2(12,-35,40,45), "hyena":Rect2(12,-35,42,42),
	"gaur":Rect2(72,8,28,22), "tiger":Rect2(72,8,40,28), "dhole":Rect2(70,5,45,32),
	"amur_tiger":Rect2(128,40,10,10), "amur_leopard":Rect2(128,40,10,10), "siberian_roe":Rect2(120,38,22,16),
	"bison":Rect2(-133,24,57,41), "pronghorn":Rect2(-127,18,30,38), "prairie_dog":Rect2(-115,21,24,34),
	"elk":Rect2(-125,35,40,25), "wolf":Rect2(-125,35,45,30), "raven":Rect2(-125,35,45,30),
	"coyote":Rect2(-125,25,45,35), "brown_bear":Rect2(-170,44,70,30), "bald_eagle":Rect2(-170,45,45,25),
	"sockeye":Rect2(-170,52,30,16),
	"caribou":Rect2(-172,46,119,37), "muskox":Rect2(-169,57,147,27),
	"macaw":Rect2(-81,-21,35,33), "guanaco":Rect2(-78,-56,17,49), "capybara":Rect2(-82,-40,49,52),
	"agouti":Rect2(-85,5,15,12), "howler":Rect2(-85,5,15,12), "ocelot":Rect2(-85,5,18,14),
	"jaguar":Rect2(-75,-25,30,30), "caiman":Rect2(-70,-25,25,25), "jabiru":Rect2(-70,-25,25,25),
	"kelp":Rect2(-125,32,10,10), "urchin":Rect2(-125,32,10,10), "sea_otter":Rect2(-125,32,12,12),
	"ringed_seal":Rect2(-30,72,80,18), "polar_bear":Rect2(-30,72,80,18), "arctic_fox":Rect2(-30,72,80,18),
	"longnose_bat":Rect2(-115,30,12,8), "cottontail":Rect2(-115,30,12,8),
	"cactus_wren":Rect2(-115,30,12,8), "gila_woodpecker":Rect2(-115,30,12,8),
	"kangaroo":Rect2(137,-44,18,32), "cockatoo":Rect2(129,-44,26,34), "emu":Rect2(112,-40,43,30),
	"wallaroo":Rect2(112,-39,43,28), "herring":Rect2(-83,33,116,40), "skipjack":Rect2(-180,-42,360,84),
	"arctic_cod":Rect2(-180,59,360,31), "sardine":Rect2(-147,15,40,42), "adelie":Rect2(-180,-78,360,24),
	"giraffe":Rect2(28,-10,20,20), "cheetah":Rect2(14,-35,40,45), "warthog":Rect2(12,-35,40,45),
	"vulture":Rect2(12,-35,45,45), "sambar":Rect2(72,8,40,28), "langur":Rect2(72,8,40,28),
	"sloth_bear":Rect2(70,8,40,28), "black_bear":Rect2(120,38,22,16), "sable":Rect2(120,38,22,16),
	"river_otter":Rect2(120,38,22,16), "vole":Rect2(-125,35,45,30), "beaver":Rect2(-125,35,45,30),
	"rainbow_trout":Rect2(-170,52,30,16), "osprey":Rect2(-170,45,45,25), "fruit_bat":Rect2(-85,5,15,12),
	"peccary":Rect2(-85,5,18,14), "marsh_deer":Rect2(-70,-25,25,25), "giant_otter":Rect2(-70,-25,25,25),
	"pacu":Rect2(-70,-25,25,25), "abalone":Rect2(-125,32,10,10), "wolf_eel":Rect2(-125,32,10,10),
	"bearded_seal":Rect2(-30,72,80,18), "little_auk":Rect2(-30,72,80,18), "ptarmigan":Rect2(-30,72,80,18),
	"whitewing_dove":Rect2(-115,30,12,8), "elf_owl":Rect2(-115,30,12,8), "harris_hawk":Rect2(-115,30,12,8),
	"gull":Rect2(-180,-70,360,140), "tern":Rect2(-180,-70,360,140),
}

static func fits_biome(id:String, biome:String) -> bool:
	var allowed: Array = CHAPTER_BIOMES.get(id, [])
	if not allowed.is_empty():
		return allowed.has(biome)
	var form:String = str(ANIMALS.get(id, {}).get("form", ""))
	if form in ["fish", "shrimp", "seal", "otter", "crocodilian", "flora"]:
		return biome in ["sea", "fresh", "shore"]
	return biome not in ["sea"]

static func global_pool(region:String, island:String, lonlat:Vector2, biome:String) -> Array:
	var chapter := Chapters.site_near(lonlat, 3.0)
	if not chapter.is_empty():
		# Chapter cast is authoritative at the named site; do not drop listed
		# species solely because a coarse continental RANGES box misses the pin.
		var focused: Array = []
		for id in chapter.species:
			if fits_biome(id, biome):
				focused.append(id)
		if not focused.is_empty():
			return focused
	if biome != "sea":
		if GLOBAL_POOLS.has(island): region = island
		if island in ["夏威夷岛","北岛","南岛","新几内亚岛","古巴岛"] and biome not in ["shore","fresh"]:
			return []
	var result: Array = []
	for id in GLOBAL_POOLS.get(region,{}).get(biome,[]):
		if in_range(id,lonlat): result.append(id)
	return result

static func in_range(id:String,lonlat:Vector2) -> bool:
	return not RANGES.has(id) or RANGES[id].has_point(lonlat)

static func habitat(ground, spot:Vector2) -> String:
	var biome:String = ground.habitat_at(spot.x,spot.y)
	if biome == "water":
		return "sea" if ground.has_method("is_marine") and ground.is_marine(spot.x,spot.y) else "fresh"
	return biome

static func place(parent:Node3D, ground, id:String, anchor:Vector2, biome:String,
		rng:RandomNumberGenerator, available:Callable) -> Array[Dictionary]:
	var profile:Dictionary = ANIMALS.get(id,{})
	var size:Vector2i = profile.get("size",Vector2i.ONE)
	var count := rng.randi_range(size.x,size.y)
	var spacing:float = profile.get("spacing",0.)
	var phase := rng.randf()*TAU
	var form:String = str(profile.get("form",""))
	var air:bool = form in ["bird","existing_flyer"]
	var aquatic := form in ["fish","shrimp","seal","otter","crocodilian","flora"]
	var water := biome in ["fresh","sea"] or (aquatic and biome == "shore" and id in ["sea_otter","caiman","ringed_seal"])
	var origin := Vector2(parent.position.x,parent.position.z)
	var homes: Array[Vector3] = []
	var spread := 0.
	for i in count:
		var offset := Vector2.from_angle(phase+i*2.399963)*spacing*sqrt(float(i))
		var local := anchor+offset
		# Keep the formation on the same stretch of terrain, including narrow banks.
		while offset.length_squared()>.0025 and (not available.call(local) or habitat(ground,origin+local)!=biome):
			offset *= .64
			local = anchor+offset
		if not available.call(local) or habitat(ground,origin+local)!=biome:
			continue
		var p := origin+local
		var y:float = ground.water_height_at(p.x,p.y) if water else ground.height_at(p.x,p.y)
		var home := Vector3(local.x,y,local.y)
		if homes.any(func(other:Vector3): return Vector2(other.x-home.x,other.z-home.z).length_squared()<spacing*spacing*.1225):
			continue
		homes.append(home)
		spread = maxf(spread,offset.length())
	if homes.size()<size.x:
		return []
	var records: Array[Dictionary] = []
	for i in homes.size():
		var record := Species.spawn(parent,id,homes[i],phase)
		record.population = homes.size() if not profile.is_empty() else 0
		record.spread = spread
		record.biome = biome
		record.member_phase = rng.randf()*TAU
		record.swim_radius = .75 if water else 0.
		record.body.scale *= rng.randf_range(.88,1.10) if homes.size()>1 else 1.
		if not water and not air and size.y>=6 and i>1 and i%4==0:
			record.body.scale *= .74
		records.append(record)
	return records

static func present(parent:Node3D, ground, records:Array[Dictionary], elapsed:float,
		term:int, hour:float, rain:float, camera:Camera3D, available:Callable) -> void:
	var origin := Vector2(parent.position.x,parent.position.z)
	var eye := Vector2.INF
	if camera != null: eye = Vector2(camera.position.x,camera.position.z)
	for record in records:
		if record.get("dead", false):
			if record.get("body", null):
				record.body.visible = false
			continue
		var home:Vector3 = record.home
		var home_xz := Vector2(home.x,home.z)
		if camera != null and eye.distance_squared_to(origin+home_xz)>320.*320.:
			record.body.visible = Species.in_season(record.id,term)
			continue
		Species.animate(record,elapsed,term,hour,rain)
		var body:Node3D = record.body
		var moved := Vector2(body.position.x,body.position.z)
		if moved.is_equal_approx(home_xz): continue
		var point := origin+moved
		if not available.call(moved) or habitat(ground,point)!=record.biome:
			body.position.x = home.x
			body.position.z = home.z
		elif record.biome not in ["sea","fresh"]:
			body.position.y += float(ground.height_at(point.x,point.y))-home.y
