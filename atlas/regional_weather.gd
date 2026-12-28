extends RefCounted

const Geography = preload("res://atlas/map_geography.gd")

# One clock tick is one simulated hour. Grid values describe cell centres.
const WIDTH := 64
const HEIGHT := 40
const CELLS := WIDTH * HEIGHT
const SPAN := Vector2(168.0, 96.0)
const CELL := Vector2(SPAN.x / WIDTH, SPAN.y / HEIGHT)
const OCEAN := 0
const RegionalClimate = preload("res://atlas/seasonal_climate.gd")
# Regional baseline temperature anomalies in °C, ordered from 立春 to 大寒.
const TERM_TEMP := [
	-5.0,-3.3,-1.5,0.4,2.8,4.6, 6.2,7.2,8.1,9.0,9.8,10.3,
	9.3,7.8,5.0,2.2,-0.5,-3.0, -5.7,-8.2,-9.7,-11.0,-11.8,-9.3
]
const MONSOON := [0.16, 0.49, 0.0, -0.27]

var texture: ImageTexture
var soil_texture: ImageTexture
var hours := 0
var season := 0
var term_index := -1
var _fraction := 0.0
var _noise := FastNoiseLite.new()
var _relief
var _seed_phase := 0.0
var _altitude_km := PackedFloat32Array()
var _hydro := PackedByteArray()
var _longitude := PackedFloat32Array()
var _eastern_weight := PackedFloat64Array()
# Keep the visible hour intact while the next hour is computed in row strips.
class WeatherGrid:
	var temperature := PackedFloat32Array()
	var vapour := PackedFloat32Array()
	var cloud := PackedFloat32Array()
	var precip := PackedFloat32Array()
	var snow := PackedFloat32Array()
	var fog := PackedFloat32Array()
	var wetness := PackedFloat32Array()
	var wind_x := PackedFloat32Array()
	var wind_z := PackedFloat32Array()
	var pixels := PackedByteArray()
	var soil_pixels := PackedByteArray()

	func _init() -> void:
		temperature.resize(CELLS)
		vapour.resize(CELLS)
		cloud.resize(CELLS)
		precip.resize(CELLS)
		snow.resize(CELLS)
		fog.resize(CELLS)
		wetness.resize(CELLS)
		wind_x.resize(CELLS)
		wind_z.resize(CELLS)
		pixels.resize(CELLS * 4)
		soil_pixels.resize(CELLS)

	func store_air(k:int, flow:Vector2, humidity:float, temp:float, cover:float, rain:float, mist:float)->void:
		wind_x[k] = flow.x
		wind_z[k] = flow.y
		vapour[k] = humidity
		temperature[k] = temp
		cloud[k] = cover
		precip[k] = rain
		fog[k] = mist
		var offset := k * 4
		pixels[offset] = roundi(cover * 255.0)
		pixels[offset+1] = roundi(rain * 255.0)
		pixels[offset+3] = roundi(mist * 255.0)

	func store_ground(k:int, snowpack:float, soil_water:float)->void:
		snow[k] = snowpack
		wetness[k] = soil_water
		pixels[k*4+2] = roundi(snow[k] * 255.0)
		soil_pixels[k] = roundi(wetness[k] * 255.0)

var _state := WeatherGrid.new()
var _forecast := WeatherGrid.new()
var _forecast_rows := 0

func setup(relief, map_seed: int, initial_season: int, initial_term:int = -1) -> void:
	_relief = relief
	season = clampi(initial_season, 0, 3)
	term_index = clampi(initial_term,-1,23)
	hours = 0
	_fraction = 0.0
	_noise.seed = map_seed
	_noise.frequency = 0.027
	_noise.fractal_octaves = 3
	_seed_phase = fposmod(float(map_seed) * 0.754877666, TAU)
	_altitude_km.resize(CELLS)
	_hydro.resize(CELLS)
	_longitude.resize(WIDTH)
	_eastern_weight.resize(WIDTH)
	for col in WIDTH:
		_longitude[col] = _world(col, 0).x
		_eastern_weight[col] = smoothstep(-65.0, 45.0, _longitude[col])
	_forecast_rows = 0
	_state.wetness.fill(0.0)
	for row in HEIGHT:
		for col in WIDTH:
			var k := row * WIDTH + col
			var p := _world(col, row)
			_altitude_km[k] = maxf(0.0, relief.metres_at(p.x, p.y)) / 1000.0
			_hydro[k] = relief.hydro[relief.idx(p.x, p.y)]
	_evolve_rows(true, false, hours, 0, HEIGHT)
	_publish()
	_upload()

func hours_until_next_tick() -> float:
	return 1.0 - _fraction

