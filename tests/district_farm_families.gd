extends SceneTree

const Atlas = preload("res://atlas/atlas.tscn")

func _initialize() -> void: call_deferred("run")

func timetick(folk, d, seconds: float, hour: float) -> void:
	folk.street_evening.present(seconds,hour,folk.on_shift,d.land,null,folk.duty_lantern)

func run() -> void:
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	var counted := 0
	var checked := 0
	var seen := {}
	var expected := 0
	var indices := range(atlas.scenario.cities.size())
	if OS.has_environment("WORLD_LIST"):
		indices.clear()
		for n in OS.get_environment("WORLD_LIST").split(","): indices.append(int(n))
	for index in indices:
		var place: String = atlas.scenario.cities[index][0]
		if place == "柳溪村": continue
		assert(atlas.farms.registers.has(place))
		expected += 3 + int(atlas.scenario.cities[index][3])
		atlas.visit(index)
		var d = atlas.district
		var folk = d.households
		var evening = folk.street_evening
		evening.field_weather = {"kind":0,"precip":0.}
		evening.last_time = -1.
		timetick(folk,d,0.,10.)
		assert(folk.people[0][5]=="脚夫" and folk.people[1][5]=="摊主" and folk.people[4][5]=="更夫")
		var families := {}
		var children := []
		for r: Dictionary in evening.routines:
			if r.has("worker_id"): families[r.row[0].get_meta("household")] = r.home
			if not r.has("family_role"): continue
			var member: Node3D = r.row[0]
			var surname: String = member.get_meta("household")
			assert(not seen.has(member.get_meta("person_id")) and families[surname]==r.home and member.visible)
			seen[member.get_meta("person_id")] = true
			var entry: Dictionary = atlas.farms.house_info(place,children.size()).members[2]
			assert(entry.id==member.get_meta("person_id") and folk.family_label(member).contains(str(entry.age)+"岁"+entry.role))
			assert(Vector2(r.position.x,r.position.z).distance_to(Vector2(r.home.origin.x,r.home.origin.z))<5.5)
			if r.family_role=="孩童": assert(member.scale.y<.9)
			else: assert(member.scale.y>.9 and r.sitting)
			children.append(r)
		assert(children.size()==atlas.farms.house_count(place))
		counted += children.size()
		checked += 1
		if place=="洛阳":
			var door: Transform3D = children[0].home
			d.camera.position = door.origin+Vector3(0,3.,6.)
			folk.animate(.1,10.)
			d.fill_follow_menu()
			var found := false
			var menu: PopupMenu = d.follow_menu.get_popup()
			var label: String = folk.family_label(children[0].row[0])
			for item in menu.item_count:
				if menu.get_item_text(item).contains(label): found = true
			assert(found)
			found = false
			for subject: Dictionary in d.observed_people():
				if subject.name==label: found = true
			assert(found)
			var threshold: float = 13.-(preload("res://atlas/map_geography.gd").local_hour(12.,atlas.farms.sites[place].longitude)-12.)
			d.farmsteads.refresh(d,threshold-.01,0)
			var first := {}
			for r: Dictionary in evening.routines:
				if r.has("worker_id"): first[r.worker_id] = r.assigned_plot
			d.farmsteads.refresh(d,threshold+.01,0)
			var switches := 0
			for r: Dictionary in evening.routines:
				if r.has("worker_id") and r.assigned_plot!=first[r.worker_id]: switches += 1
			assert(switches>0)
			for t in 35: timetick(folk,d,(t+1)*.25,10.)
			var start := 9.
			var observed_door := false
			for t in 95:
				timetick(folk,d,start+t*.25,22.)
				for r: Dictionary in children:
					if r.row[0].get_meta("doorway"): observed_door=true
			assert(observed_door)
			for r: Dictionary in children:
				assert(not r.row[0].visible and r.stage=="inside" and r.action.contains("安睡"))
			evening.field_weather = {"kind":4,"precip":.8}
			for t in 75: timetick(folk,d,33.+t*.25,11.)
			for r: Dictionary in children:
				assert(r.row[0].visible and r.stage=="porch" and r.action.contains("避雨雪"))
		atlas.return_to_map()
		await process_frame
	print("PASS %d named children and elders in %d districts, shared real doors, sheltered courtyards, night sleep and minute-accurate field rotation" % [counted,checked])
	assert(counted==expected and counted==seen.size() and checked>0)
	if not OS.has_environment("WORLD_LIST"):
		assert(checked==atlas.scenario.cities.size()-1 and checked==atlas.farms.registers.size())
	quit()
