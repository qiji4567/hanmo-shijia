extends RefCounted

const CountryLand = preload("res://atlas/country_land.gd")
const CityLayout = preload("res://atlas/city_layout.gd")

static func city_named(scenario, place_name:String) -> Array:
	for city in scenario.cities:
		if city[0] == place_name:
			return city
	return []

static func unproject(metres:Vector2) -> Vector2:
	var map_z := metres.y * 2.4 / CountryLand.DEG_M
	var latitude := 34. - map_z / 2.4
	var map_x := metres.x / ((CountryLand.DEG_M / 2.8) * maxf(.2, cos(deg_to_rad(latitude))))
	return Vector2(map_x, map_z)

static func place_metres(relief, city:Array) -> Vector2:
	var mapped: Vector3 = relief.lonlat(city[1], city[2])
	return CountryLand.project(Vector2(mapped.x, mapped.z))

static func gate_offset(rank:int, delta:Vector2) -> Vector2:
	var key := ("east" if delta.x > 0. else "west") if absf(delta.x) > absf(delta.y) else ("south" if delta.y > 0. else "north")
	return CityLayout.landmarks(rank).gates[key]

static func route_salt(scenario, origin_name:String, dest_name:String) -> int:
	if scenario != null:
		for pair in scenario.routes:
			if (pair[0] == origin_name and pair[1] == dest_name) or (pair[0] == dest_name and pair[1] == origin_name):
				return hash(pair)
	return hash([origin_name, dest_name])

static func build(relief, scenario, origin_name:String, dest_name:String, samples:int=160) -> Dictionary:
	if relief == null or scenario == null:
		return fallback()
	var origin: Array = city_named(scenario, origin_name)
	var dest: Array = city_named(scenario, dest_name)
	if origin.is_empty() or dest.is_empty():
		return fallback()
	var a: Vector2 = place_metres(relief, origin)
	var b: Vector2 = place_metres(relief, dest)
	var start: Vector2 = a + gate_offset(int(origin[3]), b - a)
	var finish: Vector2 = b + gate_offset(int(dest[3]), a - b)
	var travel := finish - start
	var reach := maxf(1., travel.length())
	var axis := travel / reach
	var side := Vector2(-axis.y, axis.x)
	var bend := minf(12500., reach * .046)
	var direction := 1. if route_salt(scenario, origin_name, dest_name) % 2 == 0 else -1.
	var origin_map := unproject(a)
	var origin_h: float = relief.metres_at(origin_map.x, origin_map.y)
	var points := PackedVector3Array()
	var length := 0.
	var previous := Vector3.ZERO
	var count := maxi(8, samples)
	for i in count:
		var t := float(i) / float(count - 1)
		var wind := (sin(t * TAU) * .72 + sin(3. * t * TAU) * .28) * sin(t * PI)
		var detail := .8 * sin(t * reach * .005) + .25 * sin(t * reach * .031)
		var metres: Vector2 = start.lerp(finish, t) + side * (bend * wind * direction + detail * sin(t * PI))
		var mapped := unproject(metres)
		var local := Vector3(metres.x - a.x, relief.metres_at(mapped.x, mapped.y) - origin_h, metres.y - a.y)
		if i > 0:
			length += previous.distance_to(local)
		points.append(local)
		previous = local
	return {"points": points, "length": length, "km": length / 1000., "origin": origin_name, "destination": dest_name, "reach": reach}

static func fallback() -> Dictionary:
	var points := PackedVector3Array()
	for i in 24:
		points.append(Vector3(0, 0, -float(i) * 8.))
	return {"points": points, "length": 184., "km": .184, "origin": "", "destination": "", "reach": 184.}

static func sample(path:Dictionary, distance:float) -> Dictionary:
	var points: PackedVector3Array = path.points
	if points.is_empty():
		return {"point": Vector3.ZERO, "heading": 0., "distance": 0.}
	var remain := clampf(distance, 0., float(path.length))
	var walked := 0.
	for i in range(1, points.size()):
		var span := points[i - 1].distance_to(points[i])
		if remain <= span or i == points.size() - 1:
			var t := 0. if span < .001 else clampf(remain / span, 0., 1.)
			var point := points[i - 1].lerp(points[i], t)
			var tangent := points[i] - points[i - 1]
			var heading := atan2(tangent.x, tangent.z)
			return {"point": point, "heading": heading, "distance": walked + span * t}
		remain -= span
		walked += span
	return {"point": points[points.size() - 1], "heading": 0., "distance": path.length}
