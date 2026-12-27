extends SceneTree

const Register = preload("res://atlas/world_register.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	var roll := Register.new()
	root.add_child(roll)
	roll.refresh(atlas)
	assert(not roll.body.visible)
	roll.toggle.button_pressed = true
	assert(roll.body.visible and roll.body.text.contains("已到访田庄 0 处"))
	var opening := Register.census(atlas)
	assert(opening.named=={"places":157,"houses":1041,"people":3121,"plots":2520})
	assert(opening.wildlife.deer==0 and atlas.journal.deer_populations.is_empty())
	var routes := 0
	var length := 0.
	var departures := 0
	var moving := 0
	for grade: String in Register.GRADES:
		var row: Dictionary = opening.roads[grade]
		routes += row.routes
		length += row.km
		for kind: String in Register.KINDS:
			departures += row.crews[kind]
			moving += row.rolling[kind]
	var lengths := 0.
	for line: Dictionary in atlas.road_atlas.layout.routes: lengths += line.distances[-1]/1000.
	assert(routes==atlas.scenario.routes.size() and is_equal_approx(lengths,length))
	assert(departures>moving and moving>0)
	assert(opening.workers["马"]==opening.workers["马夫"] and opening.workers["驴"]==opening.workers["赶驴人"])
	assert(departures==opening.workers["马夫"]+opening.workers["赶驴人"]+opening.workers["脚夫"])
	atlas.rural_farms.visit_site(Vector2i.ZERO,100.,3,4,10)
	atlas.local_herd("洛阳")
	var id: String = atlas.country_fauna.make_id(190,Vector2i.ZERO,"鹿",0)
	atlas.country_fauna.disturb(id,"鹿",10.,0.,1.)
	var visit := Register.census(atlas)
	assert(visit.rural=={"places":1,"houses":3,"people":9,"plots":4})
	assert(visit.wildlife.herds==1 and visit.wildlife.deer>0 and visit.wildlife.disturbed==1 and visit.wildlife.alert==1)
	atlas.advance_time(13.)
	var night := Register.census(atlas)
	assert(night.wildlife.alert==0)
	for grade: String in Register.GRADES:
		for kind: String in Register.KINDS: assert(night.roads[grade].rolling[kind]==0)
	var units := 0
	for lot: Dictionary in atlas.roads.freight.loads.values(): units += lot.units
	assert(night.freight.aboard==units and units>0 and night.freight.rolling==0)
	roll.refresh(atlas)
	assert(roll.body.text.contains("已到访田庄 1 处") and roll.body.text.contains("存活 %d 只" % night.wildlife.deer))
	print("PASS map register reads %d residents, %d fields, %d named road workers, %.1f km, registered deer, alarms and physical cargo at work and at rest" % [opening.named.people,opening.named.plots,departures,length])
	print("Opening routes %s, freight %s, working animals %s" % [opening.roads,opening.freight,opening.workers])
	quit()