# Initialise the same terrain and noise, then restore the accumulated soil,
# snow and air fields. The live forecast and its textures must stay untouched.
func forecast_copy():
	var copy = get_script().new()
	copy.setup(_relief, _noise.seed, season, term_index)
	copy.restore_snapshot(snapshot())
	return copy

# At a cell centre the station altitude and grid altitude coincide.
func nearest_precipitation(focus: Vector2) -> Array[Dictionary]:
	var points := {}
	var distances := {}
	for k in CELLS:
		if _hydro[k] != 1 or _state.precip[k] < .18: continue
		var p := _world(k % WIDTH, floori(float(k) / WIDTH))
		var kind := 4 if _state.temperature[k] <= .5 else 2
		var distance := focus.distance_squared_to(p)
		if distance < distances.get(kind, INF):
			distances[kind] = distance
			points[kind] = p
	var sites: Array[Dictionary] = []
	for kind in [2, 4]:
		if points.has(kind):
			sites.append({"title":"此刻落雨的地方" if kind == 2 else "此刻飘雪的地方",
				"position":points[kind], "weather_kind":kind})
	return sites

func advance(dt: float, requested_season: int, requested_term:int = -1) -> void:
	var new_season := clampi(requested_season, 0, 3)
	var new_term := clampi(requested_term,-1,23)
	var changed := new_season != season or new_term != term_index
	if changed:
		season = new_season
		term_index = new_term
		_evolve_rows(false, false, hours, 0, HEIGHT)
		_publish()
	_fraction += maxf(dt, 0.0)
	while _fraction >= 1.0:
		_fraction -= 1.0
		_evolve_rows(false, true, hours + 1, _forecast_rows, HEIGHT)
		hours += 1
		_publish()
		changed = true
	if changed:
		_upload()
	var rows_due := floori(_fraction * HEIGHT)
	if rows_due > _forecast_rows:
		_evolve_rows(false, true, hours + 1, _forecast_rows, rows_due)
		_forecast_rows = rows_due

func _world(col: int, row: int) -> Vector2:
	return (Vector2(col, row) + Vector2(0.5, 0.5)) * CELL - SPAN * 0.5

func _interpolate(field: PackedFloat32Array, gx: float, gy: float) -> float:
	var x := clampf(gx, 0.0, WIDTH - 1.0)
	var y := clampf(gy, 0.0, HEIGHT - 1.0)
	var x0 := floori(x)
	var y0 := floori(y)
	var x1 := mini(x0 + 1, WIDTH - 1)
	var y1 := mini(y0 + 1, HEIGHT - 1)
	var upper := lerpf(field[y0 * WIDTH + x0], field[y0 * WIDTH + x1], x - x0)
	var lower := lerpf(field[y1 * WIDTH + x0], field[y1 * WIDTH + x1], x - x0)
	return lerpf(upper, lower, y - y0)

