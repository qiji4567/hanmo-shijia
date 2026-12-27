extends SceneTree
## Exercise the normal district's local solar lunch slot under clear skies.
func _initialize():call_deferred("run")

func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	var total:=0
	var checked:=0
	var ranks={}
	var indices:=range(atlas.scenario.cities.size())
	if OS.has_environment("WORLD_LIST"):
		indices.clear()
		for n in OS.get_environment("WORLD_LIST").split(","):indices.append(int(n))
	var expected:=indices.size()
	for index in indices:
		atlas.visit(index)
		var d=atlas.district
		var folk=d.households
		# Liuxi's meal has a real inventory and is tested in village_evening.
		assert(d.town_name==atlas.scenario.cities[index][0])
		if folk.village_world!=null:
			assert(d.town_name=="柳溪村")
			expected-=1
			atlas.return_to_map()
			await process_frame
			continue
		d.select_view(1)
		d.street()
		var shifts=folk.street_evening
		shifts.field_weather={"kind":0,"precip":0.}
		shifts.last_time=-1.
		folk.animate(0.,12.4)
		var count:=0
		var t:=0.
		for r in shifts.routines:
			if r.row[5]!="农人" or r.get("field_off",false):continue
			var actor=r.row[0]
			d.camera.global_position=actor.global_position+Vector3(1.,1.,1.5)
			d.camera.look_at(actor.global_position+Vector3.UP*.8)
			t+=.1
			folk.animate(t,12.4)
			assert(r.stage=="meal" and r.eating and r.sitting)
			assert(r.meal!=null and r.meal.is_visible_in_tree() and r.meal.has_meta("simple_bowl"))
			assert(r.visual.active)
			var tool=actor.get_meta("field_tool")
			assert(tool.visible and tool.get_node("Sickle").visible==r.after_lunch_sickle)
			if tool.visible:assert(tool.global_transform.is_equal_approx(r.planted))
			var body=r.visual.model
			assert(body.activity=="eat" and body.kneel>.98 and body.rig.get_bone_count()==39)
			assert(r.meal.global_position.distance_to((body.palm(0)+body.palm(1))*.5)<.05)
			total+=1
			count+=1
		assert(count>0,d.town_name)
		d.camera.global_position=Vector3(0,200,0)
		folk.animate(t+.1,12.4)
		for r in shifts.routines:
			if r.row[5]=="农人":assert(not r.meal.has_meta("simple_bowl"))
		folk.animate(t+.2,13.1)
		for r in shifts.routines:
			if r.row[5]=="农人":assert(not r.meal.visible)
		print(d.town_name," lunch ",count)
		checked+=1
		ranks[d.town_rank]=true
		atlas.return_to_map()
		await process_frame
	assert(checked==expected and ranks.size()==7)
	if not OS.has_environment("WORLD_LIST"):assert(checked==atlas.scenario.cities.size()-1)
	print("PASS ",total," lunches in ",checked," districts, all seven tiers, remote props restored, work resumed")
	quit()
