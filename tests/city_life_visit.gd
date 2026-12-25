extends SceneTree

var failed := false
var atlas
var town
var book
var identity:Dictionary

func check(ok:bool, message:String) -> bool:
	if not ok:
		failed = true
		printerr(message)
	return ok

func _initialize() -> void:
	call_deferred("run")

func press(parent:Node, caption:String) -> bool:
	for control in parent.find_children("*","Button",true,false):
		if control.text==caption and control.is_visible_in_tree() and not control.disabled:
			control.pressed.emit()
			return true
	return check(false,"Missing enabled action: "+caption)

func key(code:Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)

func wheel_in() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_UP
	event.position = root.get_visible_rect().size*.5
	event.global_position = event.position
	event.pressed = true
	root.push_input(event,true)

func pick_venue(id:String) -> Dictionary:
	for i in town.city_layout.sites.size():
		var site:Dictionary = town.city_layout.sites[i]
		if site.id == id:
			book.venues.select(i)
			book.venues.item_selected.emit(i)
			check(book.selected_site==i and site.name in book.venue_info.text, "Venue selection must update distance and description")
			return site
	check(false,"Venue not found: "+id)
	return {}

func test_modal() -> void:
	town.select_view(11)
	var bench_view:Transform3D=town.camera.transform
	key(KEY_F10)
	atlas._process(0.)
	check(town.clean_view and not town.controls.visible and not atlas.globe_shortcut.visible,"Street photography must hide both HUD layers")
	key(KEY_M)
	key(KEY_M)
	check(town.clean_view and not town.controls.visible and town.camera.transform.is_equal_approx(bench_view),"Returning from the globe must preserve the clean street shot")
	key(KEY_ESCAPE)
	check(not town.clean_view and town.controls.visible and atlas.district==town,"Escape restores the controls in the same town")
	town.select_view(1)
	press(town,"坊市与百业")
	check(book.visible and "国家 · 汉" in book.area_label.text and "1.00 百万平方公里" in book.area_label.text and "62.0 万平方公里" in book.area_label.text and book.street_map.is_visible_in_tree(),"City book must display nation, capital jurisdiction and street map")
	check(book.venues.item_count==town.city_layout.sites.size(),"Every built service must appear in the register")
	for site in town.city_layout.sites:
		pick_venue(site.id)
	key(KEY_M)
	check(book.visible and atlas.planet == null, "M must not leave the open register")
	key(KEY_ESCAPE)
	check(not book.visible and atlas.district==town and town.is_visible_in_tree(),"Esc must close only the register")
	key(KEY_M)
	check(atlas.planet!=null,"M must work again after the register closes")
	key(KEY_M)
	check(atlas.planet==null and town.camera.current,"Returning from globe must restore current district")

func test_venues_and_route() -> void:
	press(town,"街上步行")
	atlas._process(0.)
	var km:float = atlas.foot_km
	press(town,"坊市与百业")
	var guard := pick_venue("guard")
	press(book,"到门前")
	atlas._process(0.)
	check(not book.visible and town.on_foot and town.local_point().distance_to(guard.entrance)<.01,"Gate visit must place walker at actual entrance")
	check(is_equal_approx(km,atlas.foot_km),"A quick visit across town must add zero travelled kilometres")
	var here:Vector2 = town.local_point()
	press(town,"坊市与百业")
	var school := pick_venue("school")
	press(book,"步行引路")
	atlas._process(.5)
	check(town.on_foot and town.local_point().is_equal_approx(here),"Route guidance must begin at the existing position")
	check(not town.guide.is_empty() and town.guide[-1].distance_to(school.entrance)<.01 and town.street_marker.visible,"Walking route must lead to the school with a visible next waypoint")
	for waypoint:Vector2 in town.guide.duplicate():
		# Advance the walker to each waypoint without changing or clearing the active guide.
		town.walker.position = Vector3(waypoint.x,town.walk_height(waypoint.x,waypoint.y),waypoint.y)
		town.update_activity(.5)
	check(town.guide.is_empty() and str(school.name) in town.dialogue,"Completing all street segments must announce arrival")

