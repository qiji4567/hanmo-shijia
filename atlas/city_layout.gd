extends RefCounted
## District geometry in metres. Vector2 is local (east, south). Bounds are the
## wall centreline for cities and the mapped settlement footprint for villages.
## The walkable enclosure stays metre-scale so streets, gates and the 10 km
## horizon remain playable. Registered jurisdiction lives in census.gd and
## tops out at one million square kilometres for the nation, then steps down
## through capital, province, commandery, county, town, township and village.
## https://oss.ly.gov.cn/luoyang_mengjinqu/ueditor/upload/file/20211215/1639556584535075421.pdf#page=146
const Places = preload("res://atlas/settlement_catalog.gd")
# Rank footprints step down from Luoyang's 2500 x 3800 m enclosure.
# Each lower rank keeps about three-fifths to two-thirds of the area above it.
const WIDTH := [620., 860., 1120., 1420., 1760., 2140., 2500.]
const DEPTH := [740., 1020., 1340., 1720., 2200., 2860., 3800.]
const EAST := [230., 280., 340., 400., 460., 500., 230.]
const PITCH := [54., 62., 70., 80., 92., 108., 126.]
const CORE := Rect2(-72., -51., 144., 104.)
# Normalised planning positions for the larger settlements, measured from their
# northwest corner. Names below describe the game districts, not excavated toponyms.
const LARGE_QUARTERS := {
	"school":[Vector2(.75,.12),"学舍里"],
	"guard":[Vector2(.18,.12),"西北里"],
	"office":[Vector2(.64,.42),"官寺里"],
	"workshop":[Vector2(.18,.43),"百工里"],
	"music":[Vector2(.11,.75),"西市里"],
	"guesthouse":[Vector2(.54,.78),"曲巷里"]
}
const SERVICES := [
	["market", "市肆", 0, Vector2(-82., 0.)],
	["workshop", "百工作坊", 0, Vector2(48., -85.)],
	["food", "饼肆", 0, Vector2(-26., -78.)],
	["tea", "茗饮摊", 1, Vector2(85., -78.)],
	["office", "官舍", 1, Vector2(-24., -135.)],
	["guard", "巡更铺", 2, Vector2(94., 0.)],
	["music", "倡乐舍", 2, Vector2(-110., -75.)],
	["school", "学舍", 3, Vector2(-105., -140.)],
	["guesthouse", "曲巷客馆（妓馆）", 2, Vector2(-60., -160.)]
]

static func footprint(rank:int) -> Rect2:
	rank = clampi(rank, Places.Rank.VILLAGE, Places.Rank.CAPITAL)
	return Rect2(EAST[rank] - WIDTH[rank], 45. - DEPTH[rank], WIDTH[rank], DEPTH[rank])

# The street plan includes roads and courtyards. Administrative territory
# and active households use separate figures, neither scales the geometry.
static func area_text(bounds:Rect2) -> String:
	return String.num(bounds.get_area()/1000000.,4)+" 平方公里"

static func extent_text(plan:Dictionary) -> String:
	var bounds:Rect2=plan.bounds
	return "%s　东西 %.0f 米 × 南北 %.0f 米 · %s　｜　临街民居 %d 处" % [
		"城墙以内" if plan.walled else "聚落范围", bounds.size.x,bounds.size.y,area_text(bounds),plan.lots.size()]

