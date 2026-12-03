extends RefCounted

const Species = preload("res://atlas/field_species.gd")
const ANIMALS = Species.Fauna.ANIMALS
const GLOBAL_POOLS := {
	"亚洲": {"woodland":["boar","macaque","chital","peafowl"],"plain":["chital","peafowl","sparrow","quail"],
		"arid":["jerboa","gazelle","sandgrouse"],"highland":["pika","blue_sheep","yak","snowcock"],
		"shore":["egret","mallard","dragonfly"],"fresh":["mallard","teal"]},
	"欧洲": {"woodland":["roe","boar","tit"],"plain":["roe","starling","quail"],"arid":["sandgrouse"],
		"highland":["chamois"],"shore":["egret","goose","mallard"],"fresh":["goose","mallard"]},
	"非洲": {"woodland":["egret"],"plain":["zebra","wildebeest","egret"],"arid":["meerkat","sandgrouse"],
		"shore":["flamingo","egret"],"fresh":["flamingo"]},
	"马达加斯加岛": {"woodland":["lemur"],"plain":["lemur"],"arid":["lemur"],"shore":["egret","flamingo"]},
	"北美洲": {"woodland":["caribou"],"plain":["bison","pronghorn","prairie_dog"],
		"arid":["pronghorn","prairie_dog"],"highland":["caribou","muskox"],"shore":["mallard"],"fresh":["mallard"]},
	"南美洲": {"woodland":["macaw"],"plain":["capybara","guanaco"],"arid":["guanaco"],
		"highland":["guanaco"],"shore":["capybara","flamingo"]},
	"大洋洲": {"woodland":["cockatoo","kangaroo"],"plain":["kangaroo","emu","cockatoo"],
		"arid":["emu","wallaroo"],"highland":["wallaroo"],"shore":["cockatoo"]},
	"南极洲": {"shore":["adelie"]},
	"太平洋": {"sea":["tern","sardine","skipjack"]},
	"大西洋": {"sea":["tern","herring","skipjack"]},
	"印度洋": {"sea":["tern","skipjack"]},
	"北冰洋": {"sea":["arctic_cod"]},
	"南大洋": {"sea":["krill","petrel"]},
}
# These coarse ranges combine with terrain and the geographic region grid.
const RANGES := {
	"chital":Rect2(67,5,26,25), "peafowl":Rect2(60,5,35,29), "macaque":Rect2(65,5,77,38),
	"yak":Rect2(76,26,28,18), "snowcock":Rect2(69,26,36,16), "blue_sheep":Rect2(70,25,40,19),
	"gazelle":Rect2(38,23,76,28), "jerboa":Rect2(20,20,102,36),
	"muntjac":Rect2(90,17,35,19), "lemur":Rect2(43,-26,6,8),
	"zebra":Rect2(14,-35,29,45), "wildebeest":Rect2(13,-35,29,37), "meerkat":Rect2(12,-35,22,21),
	"bison":Rect2(-133,24,57,41), "pronghorn":Rect2(-127,18,30,38), "prairie_dog":Rect2(-115,21,24,34),
	"caribou":Rect2(-172,46,119,37), "muskox":Rect2(-169,57,147,27),
	"macaw":Rect2(-81,-21,35,33), "guanaco":Rect2(-78,-56,17,49), "capybara":Rect2(-82,-40,49,52),
	"kangaroo":Rect2(137,-44,18,32), "cockatoo":Rect2(129,-44,26,34), "emu":Rect2(112,-40,43,30),
	"wallaroo":Rect2(112,-39,43,28), "herring":Rect2(-83,33,116,40), "skipjack":Rect2(-180,-42,360,84),
	"arctic_cod":Rect2(-180,59,360,31), "sardine":Rect2(-147,15,40,42), "adelie":Rect2(-180,-78,360,24),
}

static func global_pool(region:String, island:String, lonlat:Vector2, biome:String) -> Array:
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
	var air:bool = profile.get("form","") in ["bird","existing_flyer"]
	var water := biome in ["fresh","sea"]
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