func test_outer_resident() -> void:
	press(town,"坊市与百业")
	book.tabs.current_tab = 1
	book.search_name.text="巡吏"
	book.search_name.text_submitted.emit("巡吏")
	check(book.roster.item_count>0, "The directory should find residents by trade")
	for entry in book.roster.item_count:
		check("巡吏" in book.roster.get_item_text(entry), "Trade filter must apply to all results")
	book.search_name.text_submitted.emit("查无此户九千九百")
	check(book.roster.item_count==0 and not book.person_action.is_visible_in_tree(), "An empty search must not navigate to a stale resident")
	book.search_name.clear()
	press(book,"下一页")
	press(book,"下一页")
	var selected := -1
	for i in book.roster.item_count:
		var id:int = book.roster.get_item_metadata(i)
		var person:Dictionary = town.townsfolk.resident_state(id)
		if id>=town.townsfolk.core_count and person.job_id>0 and person.status!="休息" and absf(person.position.z)>2000.:
			book.roster.select(i)
			book.roster.item_selected.emit(i)
			selected=id
			identity=person
			break
	if not check(selected>=0,"The register must list active residents beyond the old 2 km limit"):
		return
	check(book.selected_person==selected and identity.name in book.person_info.text,"Selecting an outer household must show their live details")
	press(book,"查此人岗位")
	check(book.tabs.current_tab==2 and int(book.job_num.value)==identity.job_id,"Resident's job must open its actual job number")
	book.job_num.value=100000
	check("100000" in book.job_info.text and book.job_trade.selected==24,"The final job number must show its corresponding trade and assignment")
	book.tabs.current_tab=1
	book.person_action.pressed.emit()
	check(not book.visible and town.watched==selected and town.target.distance_to(identity.position+Vector3.UP*1.1)<2., "Observation must move to that person's current outer-quarter location")
	for i in 18:
		atlas._process(.1)
	check(town.townsfolk.local_people.has(selected),"Outer household's resident must materialize near the observer")
	for i in 5:
		if town.on_foot: break
		wheel_in()
	atlas._process(.5)
	if check(town.on_foot and town.speak_button.visible,"An on-duty worker within talking range must offer conversation"):
		key(KEY_E)
		atlas._process(.5)
		check("「" in town.dialogue and town.dialogue in town.context_text.text, "E must display the nearby resident's actual reply")

func test_town_edges() -> void:
	town.overview()
	var bounds:Rect2 = town.city_layout.bounds
	for corner in [Vector2(bounds.end.x-45.,bounds.position.y+55.),bounds.position+Vector2(60.,55.)]:
		var displacement := Vector3(corner.x-town.target.x,0.,corner.y-town.target.z)
		town.translate_target(displacement)
		check(atlas.district==town and town.local_point().distance_to(corner)<.05, "Both northern corners must stay playable past the old ±2 km edge")

func test_resident_demographics() -> void:
	var folk=town.townsfolk
	var demographics:={}
	var personalities:={}
	var examples:={}
	for i in folk.population_size():
		var p:Dictionary=folk.resident_profile(i)
		demographics[Vector2i(p.age,p.variant)]=true
		personalities[p.personality]=true
		if p.age in [1,17,100]: examples[Vector2i(p.age,p.variant)]=i
	check(demographics.size()==200,"Luoyang should have both sexes at each age from 1 to 100")
	check(personalities.size()>30,"Independent temperament and interests should give the register varied personalities")
	if not check(examples.size()==6,"Sample residents at ages 1, 17 and 100 must be present"): return
	book.open_book()
	for pair:Vector2i in examples:
		var i:int=examples[pair]
		var resident:Dictionary=folk.resident_state(i)
		check(resident.job_id==0 and resident.personality==folk.resident_profile(i).personality,"Young and very old residents have a daily life with stable personalities instead of scheduled jobs")
		check(resident.age>=18 or resident.relation in ["幼年","未成年"],"Minors cannot be listed as married or single adults")
		book.open_person(i)
		check(book.person_portrait.is_visible_in_tree(),"The photo entry is available for every selected person")
		book.show_portrait()
		var photo:=book.portrait_image.texture as AtlasTexture
		if check(photo!=null,"The photo dialog should load the exact age plate"):
			check(photo.atlas.resource_path.ends_with("age_%03d.jpg"%pair.x) and is_equal_approx(photo.region.position.x,photo.region.size.x*pair.y),
				"The photo selection must match the resident's exact age and sex")
		book.portrait_dialog.hide()
	book.hide()

