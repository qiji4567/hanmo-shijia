extends SceneTree

var failed:=false

func check(ok:bool,message:String)->void:
	if not ok:
		failed=true
		printerr(message)

func _initialize()->void: call_deferred("run")

func run()->void:
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.visit(0)
	check(atlas.district!=null and atlas.district.town_name=="洛阳","Luoyang visit must open the capital")
	atlas.district.select_view(atlas.district.DUSK_VIEW)
	atlas._process(.016)
	var dusk_hour:float=fposmod(atlas.atmosphere_time+10.,24.)
	var city=atlas.scenario.cities[0]
	var pos=atlas.relief.lonlat(city[1],city[2])
	var dusk_weather:Dictionary=atlas.climate.sample_at(pos.x,pos.z)
	atlas.add_almanac(dusk_weather,city[2],city[1])
	check(atlas.district.selection==atlas.district.DUSK_VIEW and atlas.district.viewpoint.get_selected_id()==atlas.district.DUSK_VIEW and not atlas.district.on_foot,"Dusk slice must keep the fixed south-gate camera")
	check(dusk_weather.sun_dir.y<.03 and dusk_weather.sun_dir.y>-.14,"Dusk slice must land near sunset")
	check(dusk_hour>=15. and dusk_hour<=18.,"Dusk slice must use the evening calendar")
	atlas.apply_cinematic_slice("rain_night")
	atlas._process(.016)
	var night_hour:float=fposmod(atlas.atmosphere_time+10.,24.)
	var night_weather:Dictionary=atlas.climate.sample_at(pos.x,pos.z)
	atlas.add_almanac(night_weather,city[2],city[1])
	check(atlas.district.selection==atlas.district.RAIN_NIGHT_VIEW and atlas.district.viewpoint.get_selected_id()==atlas.district.RAIN_NIGHT_VIEW and not atlas.district.on_foot,"Rain-night slice must keep the market camera")
	check(night_weather.kind==2 and atlas.district.rain.emitting,"Rain-night slice must reuse the local rain weather")
	check(night_hour>=19. or night_hour<=5.,"Rain-night slice must stay after dusk")
	check(night_weather.sun_dir.y<.05,"Oil lamps must be able to light on the rain-night slice")
	var lit:=false
	for flame in atlas.district.oil_lamps.flames:
		if flame.visible: lit=true
	check(lit,"Rain-night Luoyang must keep the street lamps visible")
	if not failed: print("PASS Luoyang dusk and rain-night cinematic slices")
	quit(1 if failed else 0)
