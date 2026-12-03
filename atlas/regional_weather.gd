extends RefCounted

# One clock tick is one simulated hour. Grid values describe cell centres.
const WIDTH := 64
const HEIGHT := 40
const CELLS := WIDTH * HEIGHT
const SPAN := Vector2(168.0, 96.0)
const CELL := Vector2(SPAN.x / WIDTH, SPAN.y / HEIGHT)
const OCEAN := 0
const SEASON_TEMP := [0.0, 9.0, 1.0, -11.0]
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
	var seasonal: float = TERM_TEMP[term_index] if term_index >= 0 else SEASON_TEMP[season]
	var monsoon: float = MONSOON[season]
	var t := float(at_hour)
	var sun_by_column := PackedFloat64Array()
	sun_by_column.resize(WIDTH)
	for col in WIDTH:
		sun_by_column[col] = cos((t + 10.0 + _longitude[col] / 42.0 - 14.0) * TAU / 24.0)
	var old_vapour := _state.vapour
	var old_wetness := _state.wetness
	var old_precip := _state.precip
	var old_snow := _state.snow
	for row in range(first_row, end_row):
		var latitude := _world(0, row).y
		var south := smoothstep(-38.0, 37.0, latitude)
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
			var temp := 13.0 + latitude * 0.26 - _altitude_km[k] * 6.0
			temp += seasonal * (0.65 + 0.50 * (1.0 - south)) + pressure * 3.7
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

func sample_at(x: float, z: float) -> Dictionary:
	var g := (Vector2(x,z) + SPAN * 0.5) / CELL - Vector2(0.5,0.5)
	var temp := _interpolate(_state.temperature, g.x, g.y)
	# Correct a station reading for its valley or ridge inside the coarse cell.
	var local_km := maxf(0.0, _relief.metres_at(x,z)) / 1000.0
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
	return {"kind":kind, "temp":temp, "cloud":cloud, "precip":precip,
		"humidity":_interpolate(_state.vapour,g.x,g.y), "snow":_interpolate(_state.snow,g.x,g.y),
		"fog":fog, "wetness":_interpolate(_state.wetness,g.x,g.y),
		"wind":Vector2(_interpolate(_state.wind_x,g.x,g.y),_interpolate(_state.wind_z,g.x,g.y))}