func test_street_leisure() -> void:
	var leisure=town.leisure
	book.open_book()
	book.tabs.current_tab=1
	for term in ["孩童","老人","单身","官员"]:
		book.search_roster(term)
		check(book.result_count()>0,"Resident directory must find "+term)
	book.search_roster("")
	book.hide()
	var first:int=town.townsfolk.core_count+town.townsfolk.household_count
	var grandmother:Dictionary=town.townsfolk.resident_state(first)
	var child:Dictionary=town.townsfolk.resident_state(first+1)
	check(child.kin==first and grandmother.kin==first+1 and child.home_position==grandmother.home_position,
		"The market family must have reciprocal relationships and the same home")
	check(town.townsfolk.talk_to(first+1,child.position).available,"A child visiting the market can talk in person")
	town.visit_frontage(leisure.venues[0])
	key(KEY_F)
	check(leisure.visible and leisure.picker.selected==0,"F opens the event at the current venue")
	var before:int=leisure.purse.coins
	leisure.update(0.,23.)
	leisure.participate()
	check(leisure.purse.coins==before and not leisure.playing,"A closed market must refuse entry without charging")
	leisure.update(0.,10.)
	press(leisure,"开一局  2 文")
	check(leisure.playing and leisure.purse.coins==before-2,"Starting a round charges exactly two coins")
	for value in [.68,.10,.68]:
		leisure.aim.value=value
		key(KEY_SPACE)
		leisure.update(.55,10.)
	check(not leisure.playing and leisure.hits==2 and leisure.purse.coins==before+1,"Three throws pay once according to the actual score")
	key(KEY_ESCAPE)
	check(not leisure.visible and atlas.district==town,"Esc closes only the street activity")
	var tea_index:int=leisure.venues.find_custom(func(site:Dictionary):return site.id=="tea")
	if not check(tea_index>=0,"Tea service must correspond to a mapped venue"): return
	town.visit_frontage(leisure.venues[tea_index])
	leisure.open_menu()
	leisure.update(0.,10.)
	leisure.participate()
	check(leisure.hint.get("id")=="market","Buying tea at opening time points to the market")
	press(leisure,"沿街去看看")
	check(not leisure.visible and not town.guide.is_empty(),"A rumor offers a working street route")

func run() -> void:
	atlas=preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.jump(1)
	atlas.visit_selected()
	town=atlas.district
	if not check(town!=null and town.town_name=="洛阳","Selected national destination must open the capital"):
		quit(1)
		return
	book=town.city_book
	await process_frame
	test_modal()
	if not failed: test_venues_and_route()
	if not failed: test_outer_resident()
	if not failed: test_street_leisure()
	if not failed: test_resident_demographics()
	if not failed: test_town_edges()
	if not failed:
		press(town,"返回全国")
		check(atlas.district==null and atlas.cam.current,"Leaving the city must restore the national camera")
		await process_frame
		atlas.visit_selected()
		var again:Dictionary = atlas.district.townsfolk.resident_state(identity.index)
		for field in ["name","identity","role","job_id","home","workplace","home_position"]:
			check(again[field]==identity[field],"Returning to the city changed the resident's "+field)
	if not failed:
		print("PASS Luoyang register, 200 age/sex combinations, portraits, street directions, households, jobs, dialogue, city extents and stable return")
	quit(1 if failed else 0)
