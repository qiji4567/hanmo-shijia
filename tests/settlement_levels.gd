extends SceneTree

const Places=preload("res://atlas/settlement_catalog.gd")
const Architecture=preload("res://atlas/city_architecture.gd")
const Townsfolk=preload("res://atlas/district_households.gd")
var failed:=false

func check(condition:bool,message:String)->void:
	if not condition:
		failed=true
		printerr(message)

func _initialize()->void: call_deferred("run")

func run()->void:
	var examples=["柳溪村","桑田乡","河津镇","许县","汉中","成都","洛阳"]
	check(Places.climate_belt("洛阳")==0 and Places.climate_belt("交趾")==1 and Places.climate_belt("敦煌")==2,
		"Central, southern and arid places must keep separate climate belts")
	check(Places.fortified("嵩山寨") and not Places.fortified("柳溪村"),"Mountain stockades must stay distinct from open villages")
	var south_land=preload("res://atlas/district_land.gd").new()
	south_land.build(190,100.)
	var south_model:=Node3D.new()
	root.add_child(south_model)
	Architecture.new().build(south_model,190,"交趾",south_land)
	var north_land=preload("res://atlas/district_land.gd").new()
	north_land.build(190,100.)
	var north_model:=Node3D.new()
	root.add_child(north_model)
	Architecture.new().build(north_model,190,"敦煌",north_land)
	var south_rise:=0.
	var north_rise:=0.
	var south_half:=0.
	var north_half:=0.
	for roof in south_land.weather_roofs:
		south_rise=maxf(south_rise,float(roof.rise))
		south_half=maxf(south_half,float(roof.half.y))
	for roof in north_land.weather_roofs:
		north_rise=maxf(north_rise,float(roof.rise))
		north_half=maxf(north_half,float(roof.half.y))
	check(south_rise>north_rise+.2 and south_half>north_half+.2,
		"Southern halls must keep steeper, deeper roofs than arid northern halls")
	south_model.free()
	north_model.free()
	south_land.free()
	north_land.free()
	var land=preload("res://atlas/district_land.gd").new()
	land.build(190,100.)
	var previous_count:=0
	for rank in examples.size():
		var place:String=examples[rank]
		check(Places.tier(place)==rank,"Place picker rank for "+place)
		var model:=Node3D.new()
		root.add_child(model)
		Architecture.new().build(model,190,place,land)
		var plaque_found:=false
		for child in model.get_children():
			if child is Label3D and child.text==Places.LANDMARKS[rank]: plaque_found=true
		check(plaque_found,"Missing local landmark for "+place)
		check(land.ground_material.get_shader_parameter("walled")==(rank>=Places.Rank.COUNTY),"Ground must follow settlement footprint")
		if rank<Places.Rank.COUNTY:
			check(land.weather_roofs.size()>8,"Rural halls and ward houses must register weather roofs")
		if place=="柳溪村":
			var village_gate:=false
			for child in model.get_children():
				if child is Label3D and child.text=="柳溪村": village_gate=true
			check(village_gate,"Village entrance must keep the place name plaque")
			var gate_roof:=false
			for roof in land.weather_roofs:
				var center:Vector3=roof.center
				if absf(center.z-40.1)<.2 and absf(center.x)<.2:
					gate_roof=true
					break
			check(gate_roof,"Village 里门 must still shelter the passage")
			check(model.get_node_or_null("CourtTrees")!=null,"Village hall court must keep planted trees")
		if place=="洛阳":
			var palace_roof:=false
			for roof in land.weather_roofs:
				var center:Vector3=roof.center
				if absf(center.x)<1. and center.z<-28. and center.z>-38.:
					palace_roof=true
					break
			check(palace_roof,"Capital palace hall must keep a weather roof over the front court")
			check(model.get_node_or_null("CourtTrees")!=null,"Capital palace court must keep planted trees")
		if place=="许县":
			var far_roof:=false
			for roof in land.weather_roofs:
				var center:Vector3=roof.center
				if Vector2(center.x,center.z).length()>240.:
					far_roof=true
					break
			check(far_roof,"County ward houses beyond the old inner radius must still shelter rain")
		var folk=Townsfolk.new()
		model.add_child(folk)
		folk.build(place,land)
		check(folk.people.size()>previous_count,"Larger settlements should have more people")
		previous_count=folk.people.size()
		var carrier=folk.people[0][0]
		var merchant=folk.people[1][0]
		var old_pos:Vector3=carrier.position
		var stall:Vector3=merchant.position
		folk.animate(4.5)
		check(carrier.position.distance_to(old_pos)>1.0,"Carrier must walk along the market road")
		check(merchant.position.is_equal_approx(stall),"Shopkeeper should remain at the stall")
		var watch: Node3D = folk.people[4][0]
		check(folk.people[4][5]=="更夫" and not watch.visible,"Night watchman should sleep after the dawn handover")
		for hour in 24:
			folk.street_evening.last_time = -1.
			folk.animate(5.,float(hour))
			if hour < 5 or hour >= 20:
				check(watch.visible and watch.get_meta("activity")=="提灯巡夜","Night patrol missing at hour %s" % hour)
			elif hour >= 6 and hour < 14:
				check(not watch.visible,"Watchman lacks a daytime sleep period")
			if hour == 2: check(not carrier.visible and not merchant.visible,"Day workers need an overnight sleep period")
		if rank >= Places.Rank.COUNTY:
			folk.street_evening.last_time = -1.
			folk.animate(6.,10.)
			check(folk.people[7][5]=="书吏" and folk.people[7][0].visible,"County office needs a separate daytime clerk")
		if place=="柳溪村" or place=="洛阳":
			var roster = preload("res://atlas/townsfolk.gd").new()
			model.add_child(roster)
			roster.build(place,land)
			roster.set_observer(Vector3(0,0,-26),28.)
			for frame in 18: roster.animate(frame,10.)
			var landmark_seen:=false
			for entry:Dictionary in roster.neighborhood_residents():
				var at:Vector3=entry.position
				if Vector2(at.x,at.z).distance_to(Vector2(0,-23.5))<8.:
					landmark_seen=true
					break
			check(landmark_seen,"Landmark courtyard must show roster residents on duty")
			roster.set_observer(Vector3(0,0,46. if place=="洛阳" else 40.),24.)
			for frame in 18: roster.animate(frame,10.)
			var gate_seen:=false
			for entry:Dictionary in roster.neighborhood_residents():
				var at:Vector3=entry.position
				if Vector2(at.x,at.z).distance_to(Vector2(0,46. if place=="洛阳" else 40.1))<10.:
					gate_seen=true
					break
			check(gate_seen,"South gate or village gate must show roster residents on duty")
		model.free()
	land.free()
	if not failed: print("PASS seven settlement ranks, landmarks, populations and market activity")
	quit(1 if failed else 0)
