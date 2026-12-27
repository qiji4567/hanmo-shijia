extends RefCounted

# One observation per settlement hinterland and completed game hour.
const NAMES := {
	"locust":"蝗灾", "pests":"田间虫害", "flood":"洪涝", "drought":"旱灾",
	"snowstorm":"风雪灾", "quake":"地震", "landslide":"滑坡"
}
const WEATHER_KINDS := ["flood", "landslide", "snowstorm", "drought", "locust", "pests"]
# Pressure is measured in game hours under favourable conditions.
const THRESHOLDS := {"flood":4., "landslide":8., "snowstorm":5., "drought":58., "locust":48., "pests":42.}
const DURATION := {"flood":24, "landslide":48, "snowstorm":18, "drought":72, "locust":54, "pests":96, "quake":36}
const RECOVERY := {"flood":72, "landslide":216, "snowstorm":72, "drought":168, "locust":340, "pests":264, "quake":8640}
const HISTORY_LIMIT := 40
const Land = preload("res://atlas/country_land.gd")

var hour := 0
var map_seed := 0
var stations: Dictionary = {}
var _progress: Dictionary = {}
var _ongoing: Array[Dictionary] = []
var _past: Array[Dictionary] = []

func setup(relief, cities: Array, seed_value: int, start_hour := 0) -> void:
	hour = start_hour
	map_seed = seed_value
	stations.clear()
	_progress.clear()
	_ongoing.clear()
	_past.clear()
	for city: Array in cities:
		var place: String = city[0]
		var p := Vector2((float(city[1]) - 103.) * 2.8, (34. - float(city[2])) * 2.4)
		var site := landscape(relief, p)
		site.place = place
		site.position = p
		site.thresholds = {}
		for kind in WEATHER_KINDS:
			site.thresholds[kind] = _threshold(place, kind)
		stations[place] = site
		var period := _quake_period(site)
		# Fault segments start at different points in their cycles. Keeping
		# their clocks separate from the weather also permits old-save migration.
		var phase := _draw(place, "始震", 0) % period
		var next_quake := hour + 1 + posmod(phase - hour - 1, period)
		var memory := {"load":{}, "cooldown":{}, "next_quake":next_quake}
		for kind in WEATHER_KINDS:
			memory.load[kind] = 0.
			memory.cooldown[kind] = 0
		_progress[place] = memory

static func landscape(relief, point: Vector2, legacy_elevation := false) -> Dictionary:
	var measure: Callable = relief.road_metres_at if legacy_elevation else relief.metres_at
	var low := INF
	var high := 0.
	var waterside := false
	var near_ocean := false
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var x: float = point.x + dx * relief.STEP
			var z: float = point.y + dz * relief.STEP
			var elevation: float = measure.call(x, z)
			low = minf(low, elevation)
			high = maxf(high, elevation)
			var hydro: int = relief.hydro[relief.idx(x, z)]
			waterside = waterside or hydro in [2, 3]
			near_ocean = near_ocean or hydro == 0
	var altitude: float = measure.call(point.x, point.y)
	var relief_m := high - low
	var steep := relief_m >= 300.
	var floodplain := waterside and (relief_m < 520. or altitude < low + .35 * relief_m)
	var terrain := "开阔平地"
	if steep:
		terrain = "山间河谷" if waterside else "山地坡麓"
	elif waterside:
		terrain = "河湖平地"
	elif relief_m > 110.:
		terrain = "丘陵台地"
	elif altitude > 800.:
		terrain = "高原平地"
	if not Land.hydro_image: Land.hydro_image = Land.HYDRO.get_image()
	var surface := Land.sample_image(Land.hydro_image, point)
	var sea := surface.r < .5
	if sea:
		terrain = "海面"
	elif surface.b > .5:
		terrain = "湖盆水域"
	elif near_ocean and not steep:
		terrain = "滨海低地"
	return {"terrain":terrain, "relief_m":relief_m, "altitude":altitude, "waterside":waterside,
		"steep":steep and not sea, "floodplain":floodplain and not sea, "fields":not sea and altitude < 1600. and relief_m < 650.}

func _draw(place: String, purpose: String, tick: int) -> int:
	return hash([map_seed, place, purpose, tick])

