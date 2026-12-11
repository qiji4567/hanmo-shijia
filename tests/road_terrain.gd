extends SceneTree

const Layout = preload("res://atlas/road_layout.gd")
const Relief = preload("res://atlas/relief.gd")
const Book = preload("res://atlas/post_roads.gd")

func _initialize() -> void:
	call_deferred("run")

func relief_along(points: PackedVector2Array, terrain: Relief) -> float:
	var total := 0.
	var last := terrain.road_metres_at(points[0].x,points[0].y)
	for i in range(1,points.size()):
		var steps := maxi(1,ceili(points[i-1].distance_to(points[i])/.04))
		for j in range(1,steps+1):
			var p := points[i-1].lerp(points[i],float(j)/steps)
			var h := terrain.road_metres_at(p.x,p.y)
			total += absf(last-h)
			last = h
	return total

func run() -> void:
	var terrain := Relief.new()
	terrain.build(190)
	var book := Book.new()
	var map := Layout.new()
	var before := Time.get_ticks_msec()
	map.build(Book.ROADS,book,terrain)
	var elapsed := Time.get_ticks_msec()-before
	var total_km := 0.
	var crews := 0
	var passes_checked := 0
	var village_km := 0.
	for route in map.routes:
		total_km += route.distances[-1]/1000.
		crews += book.traffic_on(route.a,route.b,10.).size()
		var points: PackedVector2Array = route.points
		for i in range(1,points.size()):
			for step in 15:
				var point := points[i-1].lerp(points[i],float(step)/15.)
				assert(terrain.hydro[terrain.idx(point.x,point.y)] not in [0,3], route.a+route.b+"路面进入海或湖")
		if route.a == "洛阳" and route.b == "柳溪村":
			village_km = route.distances[-1]/1000.
		if [route.a,route.b] in [["长安","汉中"],["成都","永昌"],["长安","武威"]]:
			passes_checked += 1
			var direct := relief_along(PackedVector2Array([points[0],points[-1]]),terrain)
			var traced := relief_along(points,terrain)
			print(route.a, "—",route.b,": ",roundi(route.distances[-1]/1000.), " km; relief ",roundi(direct)," -> ",roundi(traced)," m")
			assert(traced < direct*.90)
	assert(passes_checked == 3 and absf(village_km-16.) < 1.)
	print("Road distances %.2f km, morning crews %d, Liuxi %.2f km" % [total_km,crews,village_km])
	print("PASS terrain-aware passes and short village road; route generation ",elapsed," ms")
	quit()
