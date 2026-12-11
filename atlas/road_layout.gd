extends RefCounted
## Shared geographic centre lines for the atlas, journeys and streamed roads.

const Geo = preload("res://atlas/map_geography.gd")
var routes: Array[Dictionary] = []

func build(pairs: Array, book, relief) -> void:
	routes.clear()
	for pair: Array in pairs:
		var a: Array = book.sites[pair[0]]
		var b: Array = book.sites[pair[1]]
		var start := Vector2((float(a[1])-103.)*2.8, (34.-float(a[2]))*2.4)
		var end := Vector2((float(b[1])-103.)*2.8, (34.-float(b[2]))*2.4)
		var bends := _overland(start, end, relief)
		var points := PackedVector2Array([start])
		var distances := PackedFloat64Array([0.0])
		for i in range(1, bends.size()):
			var steps := maxi(1, ceili(bends[i-1].distance_to(bends[i]) / .15))
			for step in range(1, steps+1):
				var next := bends[i-1].lerp(bends[i], float(step)/steps)
				var prev := points[-1]
				var latitude := 34. - (next.y + prev.y) / 4.8
				var metres := (next-prev) * Vector2(cos(deg_to_rad(latitude))/2.8, 1./2.4) * Geo.METRES_PER_DEGREE
				points.append(next)
				distances.append(distances[-1] + metres.length())
		book.set_route_distance(pair[0], pair[1], distances[-1] / 1000.)
		routes.append({"a":pair[0], "b":pair[1], "points":points, "distances":distances})

static func point_at(route: Dictionary, fraction: float) -> Vector2:
	var lengths: PackedFloat64Array = route.distances
	var metres := clampf(fraction, 0., 1.) * lengths[-1]
	var i := clampi(lengths.bsearch(metres), 1, lengths.size()-1)
	return route.points[i-1].lerp(route.points[i], inverse_lerp(lengths[i-1], lengths[i], metres) if lengths[i]>lengths[i-1] else 0.)

# Costs are horizontal kilometres plus the effort of climbing and descending.
# On a coarse geographic DEM a thousand metres of accumulated relief is enough
# to favour a pass up to 65 km longer than a line drawn straight over a ridge.
const RELIEF_KM_PER_METRE := .065

class TerrainGrid extends AStarGrid2D:
	static func distance_km(a: Vector2, b: Vector2) -> float:
		var latitude := 34. - (a.y+b.y)/4.8
		return ((b-a)*Vector2(cos(deg_to_rad(latitude))/2.8,1./2.4)).length()*Geo.METRES_PER_DEGREE/1000.

	# Averaged slopes between DEM cells hide local switchbacks. Charge more
	# effort for concentrating a climb into one steep step than several gentle ones.
	static func crossing_cost(dh: float, km: float) -> float:
		var rise_km := dh/1000.
		return dh*RELIEF_KM_PER_METRE + 1300.*rise_km*rise_km/maxf(.001,km)
	var relief
	var minimum_step_km := Vector2.ONE

	func _compute_cost(from: Vector2i, to: Vector2i) -> float:
		var a := Vector2(from)*float(relief.STEP)
		var b := Vector2(to)*float(relief.STEP)
		var dh: float = absf(relief.road_metres_at(a.x,a.y)-relief.road_metres_at(b.x,b.y))
		var km := distance_km(a,b)
		return km+crossing_cost(dh,km)

	func _estimate_cost(from: Vector2i, to: Vector2i) -> float:
		return (Vector2(to-from)*minimum_step_km).length()

# Walk every intersected hydro cell, including very short clips at lake
# corners that can fall entirely between adjacent height samples.
static func _crosses_water(a: Vector2, b: Vector2, relief) -> bool:
	var bounds := Vector2(relief.W-1,relief.H-1)
	var offset := (bounds+Vector2.ONE)*.5
	var start := (a/float(relief.STEP)+offset).clamp(Vector2.ZERO,bounds)
	var end := (b/float(relief.STEP)+offset).clamp(Vector2.ZERO,bounds)
	var cell := Vector2i(start.floor())
	var last := Vector2i(end.floor())
	var delta := end-start
	var step := Vector2i(delta.sign())
	var interval := Vector2(INF if step.x == 0 else absf(1./delta.x),INF if step.y == 0 else absf(1./delta.y))
	var enter := Vector2(INF,INF)
	if step.x != 0: enter.x = ((cell.x+int(step.x>0))-start.x)/delta.x
	if step.y != 0: enter.y = ((cell.y+int(step.y>0))-start.y)/delta.y
	while true:
		if relief.hydro[cell.y*relief.W+cell.x] in [0,3]: return true
		if cell == last: return false
		var cross_x := cell.x != last.x and (cell.y == last.y or enter.x <= enter.y)
		var cross_y := cell.y != last.y and (cell.x == last.x or enter.y <= enter.x)
		if cross_x:
			cell.x += step.x
			enter.x += interval.x
		if cross_y:
			cell.y += step.y
			enter.y += interval.y
	return false

