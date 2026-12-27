extends SceneTree

var failed:=false

func check(ok:bool,message:String)->void:
	if not ok:
		failed=true
		printerr(message)

func button(root_node:Node,title:String)->Button:
	for node in root_node.find_children("*","Button",true,false):
		if node.text==title: return node
	return null

func _initialize()->void: call_deferred("run")

func run()->void:
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false) # This test steps the journey clock explicitly.
	atlas.automatic=false
	atlas.visit(24)
	check(atlas.district!=null and atlas.district.town_name=="柳溪村","Ride test must start from Liuxi village")
	button(atlas.district.controls,"驿路").pressed.emit()
	check(button(atlas.district.controls,"骑乘启程")!=null,"Post-road panel must offer a ride departure")
	atlas.start_short_ride()
	check(atlas.ride!=null and atlas.ride.short_ride,"Short ride must open the original mount corridor")
	check(atlas.ride.mount.get_node_or_null("MuleRig")!=null,"The pack mule must carry a visible Skeleton3D")
	check(float(atlas.ride.route.length)>200.,"Short ride must sample a real post-road segment")
	await process_frame
	var ride_panel:Control=atlas.ride.controls.get_child(0)
	var journey_panel:Control=atlas.travel_ui.get_child(0)
	check(not ride_panel.get_global_rect().intersects(journey_panel.get_global_rect()),"Ride help must leave the journey buttons unobstructed")
	check(atlas.ride.status.text.contains("/ 0.9 公里"),"Short ride must display its own length")
	var map_distance:float=atlas.distance
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed=true
	atlas._unhandled_input(wheel)
	check(atlas.distance==map_distance and not atlas.planet_entry_pending,"A trial ride must ignore map zoom")
	atlas.visit(0)
	atlas.open_country(.001)
	check(atlas.country==null and atlas.district==null,"The trial ride must block map transitions")
	var start:Vector3=atlas.ride.mount.position
	var start_along:float=atlas.ride.travelled_m
	atlas._process(1.2)
	check(atlas.ride!=null and atlas.ride.mount.position.distance_to(start)>.4,"The mount must move along the ride segment")
	check(atlas.ride.travelled_m>start_along,"Short ride progress must follow path distance")
	for step in 20:
		if atlas.ride==null: break
		atlas._process(1.)
	check(atlas.ride==null and atlas.district!=null and atlas.district.town_name=="柳溪村","Short ride must return to the same village")
	check(atlas.roads.received.is_empty(),"A short ride must not deliver cargo")
	atlas.start_ride_journey("洛阳")
	check(atlas.ride!=null and not atlas.trip.is_empty(),"Ride departure must keep the journey quote")
	check(float(atlas.ride.route.length)>8000.,"Liuxi to Luoyang ride must follow the multi-kilometre post road")
	check(atlas.ride.route.points.size()>32,"The ride path must keep the bent countryside samples")
	var duration:int=atlas.trip.hours
	var cargo:String=atlas.trip.cargo
	check(cargo=="粟米","Liuxi ride to Luoyang must keep the day's cargo")
	var ride_start:Vector3=atlas.ride.mount.position
	var along_start:float=atlas.ride.travelled_m
	atlas._process(1.)
	check(atlas.ride!=null and atlas.ride.travelled_m>along_start,"Journey ride must advance along the route")
	check(atlas.ride.mount.position.distance_to(ride_start)>.4,"Journey ride must move the mount along the sampled path")
	var paused_at:float=atlas.ride.travelled_m
	var paused_clock:float=atlas.ride.ride_clock
	atlas.travel_pause_button.pressed.emit()
	atlas._process(.5)
	check(atlas.travel_paused and atlas.ride.travelled_m==paused_at and atlas.ride.ride_clock==paused_clock,"Journey pause must freeze both ride clocks")
	check(not atlas.ride.audio.hoof.playing,"Journey pause must stop the hoof loop")
	atlas.travel_pause_button.pressed.emit()
	check(not atlas.travel_paused,"Journey must resume from the same view")
	var mid:Dictionary=preload("res://atlas/post_path.gd").sample(atlas.ride.route,float(atlas.ride.route.length)*.5)
	check(mid.point.distance_to(atlas.ride.route.points[0])>1000.,"The halfway sample must leave the origin gate")
	for step in duration+2:
		if atlas.trip.is_empty(): break
		atlas._process(1.)
	check(atlas.district!=null and atlas.district.town_name=="洛阳","Ride journey must arrive in Luoyang")
	check(atlas.roads.received.get("洛阳")==1 and "粟米" in atlas.district.receipt_label.text,"Ride arrival must keep the existing receipt rules")
	atlas.return_to_map()
	atlas.visit(24)
	atlas.start_ride_journey("洛阳")
	atlas.progress_journey(.6)
	atlas.finish_journey(false)
	check(atlas.district.town_name=="柳溪村" and atlas.roads.received.get("洛阳")==1,"Cancelling a ride must not add another delivery")
	if not failed: print("PASS post-road ride, real route, cargo receipt and cancel")
	quit(1 if failed else 0)