static func make(rank: int, fortified:bool=false) -> Dictionary:
	rank = clampi(rank, Places.Rank.VILLAGE, Places.Rank.CAPITAL)
	var bounds := footprint(rank)
	var west := bounds.position.x
	var north := bounds.position.y
	var east := bounds.end.x
	var latitude_road := 5.
	var walled := rank >= Places.Rank.COUNTY or fortified
	var gates := {"south":Vector2(0,45), "north":Vector2(0,north), "west":Vector2(west,5), "east":Vector2(east,5)}
	var layout := {
		"bounds":bounds, "area_m2":bounds.get_area(), "walled":walled, "gates":gates,
		"roads":[], "sites":[], "lots":[], "blocks":[], "quarters":[], "streets":[],
		"_network":AStar2D.new(), "_vertices":{}
	}
	# Keep the existing quarter and its entrance at (0,45). The new cross streets
	# connect to the market lane at z=5. The courthouse blocks the north end
	# of the south gate street, so northbound traffic turns at the market.
	var xs: Array[float] = [0.]
	for sign_x: float in [-1., 1.]:
		var limit := (east if sign_x > 0. else -west) - 16.
		var dist := minf(92. if walled else 52., limit)
		while dist <= limit:
			xs.append(sign_x * dist)
			dist += PITCH[rank]
		if limit - absf(xs[-1]) > 24.:
			xs.append(sign_x * limit)
	xs.sort()
	var zs: Array[float] = [latitude_road]
	var z := -64.
	while z >= north + 17.:
		zs.append(z)
		z -= PITCH[rank]
	if zs[-1] - (north + 17.) > 24.:
		zs.append(north + 17.)
	zs.sort()
	var candidates: Array[Dictionary] = []
	for j in zs.size():
		for i in xs.size():
			var p := Vector2(xs[i], zs[j])
			if i+1 < xs.size():
				var q := Vector2(xs[i+1], zs[j])
				var width := 8. if p.y == latitude_road else 6.
				_road(layout,p,q,width)
				_frontage(candidates, p, q, width, bounds, i+j)
			if j+1 < zs.size() and not (p.x == 0. and zs[j+1] == latitude_road):
				_road(layout,p,Vector2(xs[i],zs[j+1]),8. if p.x == 0. else 6.)
			if i+1 < xs.size() and j+1 < zs.size():
				var block := Rect2(p,Vector2(xs[i+1]-p.x,zs[j+1]-p.y)).grow(-7.)
				if block.size.x > 12. and block.size.y > 12. and not block.intersects(CORE):
					layout.blocks.append(block)
	_road(layout,gates.west,Vector2(xs[0],latitude_road),8.)
	_road(layout,Vector2(xs[-1],latitude_road),gates.east,8.)
	_road(layout,Vector2(0.,zs[0]),gates.north,8.)
	_road(layout,Vector2(0.,latitude_road),gates.south,10.)
	_assign_sites(layout,candidates,rank)
	if rank>=Places.Rank.COMMANDERY:
		_name_streets(layout,xs,zs)
	return layout

static func _vertex(layout:Dictionary, p:Vector2) -> int:
	if layout._vertices.has(p):
		return layout._vertices[p]
	var graph: AStar2D = layout._network
	var id := graph.get_available_point_id()
	graph.add_point(id,p)
	layout._vertices[p] = id
	return id

static func _road(layout:Dictionary, a:Vector2, b:Vector2, width:float) -> void:
	var start := _vertex(layout,a)
	var end := _vertex(layout,b)
	layout._network.connect_points(start,end)
	layout.roads.append({"a":a,"b":b,"width":width,"ids":Vector2i(start,end)})

static func _frontage(out:Array[Dictionary], a:Vector2, b:Vector2, width:float, bounds:Rect2, variation:int) -> void:
	var span := b.x-a.x
	if span < 24.:
		return
	var along := [0.5]
	if span >= 46. and (a.length() < 250. or b.length() < 250.):
		along = [0.28,0.72]
	for fraction:float in along:
		var x := lerpf(a.x,b.x,fraction)
		for side:float in [-1.,1.]:
			var size := Vector2(12.+posmod(variation,3)*1.5,7.5+posmod(variation,2))
			var shoulder := Vector2(x,a.y+side*width*.5)
			var building := shoulder+Vector2(0.,side*(2.+size.y*.5))
			var footprint := Rect2(building-size*.5,size)
			if not bounds.grow(-5.).encloses(footprint) or footprint.grow(1.5).intersects(CORE):
				continue
			out.append({"id":"", "name":"民居", "building":building, "entrance":shoulder, "size":size,
				"angle":0. if side < 0. else PI})

static func _assign_sites(layout:Dictionary, candidates:Array[Dictionary], rank:int) -> void:
	for definition in SERVICES:
		if rank < int(definition[2]):
			continue
		var closest := -1
		var distance := INF
		var goal:Vector2 = definition[3]
		var id:String = definition[0]
		if rank>=Places.Rank.COMMANDERY and LARGE_QUARTERS.has(id):
			goal = layout.bounds.position + layout.bounds.size * LARGE_QUARTERS[id][0]
		for i in candidates.size():
			var center:Vector2 = candidates[i].building
			var next := center.distance_squared_to(goal)
			if next < distance:
				distance = next
				closest = i
		if closest < 0:
			break
		var site:Dictionary = candidates.pop_at(closest)
		site.id = definition[0]
		site.name = definition[1]
		if site.id == "office":
			site.name = ["", "乡舍", "亭舍", "县廷", "郡府", "州署", "京县官署"][rank]
		elif site.id == "school":
			site.name = ["", "", "", "县学", "郡学", "州学", "太学"][rank]
		layout.sites.append(site)
		if rank>=Places.Rank.COMMANDERY:
			if LARGE_QUARTERS.has(id):
				layout.quarters.append({"name":LARGE_QUARTERS[id][1],"center":site.entrance})
			elif id=="market":
				layout.quarters.append({"name":"南市里","center":site.entrance})
	for i in candidates.size():
		candidates[i].id = "home_%d" % i
	layout.lots = candidates

