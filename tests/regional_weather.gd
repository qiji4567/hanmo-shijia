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
	print("Winter weather on land: ",winter_kinds.keys())
	var lingering_wetness:=false
	var localized_fog:=false
	var t=Time.get_ticks_usec()
	for hour in 48:
		climate.advance(1.0,3)
		for row in range(1,40,3):
			for col in range(1,64,3):
				var x:float=(col+0.5)*168.0/64.0-84
				var z:float=(row+0.5)*96.0/40.0-48
				if relief.hydro[relief.idx(x,z)]==0: continue
				var local:Dictionary=climate.sample_at(x,z)
				lingering_wetness = lingering_wetness or (local.precip<0.05 and local.wetness>0.3)
				localized_fog = localized_fog or local.kind==3
	verify(lingering_wetness,"soil stays wet after rain has ended")
	verify(localized_fog,"nighttime sheltered cells can form fog")
	print("Mean hourly step including test sampling %.2f ms" % ((Time.get_ticks_usec()-t)/48000.0))
	if not failed: print("PASS regional weather, replay, coexisting climates, water memory")
	quit(1 if failed else 0)