func _evolve_rows(initial: bool, tick: bool, at_hour: int, first_row: int, end_row: int) -> void:
	# Keep the seasonal field model at each season's opening term. The
	# intervening terms follow the annual temperature curve between these anchors.
	var seasonal: float = RegionalClimate.SEASON_TEMP[season]
	var term_offset := 0.0
	if term_index >= 0:
		var first := season*6
		var next := (first+6)%24
		var correction := lerpf(RegionalClimate.SEASON_TEMP[season]-TERM_TEMP[first],
			RegionalClimate.SEASON_TEMP[(season+1)%4]-TERM_TEMP[next],float(term_index%6)/6.)
		term_offset = TERM_TEMP[term_index]+correction-seasonal
		seasonal += term_offset
	var monsoon: float = MONSOON[season]
	var t := float(at_hour)
	var sun_by_column := PackedFloat64Array()
	sun_by_column.resize(WIDTH)
	for col in WIDTH:
		sun_by_column[col] = cos((Geography.local_hour(t+10., Geography.longitude(_longitude[col])) - 14.0) * TAU / 24.0)
	var old_vapour := _state.vapour
	var old_wetness := _state.wetness
	var old_precip := _state.precip
	var old_snow := _state.snow
	for row in range(first_row, end_row):
		var latitude := _world(0, row).y
		var south := smoothstep(-38.0, 37.0, latitude)
		var base_temp := RegionalClimate.sea_level_mean(latitude, season) + term_offset*(1.15-.50*south)
		var z := latitude + t * monsoon * 0.3
		var wind_across := sin(z * 0.09 + _seed_phase + t * 0.017) * 2.7
		for col in WIDTH:
			var k := row * WIDTH + col
			var east := _eastern_weight[col]
			var water := _hydro[k] != 1
			var marine := _hydro[k] == OCEAN
			var x := _longitude[col] - t * 0.67
			# Travelling pressure lobes carry filaments of moist air eastward.
			var pressure := _noise.get_noise_2d(x, z)
			var front := 0.5 + 0.5 * sin(x * 0.09 + z * 0.065 + pressure * 2.1 + _seed_phase)
			var trough := smoothstep(0.29, 0.92, front)
			var crosswind := _noise.get_noise_2d(x + 162.0, z - 73.0)
			var wind := Vector2(4.1 + trough * 2.4 - south * monsoon * 4.0 + crosswind * 2.0,
				-east * monsoon * 8.5 + wind_across)
			var upstream := Vector2(col, row) - wind.normalized() * 1.5
			var lift := clampf((_altitude_km[k] - _interpolate(_altitude_km, upstream.x, upstream.y)) * 0.42, -0.24, 0.29)
			var supply := 0.29 + east * south * 0.28 + monsoon * east * 0.17
			if water:
				supply += 0.16 if marine else 0.08
			var ambient := clampf(supply + front * 0.35 + pressure * 0.18, 0.13, 0.98)
			var vapour := ambient
			if not initial:
				vapour = old_vapour[k]
				if tick:
					# Roughly 40 km per world unit; displacement is in grid cells.
					var up := Vector2(col, row) - wind * 0.09 / CELL
					vapour = lerpf(_interpolate(old_vapour, up.x, up.y), ambient, 0.17)
					vapour = clampf(vapour - old_precip[k] * 0.018 + old_wetness[k] * 0.009, 0.10, 0.99)
			var solar := sun_by_column[col]
			var temp := base_temp - _altitude_km[k] * 6.0 + pressure * 3.7
			temp += solar * (1.5 if marine else 4.2) * (1.0 - 0.4 * trough)
			if marine:
				temp = lerpf(temp, 17.0 + latitude * 0.15 + seasonal * 0.45, 0.40)
			var saturation := vapour + trough * 0.16 + lift - solar * 0.045
			var cloud := smoothstep(0.40, 0.90, saturation)
			var rain_rate := smoothstep(0.67, 0.97, saturation) * (0.32 + 0.68 * trough)
			var shelter := clampf(-lift * 1.6 + (0.22 if _altitude_km[k] < 0.8 else 0.0), 0.0, 0.65)
			var surface_wind := wind.length() * (1.0 - shelter)
			var near_surface := vapour + old_wetness[k] * 0.12 + (0.08 if water else 0.0)
			var fog := smoothstep(0.49, 0.80, near_surface) * (1.0 - smoothstep(1.5, 8.0, surface_wind))
			fog *= (1.0 - smoothstep(-0.55, 0.65, solar)) * (1.0 - smoothstep(0.05, 0.32, rain_rate))
			_forecast.store_air(k, wind, vapour, temp, cloud, rain_rate, fog)
			var snowpack := old_snow[k]
			var soil_water := old_wetness[k]
			if initial:
				snowpack = smoothstep(1.0, 13.0, -temp) * clampf(vapour * 1.2, 0.0, 1.0)
				soil_water = rain_rate * 0.75
			elif tick:
				var melt := minf(old_snow[k], maxf(0.0, temp + 0.5) * 0.005)
				var accumulation := rain_rate * 0.13 if temp <= 0.5 else 0.0
				var liquid := rain_rate * 0.14 if temp > 0.5 else 0.0
				snowpack = clampf(snowpack + accumulation - melt, 0.0, 1.0)
				soil_water = clampf(soil_water + liquid + melt - (0.012 + maxf(0.0, temp) * 0.001) * (1.0 - vapour), 0.0, 1.0)
			_forecast.store_ground(k, 0.0 if marine else snowpack, soil_water)

func _publish() -> void:
	var previous := _state
	_state = _forecast
	_forecast = previous
	_forecast_rows = 0

func _upload() -> void:
	var image := Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8, _state.pixels)
	var soil := Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_R8, _state.soil_pixels)
	if soil_texture == null:
		soil_texture = ImageTexture.create_from_image(soil)
	else:
		soil_texture.update(soil)
	if texture == null:
		texture = ImageTexture.create_from_image(image)
	else:
		texture.update(image)

# Surface radiative cooling can take a grass blade below the local dew point
# on a humid, quiet night. This diagnostic uses the same hourly air/soil state.
static func dew_on_blades(temp:float, humidity:float, wetness:float, cloud:float, wind:float, solar:float) -> float:
	var near_surface := clampf(humidity + wetness*.12, .10, 1.)
	var dew_point_gap := (1.-near_surface)*18.
	var cooling := 5.2*(1.-smoothstep(-.35,.28,solar))*(1.-.65*cloud)*(1.-.64*smoothstep(2.,9.,wind))
	return smoothstep(.0,1.4,cooling-dew_point_gap)*smoothstep(.0,2.,temp-cooling)