func _quake_period(site: Dictionary) -> int:
	# Generated tectonic episodes belong to the game seed, not a historical
	# earthquake catalogue. Their timing is independent of storms and season.
	return 3000 + _draw(site.place, "构造周期", 0) % 15000

func advance(new_hour: int, season: int, climate) -> void:
	# The atlas calls this once per completed climate tick (also during fast-forward).
	while hour < new_hour:
		hour += 1
		for i in range(_ongoing.size() - 1, -1, -1):
			if _ongoing[i].end <= hour:
				_past.push_front(_ongoing.pop_at(i))
		if _past.size() > HISTORY_LIMIT: _past.resize(HISTORY_LIMIT)
		for site: Dictionary in stations.values():
			var weather: Dictionary = climate.sample_at(site.position.x, site.position.y)
			_recover(site.place, weather)
			_tick_site(site, weather, season)

func _recover(place: String, w: Dictionary) -> void:
	for i in range(_ongoing.size() - 1, -1, -1):
		var e: Dictionary = _ongoing[i]
		if e.place != place or hour - e.start < 8: continue
		var clear := false
		match e.kind:
			"drought": clear = w.wetness > .64
			"flood": clear = w.wetness < .40 and w.precip < .10
			"snowstorm": clear = w.snow < .08 and w.kind != 4
		if clear:
			e.end = hour
			_past.push_front(_ongoing.pop_at(i))
			if _past.size() > HISTORY_LIMIT: _past.pop_back()

func _tick_site(site: Dictionary, w: Dictionary, season: int) -> void:
	var memory: Dictionary = _progress[site.place]
	var rain := float(w.precip) if w.temp > .5 else 0.
	var saturated := smoothstep(.42, .80, w.wetness)
	var growing: bool = season != 3 and site.fields
	var warmth := smoothstep(10., 23., w.temp)
	var parched := 1. - smoothstep(.15, .35, w.wetness)
	var rain_load := saturated * smoothstep(.12, .55, rain)
	var load_rates := {
		"flood": rain_load if site.floodplain else 0.,
		"landslide": rain_load if site.steep else 0.,
		"snowstorm": smoothstep(.08, .40, w.snow) * smoothstep(.14, .52, w.precip) * (.55 + .45 * smoothstep(2., 7., w.wind.length())) if w.kind == 4 else 0.,
		"drought": parched * (.45 + .55 * warmth) if growing else 0.,
		"locust": warmth * parched if growing and site.waterside and site.relief_m < 520. else 0.,
		"pests": warmth * smoothstep(.40, .72, w.humidity) if growing else 0.
	}
	for kind: String in WEATHER_KINDS:
		if hour < memory.cooldown[kind]: continue
		var rate: float = load_rates[kind]
		var threshold: float = site.thresholds[kind]
		# Chronic crop stresses ebb slowly across a cool night. Runoff and
		# storm loading drop much faster when the rain or snow lets up.
		var decay := .34 if kind in ["flood", "landslide", "snowstorm"] else .08
		var load := clampf(float(memory.load[kind]) + rate - (1. - rate) * decay, 0., threshold)
		memory.load[kind] = load
		if load >= threshold and rate > .12 and not _near_same_event(site.position, kind):
			var severity := 1 + int(rate >= .60) + int(rate >= .82 and _draw(site.place, kind, hour) % 3 == 0)
			var event := _begin(site, kind, severity)
			memory.cooldown[kind] = event.end + RECOVERY[kind]
			memory.load[kind] = 0.
	if hour == memory.next_quake:
		var level := 1 + _draw(site.place, "震势", hour) % 3
		_begin(site, "quake", level)
		memory.next_quake += _quake_period(site)
		if level >= 2 and site.steep and hour >= memory.cooldown.landslide and not _near_same_event(site.position, "landslide"):
			var slide := _begin(site, "landslide", level, "震动使坡面失稳，松散土石滑入坡脚。")
			memory.cooldown.landslide = slide.end + RECOVERY.landslide
			memory.load.landslide = 0.

func _threshold(place: String, kind: String) -> float:
	return THRESHOLDS[kind] * (.80 + (_draw(place, kind, 0) % 51) * .01)

