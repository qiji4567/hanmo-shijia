extends SceneTree

const Climate = preload("res://atlas/regional_weather.gd")
const Relief = preload("res://atlas/relief.gd")
const CITIES = [["武威",102.64,37.93],["成都",104.07,30.67],["建业",118.8,32.06],["辽东",123.2,41.3],["交趾",105.96,21.13],["洛阳",112.45,34.62]]
const NAMES = ["晴","云","雨","雾","雪"]
var failed := false

func _initialize() -> void:
	call_deferred("run")

func verify(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL: ", label)
		failed = true

func run() -> void:
	var relief = Relief.new()
	relief.build(190)
	var climate = Climate.new()
	var replay = Climate.new()
	climate.setup(relief,190,0)
	replay.setup(relief,190,0)
	var city_kinds := {}
	for city in CITIES:
		var p: Vector3 = relief.lonlat(city[1],city[2])
		var w: Dictionary = climate.sample_at(p.x,p.z)
		print("%s %s %+.1f°C RH %.1f%% %s" % [city[0],NAMES[w.kind],w.temp,w.humidity*100,w.wind])
		city_kinds[w.kind] = true
	verify(city_kinds.size()>=2,"cities have distinct weather at the default opening")
	var before: Dictionary=climate.sample_at(32.0,2.0)
	climate.advance(0.5,0)
	verify(climate.sample_at(32.0,2.0)==before,"partial hour preserves the state")
	climate.advance(7.5,0)
	for i in 8:
		replay.advance(1.0,0)
	verify(climate.hours==8 and replay.hours==8,"both clocks reach the same hour")
	for point in [Vector2(32.0,2.0),Vector2(-21.0,-14.0),Vector2(-8.0,9.0)]:
		verify(climate.sample_at(point.x,point.y)==replay.sample_at(point.x,point.y),"fixed-step replay")
	verify(climate.sample_at(32.0,2.0)!=before,"fronts evolve")
	climate.advance(.625,0)
	climate.advance(0.,3)
	climate.advance(.375,3)
	replay.advance(1.,3)
	for row in 40:
		for col in 64:
			var x:float=(col+.5)*168./64.-84.
			var z:float=(row+.5)*96./40.-48.
			verify(climate.sample_at(x,z)==replay.sample_at(x,z),"mid-hour season change must discard the partial forecast")
	var water_before: Dictionary=climate.sample_at(32,2)
	climate.advance(0.0,1)
	var water_after: Dictionary=climate.sample_at(32,2)
	verify(is_equal_approx(water_after.snow,water_before.snow) and is_equal_approx(water_after.wetness,water_before.wetness),"season change does not reset accumulated ground conditions")
	climate.setup(relief,190,3)
	# All four stations share the calendar and clock. A southern mountain
	# follows its elevation while the lowland coast retains summergreen cover.
	for station in [["辽东",123.2,41.3,"寒冬",3],["会稽",120.58,30.0,"凉冬",3],
			["南海",113.26,23.13,"暖地凉季",0],["滇西北高地",99.0,28.0,"寒冬",3]]:
		var point: Vector3 = relief.lonlat(station[1],station[2])
		var reading: Dictionary = climate.sample_at(point.x,point.z)
		verify(reading.season_label == station[3] and reading.foliage_season == station[4],station[0]+" local winter")
		if station[0] == "南海":
			verify(reading.kind == 2 and reading.snow == 0.0,"rain and green ground in the southern winter")
		if station[0] == "滇西北高地":
			verify(reading.temp < 0.0 and reading.snow > 0.1,"southern mountain retains snow")
	var winter_kinds := {}
	var positive_snow:=false
	for row in range(0,40,2):
		for col in range(0,64,2):
			var x:float=(col+0.5)*168.0/64.0-84
			var z:float=(row+0.5)*96.0/40.0-48
			var local:Dictionary=climate.sample_at(x,z)
			if relief.hydro[relief.idx(x,z)]!=0:
				winter_kinds[local.kind]=true
				positive_snow = positive_snow or local.snow>0.5
	verify(winter_kinds.has(2) and winter_kinds.has(4) and winter_kinds.has(0),"winter rain, snow and clear coexist on land")
	verify(positive_snow,"snowpack in cold regions")
	var weather_sites := climate.nearest_precipitation(Vector2.ZERO)
	verify(weather_sites.size() == 2, "both rain and snow can be visited in winter")
	for site in weather_sites:
		var p: Vector2 = site.position
		verify(climate.sample_at(p.x, p.y).kind == site.weather_kind, "destination matches current ground weather")
	# Grass cools after dark; falling rain wets it by a separate path.
	verify(Climate.dew_on_blades(12.,.90,.7,.1,1.,-1.)>.5,"dew forms on moist blades after dark")
	verify(Climate.dew_on_blades(12.,.90,.7,.1,1.,1.)==0.,"daylight evaporates dew")
	verify(Climate.dew_on_blades(-4.,.95,.7,.1,1.,-1.)==0.,"no liquid dew on frozen blades")
	print("Winter weather on land: ",winter_kinds.keys())
	var lingering_wetness:=false
	var localized_fog:=false
	var cold_crystals:=false
	var sticky_flakes:=false
	var thawed_ground:=false
	var t=Time.get_ticks_usec()
	for hour in 48:
		var previous:Dictionary=climate.snapshot().grid
		climate.advance(1.0,3)
		for row in range(1,40,3):
			for col in range(1,64,3):
				var x:float=(col+0.5)*168.0/64.0-84
				var z:float=(row+0.5)*96.0/40.0-48
				if relief.hydro[relief.idx(x,z)]==0: continue
				var local:Dictionary=climate.sample_at(x,z)
				lingering_wetness = lingering_wetness or (local.precip<0.05 and local.wetness>0.3)
				localized_fog = localized_fog or local.kind==3
				cold_crystals = cold_crystals or (local.kind==4 and local.snow_aggregate<.25)
				sticky_flakes = sticky_flakes or (local.kind==4 and local.snow_aggregate>.65)
				var cell:=row*Climate.WIDTH+col
				thawed_ground = thawed_ground or (local.precip<.001 and local.snow<previous.snow[cell]-.001 and local.wetness>previous.wetness[cell]+.001)
	verify(cold_crystals and sticky_flakes,"cold snow crystals and near-freezing clustered flakes both occur")
	verify(thawed_ground,"snowmelt without rain can wet the soil")
	verify(lingering_wetness,"soil stays wet after rain has ended")
	verify(localized_fog,"nighttime sheltered cells can form fog")
	print("Mean hourly step including test sampling %.2f ms" % ((Time.get_ticks_usec()-t)/48000.0))
	if not failed: print("PASS regional weather, replay, coexisting climates, water memory")
	quit(1 if failed else 0)

