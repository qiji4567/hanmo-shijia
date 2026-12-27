extends SceneTree

const Layout = preload("res://atlas/city_layout.gd")
const Places = preload("res://atlas/settlement_catalog.gd")
var failed := false

func check(condition:bool, message:String) -> void:
	if not condition:
		failed = true
		printerr(message)

func walkable_path(layout:Dictionary, from:Vector2, to:Vector2, footprints:Array[Rect2]) -> bool:
	var route := Layout.route(layout,from,to)
	if route.size()<2 or not route[0].is_equal_approx(from) or not route[-1].is_equal_approx(to):
		return false
	for i in range(1,route.size()):
		var a := route[i-1]
		var b := route[i]
		if absf(a.x-b.x)>.05 and absf(a.y-b.y)>.05:
			return false
		# A capsule of pedestrian width must fit along every segment of the route.
		var lane := Rect2(a,Vector2.ZERO).expand(b).grow(.38)
		for house in footprints:
			if house.intersects(lane):
				return false
		var midpoint := a.lerp(b,.5)
		var on_street := false
		for road in layout.roads:
			var closest := Geometry2D.get_closest_point_to_segment(midpoint,road.a,road.b)
			if midpoint.distance_to(closest) <= float(road.width)*.5+.01:
				on_street = true
				break
		if not on_street:
			return false
	return true

func _initialize() -> void:
	var last_area := 0.
	var last_homes := 0
	for rank in 7:
		var layout := Layout.make(rank)
		var bounds:Rect2 = layout.bounds
		check(layout.walled==(rank>=Places.Rank.COUNTY), "Only county and larger cities get outer walls")
		check(is_equal_approx(layout.area_m2,bounds.get_area()) and layout.area_m2>last_area, "Area must match physical bounds and increase with rank")
		if last_area > 0.:
			var step:float = layout.area_m2 / last_area
			check(step >= 1.45 and step <= 2.15, "Each rank must step up by a similar area ratio, not a cliff")
		check(layout.lots.size()>last_homes,"Higher ranks must provide more homes")
		last_area = layout.area_m2
		last_homes = layout.lots.size()
		var footprints:Array[Rect2] = []
		var ids := {}
		for plot in layout.lots+layout.sites:
			check(not ids.has(plot.id), "Duplicate plot identifier")
			ids[plot.id] = true
			var rect := Rect2(plot.building-plot.size*.5,plot.size)
			check(bounds.encloses(rect) and not rect.intersects(Layout.CORE),"Plot must stay inside settlement and clear original core")
			var forward := Vector2(sin(plot.angle), cos(plot.angle))
			check(plot.entrance.distance_to(plot.building+forward*(plot.size.y*.5+2.))<.001, "Front door must connect to its own road shoulder")
			footprints.append(rect)
		for block in layout.blocks:
			check(bounds.encloses(block) and not block.intersects(Layout.CORE), "Block may not overwrite original market or old gate")
		var south_gate:Vector2 = layout.gates.south
		check(south_gate == Vector2(0,45), "South gate and preserved city core must agree")
		for gate in ["east","west","north"]:
			check(walkable_path(layout,south_gate,layout.gates[gate],footprints),"All gateways must connect by passable streets: "+gate)
		var house:Dictionary = layout.lots[layout.lots.size()/2]
		for site in layout.sites:
			check(walkable_path(layout,house.entrance,site.entrance,footprints),"Household cannot reach "+str(site.id)+" at rank "+str(rank))
		check(ids.has("market") and ids.has("food") and ids.has("workshop"),"Basic industries must be reachable at every rank")
		check(ids.has("school") == (rank>=Places.Rank.COUNTY), "School availability must follow settlement rank")
		if rank == Places.Rank.CAPITAL:
			check(is_equal_approx(bounds.size.x,2500.) and is_equal_approx(bounds.size.y,3800.) and is_equal_approx(layout.area_m2,9500000.), "Capital scale must be based on the actual wall dimensions")
			var venues := {}
			for site in layout.sites:
				venues[site.id] = site.entrance
			check(venues.market.distance_to(venues.tea)<350. and venues.market.distance_to(venues.food)<350.,"South market food and tea must be within a short walk")
			check(venues.school.y<bounds.position.y+750. and venues.workshop.x<bounds.position.x+750., "North school and western workshops must occupy their own quarters")
			check(venues.guard.distance_to(venues.market)>3000. and venues.office.distance_to(venues.market)>1500., "Outlying administrative destinations must span the city")
			check("学舍里" in Layout.neighborhood_at(layout,venues.school) and "西市里" in Layout.neighborhood_at(layout,venues.music), "Named quarters must match playable locations")
			for street in layout.streets:
				var midpoint:Vector2=street.a.lerp(street.b,.5)
				check(street.name in Layout.neighborhood_at(layout,midpoint), "Named street must be queryable along its real alignment")
	if not failed:
		print("PASS measured areas and road-connected homes, services and outer gates across all seven ranks")
	quit(1 if failed else 0)
