extends SceneTree

const Almanac = preload("res://atlas/almanac.gd")
var failed := false

func check(ok:bool,message:String) -> void:
	if not ok:
		printerr(message)
		failed = true

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	var menus:Array[Node] = atlas.atlas_ui.find_children("*","MenuButton",true,false)
	var menu := menus.filter(func(button:MenuButton): return button.text=="节气").front() as MenuButton
	var popup := menu.get_popup()
	var hour := fposmod(atlas.calendar,24.0)
	for index in 24:
		var group := popup.get_item_submenu_node(floori(float(index)/6.0))
		group.id_pressed.emit(group.get_item_id(index%6))
		check(Almanac.term_at(atlas.calendar) == index,"Seasonal menu skipped term %d" % index)
		check(atlas.status.text.contains(Almanac.TERMS[index]),"Map caption after term change")
		check(atlas.climate.term_index == index and is_equal_approx(fposmod(atlas.calendar,24.0),hour),
			"Climate and time of day after term change")
	atlas.calendar = Almanac.YEAR_HOURS - 0.25
	atlas.advance_time(0.25)
	check(atlas.season == 0 and atlas.climate.term_index == 0,"Natural winter to spring rollover")
	var summer := Almanac.sample(9*Almanac.TERM_HOURS+12,38,103)
	var winter := Almanac.sample(21*Almanac.TERM_HOURS+12,38,103)
	var night := Almanac.sample(0,38,103)
	check(summer.sun_dir.y > winter.sun_dir.y and winter.sun_dir.y > 0.0 and night.sun_dir.y < 0.0,
		"Sun height at the solstices and midnight")
	check(is_equal_approx(Almanac.phase_at(10.0),Almanac.phase_at(10.0+24.0*Almanac.LUNATION)),
		"Lunar phase cycle")
	for city in preload("res://atlas/settlement_catalog.gd").CITIES:
		for term in 24:
			var morning:float=term*Almanac.TERM_HOURS+10.0
			var delay:=Almanac.hours_until_dusk(morning,city[2],city[1])
			var sun:Vector3=Almanac.sample(morning+delay,city[2],city[1]).sun_dir
			check(delay>=0.0 and delay<14.0 and sun.x<0.0 and sun.y>-.12 and sun.y<.02,
				"Missing evening at %s in term %d" % [city[0],term])
	check(Almanac.hours_until_dusk(9*Almanac.TERM_HOURS,90.,0.)<0.0,"No sunset during polar day")
	if not failed: print("PASS all 24 selectable solar terms, climate synchronization, lunar cycle and seasonal sunlight")
	quit(1 if failed else 0)
