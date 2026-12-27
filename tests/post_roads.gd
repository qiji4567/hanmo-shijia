extends SceneTree

const Roads=preload("res://atlas/post_roads.gd")
var failed:=false

func check(ok:bool,message:String)->void:
	if not ok:
		failed=true
		printerr("FAIL ",message)

func _initialize()->void: call_deferred("run")

func button(root_node:Node,title:String)->Button:
	for node in root_node.find_children("*","Button",true,false):
		if node.text==title: return node
	return null

func run()->void:
	var roads=Roads.new()
	var seen:Dictionary={"洛阳":true}
	var pending:Array=["洛阳"]
	while not pending.is_empty():
		var origin:String=pending.pop_back()
		for other in roads.neighbors[origin]:
			check(origin in roads.neighbors[other],"回程必须存在")
			if not seen.has(other):
				seen[other]=true
				pending.append(other)
	var places = preload("res://atlas/settlement_catalog.gd")
	check(seen.size()==places.CITIES.size(),"全部聚落均可经驿路到达")
	check(seen.size()>=120,"一国州郡县城不能只剩三十来处")
	var relief = preload("res://atlas/relief.gd").new()
	relief.build(190)
	var land = preload("res://atlas/country_land.gd").new()
	root.add_child(land)
	land.setup(relief, Vector2.ZERO, 190)
	for place in places.CITIES:
		var mapped: Vector3 = relief.lonlat(place[1], place[2])
		var local: Vector2 = land.from_map(Vector2(mapped.x, mapped.z))
		check(relief.hydro[relief.idx(mapped.x, mapped.z)] != 0 and land.habitat_at(local.x, local.y) != "water",
			str(place[0]) + " 不能落在水面")
	land.free()
	check(roads.quote("嵩山寨","洛阳",0,0).is_empty()==false,"嵩山寨必须连到洛阳")
	check(preload("res://atlas/city_layout.gd").make(0,true).walled,"山寨必须有寨墙")
	check(roads.quote("柳溪村","交趾",0,0).is_empty(),"拒绝非相邻路线")
	var empty_receipt:=roads.receive(roads.quote("洛阳","柳溪村",0,0))
	check("累计 0 批" in empty_receipt and roads.received.is_empty(),"无货到达显示零库存")
	for origin in Roads.GOODS:
		var destination:String=Roads.GOODS[origin][0]
		var dry:=roads.quote(origin,destination,0,0)
		var snow:=roads.quote(origin,destination,4,0)
		check(snow.hours>=dry.hours and dry.hours>=1,"雪天行程")
		var prior:int=roads.received.get(destination,0)
		roads.receive(dry)
		roads.receive(dry)
		check(roads.received[destination]==prior+1,"重复交割")
		check(roads.quote(origin,destination,0,0).cargo=="" and roads.quote(origin,destination,0,1).cargo!="","跨日货源")

	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.visit(25)
	var market=atlas.district.households
	var keeper: Node3D = market.people[1][0]
	market.animate(0.,17.95)
	var stall := keeper.position
	check(keeper.visible,"摊主白天守摊")
	var saw_packing := false
	var saw_walk := false
	var saw_doorstep := false
	var previous := stall
	for frame in range(1,1101):
		var t := frame*.1
		market.animate(t,fposmod(17.95+t/20.,24.))
		var action: String = keeper.get_meta("activity")
		saw_packing = saw_packing or (keeper.visible and action=="收起货摊的包布")
		saw_walk = saw_walk or (keeper.visible and action=="裹着摊布回家" and keeper.position.distance_to(stall)>2.)
		saw_doorstep = saw_doorstep or (keeper.visible and action=="在自家门前收叠包布")
		check(keeper.position.distance_to(previous)<.24,"摊主须按步速回家")
		previous = keeper.position
	check(saw_packing and saw_walk and saw_doorstep,"收摊、步行和门前晚间活动")
	check(not keeper.visible and market.duty_lantern.visible and market.people[4][0].visible,"归户后安歇与巡更")
	var inside := keeper.position
	market.animate(110.,6.95)
	var morning_door := keeper.position
	market.animate(110.01,7.)
	check(keeper.position.distance_to(morning_door)<.25,"跨开市时辰仍从自家门口起步")
	for frame in range(1,801):
		market.animate(110.+frame*.1,7.)
		if keeper.get_meta("activity")=="照看货摊": break
	check(keeper.visible and keeper.position.distance_to(stall)<.3 and not market.duty_lantern.visible,"天亮从住处走回原摊")
	check(inside.distance_to(stall)>4.,"摊主实际走入了另一栋住宅")
	market.animate(191.,23.5)
	check(keeper.visible and keeper.position.distance_to(stall)<.1,"街上快进到深夜仍能看见摊主收摊")
	var crossed := false
	previous = keeper.position
	for frame in range(1,801):
		market.animate(191.+frame*.1,23.5)
		check(keeper.position.distance_to(previous)<.25,"快进后摊主须走完回家路")
		previous = keeper.position
		crossed = crossed or (keeper.visible and keeper.get_meta("doorway"))
		if not keeper.visible: break
	check(crossed and not keeper.visible and keeper.position.distance_to(inside)<.1,"快进后须实际穿门才收起街面模型")
	market.animate(272.,10.)
	check(keeper.position.distance_to(inside)<.25,"快进到早市仍须从住处出门")
	atlas.return_to_map()
	atlas.visit(24)
	button(atlas.district.controls,"驿路").pressed.emit()
	check(atlas.district.road_panel.visible and "粟米" in atlas.district.quote_label.text,"启程预览")
	button(atlas.district.controls,"启程").pressed.emit()
	check(atlas.travel_ui.visible and atlas.district==null,"旅途入口")
	atlas.progress_journey(.6)
	var spent:int=atlas.travelled
	button(atlas.travel_ui,"折返出发地").pressed.emit()
	check(atlas.district.town_name=="柳溪村" and atlas.roads.received.is_empty() and atlas.climate.hours==spent,"折返的时间和账目")
	atlas.start_journey("洛阳")
	var duration:int=atlas.trip.hours
	var dispatch_day:int=atlas.trip.day
	for step in duration+1:
		if atlas.trip.is_empty(): break
		atlas._process(1.)
	check(atlas.district.town_name=="洛阳" and atlas.climate.hours==duration+spent and atlas.roads.received.get("洛阳")==1,"实际到达并交货")
	check("粟米" in atlas.district.receipt_label.text,"到货回执")
	atlas.return_to_map()
	atlas.visit(24)
	check("随行乡货" not in atlas.district.quote_label.text,"查看地点不重置当日货源")
	button(atlas.district.controls,"驿路").pressed.emit()
	button(atlas.district.controls,"启程").pressed.emit()
	check(atlas.trip.get("day",-1)==dispatch_day and atlas.trip.get("cargo","?")=="","同日再次启程无随行乡货")
	for step in int(atlas.trip.get("hours",0))+1:
		if atlas.trip.is_empty(): break
		atlas._process(1.)
	check(atlas.district != null and atlas.district.town_name=="洛阳","同日无货行程到达洛阳")
	if atlas.district != null:
		var receipt:Label=atlas.district.receipt_label
		check(receipt.visible and "累计 1 批" in receipt.text and "入仓" not in receipt.text
			and atlas.roads.received.get("洛阳")==1,"同日无货到达仍显示累计批数")
	atlas.return_to_map()
	atlas.regenerate()
	check(atlas.roads.received.is_empty(),"重新生成开新账")
	if not failed: print("PASS connected routes, shifts, quote, cancellation, elapsed time, delivery and reset")
	quit(1 if failed else 0)