# Sample the same raster that the atlas checks beneath the displayed road.
# Sampling both profiles prevents the line simplifier cutting over a ridge
# or clipping the corner of a lake when it removes intermediate grid points.
static func _profile_cost(a: Vector2, b: Vector2, relief) -> float:
	if _crosses_water(a,b,relief): return INF
	var samples := maxi(1,ceili(a.distance_to(b)/.075))
	var previous: float = relief.road_metres_at(a.x,a.y)
	var previous_id: int = relief.idx(a.x,a.y)
	var extra_effort := 0.
	for i in range(samples+1):
		var p := a.lerp(b,float(i)/samples)
		var id: int = relief.idx(p.x,p.y)
		if relief.hydro[id] in [0,3]: return INF
		if id == previous_id: continue
		var altitude: float = relief.road_metres_at(p.x,p.y)
		var cell_delta := Vector2(id%relief.W-previous_id%relief.W,floori(float(id)/relief.W)-floori(float(previous_id)/relief.W))
		var km := TerrainGrid.distance_km(p,p-cell_delta*float(relief.STEP))
		extra_effort += TerrainGrid.crossing_cost(absf(altitude-previous),km)
		previous = altitude
		previous_id = id
	return TerrainGrid.distance_km(a,b)+extra_effort

static func _overland(start: Vector2, end: Vector2, relief) -> PackedVector2Array:
	var direct := PackedVector2Array([start,end])
	var km := TerrainGrid.distance_km(start,end)
	var direct_cost := _profile_cost(start,end,relief)
	if is_finite(direct_cost) and (km < 40. or direct_cost <= km*1.08): return direct
	var grid := TerrainGrid.new()
	grid.relief = relief
	var top_left := Vector2i((start.min(end)/relief.STEP).floor()) - Vector2i(18,18)
	var bottom_right := Vector2i((start.max(end)/relief.STEP).ceil()) + Vector2i(18,18)
	grid.region = Rect2i(top_left,bottom_right-top_left+Vector2i.ONE).intersection(Rect2i(-210,-120,relief.W,relief.H))
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	var north: float = 34. - grid.region.position.y*relief.STEP/2.4
	grid.minimum_step_km = Vector2(cos(deg_to_rad(north))/2.8,1./2.4)*Geo.METRES_PER_DEGREE*relief.STEP/1000.
	grid.update()
	for y in range(grid.region.position.y,grid.region.end.y):
		for x in range(grid.region.position.x,grid.region.end.x):
			var p := Vector2(x,y)*float(relief.STEP)
			if relief.hydro[relief.idx(p.x,p.y)] in [0,3]: grid.set_point_solid(Vector2i(x,y))
	var first := Vector2i((start/relief.STEP).round())
	var last := Vector2i((end/relief.STEP).round())
	if not grid.region.has_point(first) or not grid.region.has_point(last): return direct
	grid.set_point_solid(first,false)
	grid.set_point_solid(last,false)
	var path := grid.get_id_path(first,last)
	if path.size() < 2: return direct # Custom island itineraries retain their declared link.
	var nodes := PackedVector2Array([start])
	for cell in path:
		var center := Vector2(cell)*float(relief.STEP)
		if not nodes[-1].is_equal_approx(center): nodes.append(center)
	if not nodes[-1].is_equal_approx(end): nodes.append(end)
	var costs := PackedFloat64Array([0.0])
	for i in range(1,nodes.size()):
		costs.append(costs[-1]+_profile_cost(nodes[i-1],nodes[i],relief))
	var result_cost := 0.
	var result := PackedVector2Array([start])
	var i := 0
	while i < nodes.size()-1:
		var next := i+1
		# A fixed lookahead keeps long inter-regional routes cheap to simplify.
		for j in range(mini(nodes.size()-1,i+18),i+1,-1):
			var cost := _profile_cost(nodes[i],nodes[j],relief)
			if is_finite(cost) and cost <= (costs[j]-costs[i])*1.01:
				next = j
				break
		result_cost += _profile_cost(nodes[i],nodes[next],relief)
		result.append(nodes[next])
		i = next
	return direct if is_finite(direct_cost) and direct_cost <= result_cost*1.01 else result
