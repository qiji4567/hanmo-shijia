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
	# Wuwei has no matching rain night in the opening 40 days (seed 190).
	atlas.visit(8)
	check(atlas.district.town_name=="武威","Check the dry settlement in the default scenario")
	var weather_before:Dictionary=atlas.climate.snapshot()
	var calendar_before:float=atlas.calendar
	var village_before:int=atlas.village_world.state.hour
	var prior_view:int=atlas.district.selection
	var prior_target:Vector3=atlas.district.target
	var dry_menu:OptionButton=atlas.district.viewpoint
	var rain_index:=dry_menu.get_item_index(atlas.district.RAIN_NIGHT_VIEW)
	dry_menu.select(rain_index)
	dry_menu.item_selected.emit(rain_index)
	check(atlas.district.selection==prior_view and dry_menu.get_selected_id()==prior_view and atlas.district.target==prior_target,
		"An unavailable rain night must restore the previous menu item and camera")
	check(atlas.climate.snapshot()==weather_before and atlas.calendar==calendar_before and atlas.village_world.state.hour==village_before,
		"An unsuccessful forecast must leave the village and weather clocks intact")
	check(atlas.district.arrived_note.contains("未找到"),"Explain the unavailable rain night")
	atlas.return_to_map()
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
	check(dusk_hour>=15. and dusk_hour<=18.,"The opening spring day in Luoyang should reach dusk by 18:00")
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
	# Use the menu signal, whose list index differs from the camera ID.
	atlas.district.term_requested.emit(8)
	var start:float=atlas.calendar
	var clock:int=atlas.climate.hours
	var village_clock:int=atlas.village_world.state.hour
	var menu:OptionButton=atlas.district.viewpoint
	var index:=menu.get_item_index(atlas.district.DUSK_VIEW)
	menu.select(index)
	menu.item_selected.emit(index)
	var summer_sun:Vector3=atlas.Almanac.sample(atlas.calendar,city[2],city[1]).sun_dir
	check(atlas.calendar-start<=24. and atlas.climate.hours-clock<=24 and atlas.village_world.state.hour-village_clock<=24,
		"Seeking summer dusk must not spend weeks of simulation time")
	check(summer_sun.x<0. and summer_sun.y>-.12 and summer_sun.y<.02,"Summer dusk must be near sunset in the west")
	check(atlas.district.world_hour==atlas.atmosphere_time+10.,"District must see the new clock immediately")
	var same_evening:float=atlas.calendar
	atlas.apply_cinematic_slice("dusk")
	check(atlas.calendar==same_evening,"Selecting dusk again must not advance the clock")
	if not failed: print("PASS Luoyang dusk and rain-night cinematic slices")
	quit(1 if failed else 0)