func _near_same_event(point: Vector2, kind: String) -> bool:
	for event in _ongoing:
		if event.kind == kind and event.position.distance_to(point) <= event.radius:
			return true
	return false

func _begin(site: Dictionary, kind: String, severity: int, trigger := "") -> Dictionary:
	var record := {"id":"%s/%s/%d" % [site.place, kind, hour], "kind":kind, "name":NAMES[kind],
		"place":site.place, "position":site.position, "start":hour, "end":hour + DURATION[kind] * severity,
		"severity":severity, "radius":_radius(kind, severity), "terrain":site.terrain, "trigger":trigger}
	_ongoing.push_front(record)
	return record

static func _radius(kind: String, severity: int) -> float:
	var size := .85 if kind in ["drought", "quake", "snowstorm"] else .44
	return size * (1. + .45 * severity)

func active_at(point: Vector2) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for event in _ongoing:
		if event.position.distance_squared_to(point) <= event.radius * event.radius:
			result.append(event)
	return result

func active() -> Array[Dictionary]:
	return _ongoing.duplicate(true)

func recent() -> Array[Dictionary]:
	return _past.duplicate(true)

func snapshot() -> Dictionary:
	return {"hour":hour, "seed":map_seed, "progress":_progress.duplicate(true),
		"active":active(), "recent":recent()}

func restore(data: Dictionary, expected_hour: int) -> bool:
	if data.get("seed") != map_seed or data.get("hour") != expected_hour or expected_hour < 0: return false
	var progress: Variant = data.get("progress")
	if not progress is Dictionary or progress.size() != stations.size(): return false
	for place: String in stations:
		var entry: Variant = progress.get(place)
		if not entry is Dictionary or not entry.get("load") is Dictionary or not entry.get("cooldown") is Dictionary: return false
		if not entry.get("next_quake") is int or entry.next_quake <= expected_hour or entry.next_quake > expected_hour + _quake_period(stations[place]): return false
		if entry.load.size() != WEATHER_KINDS.size() or entry.cooldown.size() != WEATHER_KINDS.size(): return false
		for kind: String in WEATHER_KINDS:
			var load: Variant = entry.load.get(kind)
			if not load is float or not (load >= 0. and load <= _threshold(place, kind)): return false
			var cooldown: Variant = entry.cooldown.get(kind)
			if not cooldown is int or cooldown < 0 or cooldown > expected_hour + DURATION[kind] * 3 + RECOVERY[kind]: return false
	if not data.get("active") is Array or not data.get("recent") is Array: return false
	if data.active.size() > stations.size() * NAMES.size() or data.recent.size() > HISTORY_LIMIT: return false
	var ids := {}
	for group: String in ["active", "recent"]:
		var previous := expected_hour
		for event in data[group]:
			if not event is Dictionary or not _valid_event(event, expected_hour, group == "active"): return false
			var timestamp: int = event.start if group == "active" else event.end
			if timestamp > previous: return false
			previous = timestamp
			if ids.has(event.id): return false
			ids[event.id] = true
	hour = expected_hour
	_progress = progress.duplicate(true)
	_ongoing.assign(data.active.duplicate(true))
	_past.assign(data.recent.duplicate(true))
	return true

func _valid_event(e: Dictionary, now: int, ongoing: bool) -> bool:
	if not stations.has(e.get("place")) or not NAMES.has(e.get("kind")): return false
	if not e.get("severity") is int or e.severity < 1 or e.severity > 3: return false
	if not e.get("start") is int or e.start < 1 or e.start > now or not e.get("end") is int: return false
	var full_duration: int = DURATION[e.kind] * e.severity
	if e.end != e.start + full_duration:
		if ongoing or e.kind not in ["flood","snowstorm","drought"] or e.end < e.start + 8 or e.end > e.start + full_duration:
			return false
	if (e.end > now) != ongoing: return false
	var site: Dictionary = stations[e.place]
	return e.get("id") == "%s/%s/%d" % [e.place, e.kind, e.start] and e.get("name") == NAMES[e.kind] \
		and e.get("position") == site.position and e.get("terrain") == site.terrain and e.get("trigger") is String \
		and e.get("radius") == _radius(e.kind, e.severity)
