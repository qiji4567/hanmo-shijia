extends SceneTree

const Census = preload("res://atlas/census.gd")
const Places = preload("res://atlas/settlement_catalog.gd")
var failed := false

func check(ok:bool, message:String) -> void:
	if not ok:
		failed = true
		printerr(message)

func _initialize() -> void: call_deferred("run")

func run() -> void:
	check(Census.people_at(Places.Rank.CAPITAL) >= 80000000, "Luoyang registered population must start at 80 million")
	check(Census.households_at(Places.Rank.VILLAGE) >= 100, "Villages must register hundreds of households")
	check(is_equal_approx(Census.nation_km2(), 1000000.), "The nation must top out at one million square kilometres")
	check(Census.realm_km2(Places.Rank.CAPITAL, "洛阳") < Census.nation_km2(), "The capital must stay smaller than the nation")
	var last_realm := 0.
	for rank in 7:
		var realm := Census.realm_km2(rank)
		check(realm > last_realm, "Jurisdiction must increase with rank")
		if last_realm > 0.:
			var step:float = realm / last_realm
			check(step >= 1.45 and step <= 2.15, "Each rank must step up by a similar jurisdiction ratio")
		last_realm = realm
	var nation_step:float = Census.nation_km2() / last_realm
	check(nation_step >= 1.45 and nation_step <= 2.15, "The nation must step up from the capital by a similar ratio")
	var same_rank := {}
	var rank_min := [INF, INF, INF, INF, INF, INF, INF]
	var rank_max := [0., 0., 0., 0., 0., 0., 0.]
	for place in Places.CITIES:
		var area := Census.realm_km2(place[3], place[0])
		rank_min[place[3]] = minf(rank_min[place[3]], area)
		rank_max[place[3]] = maxf(rank_max[place[3]], area)
		if not same_rank.has(place[3]):
			same_rank[place[3]] = []
		same_rank[place[3]].append(area)
	for rank in 7:
		if rank_max[rank] > 0.:
			check(rank_max[rank] / rank_min[rank] <= 1.15, "Same-rank places must stay close in area")
		if rank > 0 and rank_min[rank] < INF:
			check(rank_min[rank] > rank_max[rank - 1], "A higher rank must stay larger than every place below it")
	check(rank_max[Places.Rank.CAPITAL] < Census.nation_km2(), "Every capital must stay smaller than the nation")
	for rank in same_rank:
		var areas:Array = same_rank[rank]
		for i in areas.size():
			for j in range(i + 1, areas.size()):
				check(areas[i] != areas[j], "Same-rank places must not share an identical jurisdiction")
	check(Census.meal_name(7.0) == "早饭" and Census.meal_name(12.0) == "午饭" and Census.meal_name(18.0) == "晚饭",
		"Meal windows must cover breakfast, lunch and supper")
	check(Census.meal_name(10.0).is_empty(), "Mid-morning is not a meal window")
	var atlas = load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.jump(0)
	atlas.update_reports()
	check(atlas.place_picker.get_item_text(0).contains("国家"), "National picker must show the nation")
	check(atlas.status.text.contains("国家 · 汉") and atlas.status.text.contains("百万平方公里"),
		"National overview must show the nation's jurisdiction")
	for i in atlas.scenario.cities.size():
		if atlas.scenario.cities[i][0] == "洛阳":
			atlas.visit(i)
			break
	check(atlas.district != null and atlas.district.crowd_field != null, "Luoyang must spawn the street crowd field")
	check(atlas.district.crowd_field.mesh_near.multimesh.instance_count >= 900, "Capital streets must keep a large near crowd")
	atlas.district.present(.016, {"cloud":.2,"fog":.05,"precip":0.,"temp":18.,"snow":0.,"wetness":.2,"humidity":.5}, "春", "晴", 12.0)
	check(atlas.district.caption.text.contains("8000 万") or atlas.district.caption.text.contains("在籍"),
		"Street caption must show the registered census")
	check(atlas.district.caption.text.contains("百万平方公里"), "Street caption must show Luoyang jurisdiction")
	check(atlas.district.caption.text.contains("午饭"), "Noon street caption must show the lunch meal")
	atlas.visit(24)
	atlas.start_short_ride()
	check(atlas.ride != null, "Short ride must open")
	atlas.ride.set_gait("canter")
	check(atlas.ride.gait_name == "canter" and atlas.ride.status.text.contains("疾驰"),
		"Ride gait keys must switch the mount into a canter")
	check(atlas.ride.grazers.size() > 0, "The ride corridor must place grazing animals")
	if not failed: print("PASS census scale, meal windows, street crowds and ride gaits")
	quit(1 if failed else 0)