func sample_at(x: float, z: float) -> Dictionary:
	var g := (Vector2(x,z) + SPAN * 0.5) / CELL - Vector2(0.5,0.5)
	var temp := _interpolate(_state.temperature, g.x, g.y)
	# Correct a station reading for its valley or ridge inside the coarse cell.
	var local_km := maxf(0.0, _relief.metres_at(x,z)) / 1000.0
	var mean_winter := RegionalClimate.winter_mean(34.0-z/2.4, local_km*1000.0)
	var winter_zone := RegionalClimate.winter_zone(mean_winter)
	temp -= 6.0 * (local_km - _interpolate(_altitude_km,g.x,g.y))
	var cloud := _interpolate(_state.cloud, g.x, g.y)
	var precip := _interpolate(_state.precip, g.x, g.y)
	var fog := _interpolate(_state.fog, g.x, g.y)
	var kind := 0
	if precip >= 0.18:
		kind = 4 if temp <= 0.5 else 2
	elif fog >= 0.32:
		kind = 3
	elif cloud >= 0.40:
		kind = 1
	var humidity := _interpolate(_state.vapour,g.x,g.y)
	var wetness := _interpolate(_state.wetness,g.x,g.y)
	var wind := Vector2(_interpolate(_state.wind_x,g.x,g.y),_interpolate(_state.wind_z,g.x,g.y))
	var solar := cos((Geography.local_hour(hours+10., Geography.longitude(x)) - 14.) * TAU/24.)
	var dew := dew_on_blades(temp,humidity,wetness,cloud,wind.length(),solar) if kind != 2 and kind != 4 else 0.
	var aggregate := smoothstep(-7., .5, temp)*(.62+.38*precip) if kind == 4 else 0.
	return {"kind":kind, "temp":temp, "cloud":cloud, "precip":precip,
		"season_label":RegionalClimate.season_label(season,winter_zone),
		"foliage_season":RegionalClimate.foliage_season(season,winter_zone), "winter_mean":mean_winter,
		"humidity":humidity, "snow":_interpolate(_state.snow,g.x,g.y),
		"fog":fog, "wetness":wetness, "wind":wind, "dew":dew, "blade_water":maxf(dew,precip if kind == 2 else 0.), "snow_aggregate":aggregate}






# Soil water, humidity and snow remember past weather. A seed and a clock alone
# cannot reconstruct them after a player has advanced the seasons by hand.
const GRID_FIELDS := ["temperature", "vapour", "cloud", "precip", "snow", "fog", "wetness", "wind_x", "wind_z"]

func snapshot() -> Dictionary:
	var grid := {}
	for field in GRID_FIELDS:
		grid[field] = _state.get(field).duplicate()
	grid.pixels = _state.pixels.duplicate()
	grid.soil_pixels = _state.soil_pixels.duplicate()
	return {"grid": grid, "hours": hours, "fraction": _fraction, "season": season, "term": term_index}

func valid_snapshot(data: Dictionary) -> bool:
	if not data.get("hours") is int or data.hours < 0 or not data.get("season") is int or data.season not in [0, 1, 2, 3]:
		return false
	if data.has("term") and (not data.term is int or data.term < -1 or data.term > 23): return false
	if not data.get("fraction") is float or not (data.fraction >= 0.0 and data.fraction < 1.0):
		return false
	if not data.get("grid") is Dictionary:
		return false
	for field in GRID_FIELDS:
		var values: Variant = data.grid.get(field)
		if not values is PackedFloat32Array or values.size() != CELLS:
			return false
		for value in values:
			if not is_finite(value):
				return false
	return data.grid.get("pixels") is PackedByteArray and data.grid.pixels.size() == CELLS * 4 \
		and data.grid.get("soil_pixels") is PackedByteArray and data.grid.soil_pixels.size() == CELLS

func restore_snapshot(data: Dictionary) -> void:
	for field in GRID_FIELDS:
		_state.set(field, data.grid[field].duplicate())
	_state.pixels = data.grid.pixels.duplicate()
	_state.soil_pixels = data.grid.soil_pixels.duplicate()
	hours = data.hours
	season = data.season
	term_index = data.get("term", -1)
	_fraction = data.fraction
	# Incomplete rows are a cache derived from the last published grid.
	_forecast_rows = 0
	advance(0.0, season, term_index)
	_upload()
