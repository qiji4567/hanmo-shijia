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
	atlas.automatic=false
	atlas.visit(24)
	check(atlas.district!=null and atlas.district.town_name=="柳溪村","Ride test must start from Liuxi village")
	button(atlas.district.controls,"驿路").pressed.emit()
	check(button(atlas.district.controls,"骑乘启程")!=null,"Post-road panel must offer a ride departure")
	atlas.start_short_ride()
	check(atlas.ride!=null and atlas.ride.short_ride,"Short ride must open the original mount corridor")
	check(atlas.ride.mount.get_node_or_null("MuleRig")!=null,"The pack mule must carry a visible Skeleton3D")
	check(float(atlas.ride.route.length)>200.,"Short ride must sample a real post-road segment")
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