static func _name_streets(layout:Dictionary, xs:Array[float], zs:Array[float]) -> void:
	var bounds:Rect2 = layout.bounds
	var west_goal := bounds.position.x+bounds.size.x*.30
	var north_goal := bounds.position.y+bounds.size.y*.42
	var west_axis:float = xs[0]
	var east_west:float = zs[0]
	for x in xs:
		if absf(x-west_goal)<absf(west_axis-west_goal): west_axis=x
	for z in zs:
		if absf(z-north_goal)<absf(east_west-north_goal): east_west=z
	layout.streets = [
		{"name":"西市大街","a":Vector2(west_axis,zs[0]),"b":Vector2(west_axis,zs[-1])},
		{"name":"官寺横街","a":Vector2(xs[0],east_west),"b":Vector2(xs[-1],east_west)},
		{"name":"北门大街","a":layout.gates.north,"b":Vector2(0.,-64.)},
		{"name":"南市横街","a":layout.gates.west,"b":layout.gates.east}
	]

static func neighborhood_at(layout:Dictionary,point:Vector2) -> String:
	var bounds:Rect2 = layout.bounds
	if not bounds.grow(.01).has_point(point):
		return "城郊" if layout.walled else "村郊"
	if layout.quarters.is_empty():
		return "城中里巷" if layout.walled else "聚落街巷"
	var nearest := INF
	var name := ""
	for quarter in layout.quarters:
		var d := point.distance_squared_to(quarter.center)
		if d<nearest:
			name = quarter.name
			nearest = d
	for street in layout.streets:
		var road := Geometry2D.get_closest_point_to_segment(point,street.a,street.b)
		if point.distance_squared_to(road)<=64.:
			return name+" · "+str(street.name)
	return name

static func _nearest_road(layout:Dictionary, p:Vector2) -> Dictionary:
	var best := INF
	var result := {}
	for road in layout.roads:
		var on_road := Geometry2D.get_closest_point_to_segment(p,road.a,road.b)
		var distance := p.distance_squared_to(on_road)
		if distance < best:
			best = distance
			result = {"point":on_road, "ids":road.ids}
	return result

## A shortest road route between doorsteps. Horizontal/vertical road intersections
## are graph nodes; two points on the same stretch can travel directly.
static func route(layout:Dictionary, start:Vector2, finish:Vector2) -> PackedVector2Array:
	var a := _nearest_road(layout,start)
	var b := _nearest_road(layout,finish)
	var result := PackedVector2Array([start])
	if a.is_empty() or b.is_empty():
		return result
	var best_path := PackedVector2Array()
	if a.ids != b.ids:
		var graph:AStar2D = layout._network
		var best := INF
		for entry:int in [a.ids.x,a.ids.y]:
			for exit_id:int in [b.ids.x,b.ids.y]:
				var path := graph.get_point_path(entry,exit_id)
				if path.is_empty():
					continue
				var cost:float = a.point.distance_to(path[0])+b.point.distance_to(path[-1])
				for i in range(1,path.size()):
					cost += path[i-1].distance_to(path[i])
				if cost < best:
					best = cost
					best_path = path
	for group in [PackedVector2Array([a.point]),best_path,PackedVector2Array([b.point,finish])]:
		for point:Vector2 in group:
			if not result[-1].is_equal_approx(point):
				result.append(point)
	return result

# Both cartographic levels consume the street and house coordinates of the
# playable settlement. Keep just the drawing geometry for repeated ranks.
static var _maps: Dictionary = {}

static func landmarks(rank:int, fortified:bool=false) -> Dictionary:
	var key := rank * 2 + int(fortified)
	if _maps.has(key):
		return _maps[key]
	var plan := make(rank, fortified)
	var walls: Array[Dictionary] = []
	var bounds:Rect2 = plan.bounds
	if plan.walled:
		for direction in ["west", "east", "north", "south"]:
			var gate:Vector2 = plan.gates[direction]
			var horizontal:bool = direction in ["north", "south"]
			var axis := Vector2.RIGHT if horizontal else Vector2.DOWN
			var start := Vector2(bounds.position.x,gate.y) if horizontal else Vector2(gate.x,bounds.position.y)
			var end := Vector2(bounds.end.x,gate.y) if horizontal else Vector2(gate.x,bounds.end.y)
			walls.append({"a":start,"b":gate-axis*4.5})
			walls.append({"a":gate+axis*4.5,"b":end})
	_maps[key] = {"bounds":bounds,"walls":walls,"gates":plan.gates,"roads":plan.roads,
		"lots":plan.lots,"sites":plan.sites,"walled":plan.walled}
	return _maps[key]
