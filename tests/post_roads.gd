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
	check(seen.size()==30,"30 地均可经驿路到达")
	check(roads.quote("柳溪村","交趾",0,0).is_empty(),"拒绝非相邻路线")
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
	atlas.visit(24)
	var market=atlas.district.townsfolk
	market.animate(0.,10.)
	check(market.people[1][0].visible,"摊主白天守摊")
	market.animate(0.,23.)
	check(not market.people[1][0].visible and market.duty_lantern.visible and market.people[4][0].visible,"收市与巡更")
	market.animate(0.,7.)
	check(market.people[1][0].visible and not market.duty_lantern.visible,"次日开市")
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
	for step in duration+1:
		if atlas.trip.is_empty(): break
		atlas._process(1.)
	check(atlas.district.town_name=="洛阳" and atlas.climate.hours==duration+spent and atlas.roads.received.get("洛阳")==1,"实际到达并交货")
	check("粟米" in atlas.district.receipt_label.text,"到货回执")
	atlas.return_to_map()
	atlas.visit(24)
	check("随行乡货" not in atlas.district.quote_label.text,"查看地点不重置当日货源")
	atlas.return_to_map()
	atlas.regenerate()
	check(atlas.roads.received.is_empty(),"重新生成开新账")
	if not failed: print("PASS connected routes, shifts, quote, cancellation, elapsed time, delivery and reset")
	quit(1 if failed else 0)
