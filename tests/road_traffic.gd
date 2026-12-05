extends SceneTree

const Roads := preload("res://atlas/post_roads.gd")
const Party := preload("res://atlas/road_party.gd")

func _initialize() -> void:
	var roads := Roads.new()
	var classes := {}
	var kinds := {}
	var ids := {}
	for line in roads.services:
		classes[roads.road_class(line.start,line.end)] = true
		var rows := roads.traffic_on(line.start,line.end,9.)
		var reversed := roads.traffic_on(line.end,line.start,9.)
		for i in rows.size():
			var crew:Dictionary = rows[i]
			assert(not ids.has(crew.id))
			ids[crew.id] = true
			kinds[crew.kind] = true
			assert(crew.progress>=0. and crew.progress<=1.)
			assert(crew.id == reversed[i].id and is_equal_approx(crew.progress+reversed[i].progress,1.))
			assert(crew.forward != reversed[i].forward)
	assert(classes.size()==3 and kinds.size()==3)
	var short_book := Roads.new([["甲",112.,34.,5],["乙",112.1,34.,5]],[["甲","乙"]],{})
	var short_size: int = short_book.services[0].crews.size()
	short_book.set_route_distance("甲","乙",500.)
	assert(short_book.services[0].crews.size()>short_size*5)
	var line = roads.links["洛阳"]["长安"]
	var morning: Array = line.traffic(false,9.-line.solar_offset)
	var next: Array = line.traffic(false,9.01-line.solar_offset)
	var moving := false
	for i in morning.size():
		if morning[i].moving and next[i].moving:
			assert(is_equal_approx(absf(next[i].km-morning[i].km),morning[i].speed_kmh*.01))
			moving = true
	assert(moving)
	for hours in [[12.1,12.9],[18.1,29.9]]:
		var first: Array = line.traffic(false,hours[0]-line.solar_offset)
		var last: Array = line.traffic(false,hours[1]-line.solar_offset)
		for i in first.size():
			assert(not first[i].moving and is_equal_approx(first[i].km,last[i].km))
	var start := 10.
	var earlier := roads.traffic_on("洛阳","长安",start)
	roads.set_closures({"洛阳":"封路"},start)
	var frozen := roads.traffic_on("洛阳","长安",start+30.)
	for i in frozen.size():
		assert(not frozen[i].moving and frozen[i].km==earlier[i].km)
	var saved := roads.traffic_snapshot()
	assert(roads.valid_traffic_snapshot(saved,40.))
	var loaded := Roads.new()
	loaded.restore_traffic(saved)
	loaded.set_closures({},40.)
	roads.set_closures({},40.)
	assert(roads.traffic_on("洛阳","长安",40.)==loaded.traffic_on("洛阳","长安",40.))
	var resumed := roads.traffic_on("洛阳","长安",40.)
	for i in resumed.size(): assert(is_equal_approx(resumed[i].km,frozen[i].km))
	var quote := roads.quote("洛阳","长安",0,0,-1,17.-line.solar_offset)
	assert(quote.hours>100 and roads.journey_fraction(quote,1.)==roads.journey_fraction(quote,13.))
	assert(roads.journey_fraction(quote,quote.hours)==1.)
	var village = roads.links["柳溪村"]["洛阳"]
	var unloaded := false
	var loaded_go := false
	var station_returns := false
	for i in 1000:
		for crew in village.traffic(false,6.+i*.1):
			if crew.kind=="驴车" and not crew.local_haul and crew.moving:
				assert(crew.cargo.is_empty() and crew.units == 0)
				if crew.planned_cargo.is_empty(): unloaded = true
				else: loaded_go = true
			if crew.local_haul and crew.origin.ends_with("郊驿") and crew.moving: station_returns = true
	assert(unloaded and loaded_go and station_returns)
	for kind in kinds:
		var actor := Party.new()
		actor.build(kind)
		actor.pose(2.,true,true)
		assert(actor.person_legs.size()==2)
		if kind!="行人":
			assert(actor.wheels.size()==2 and actor.hooves.size()==4 and actor.load_bags.visible)
			actor.pose(2.,false,false)
			assert(not actor.load_bags.visible and actor.hooves[0].rotation.x==0.)
		actor.free()
	print("PASS %d registered road parties, kilometres, reverse lookup, shifts, closures, full carts, returns and player night stops" % ids.size())
	quit()
