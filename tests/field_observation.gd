extends SceneTree

const Species = preload("res://atlas/field_species.gd")
const Sites = preload("res://atlas/field_sites.gd")
var failed := false

func check(ok:bool,reason:String) -> void:
	if not ok:
		failed = true
		printerr(reason)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var atlas = preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.toggle_habitats()
	var stations = atlas.habitats.stations
	check(stations.points.size()==Sites.REGIONS.size(),"Missing regional stop: "+str(stations.titles))
	var seen := {}
	var seen_groups := {}
	for i in stations.points.size():
		atlas.enter_field_site(i+1)
		var country = atlas.country
		var target:Vector3 = stations.points[i]
		check(country.land.to_map(country.center).distance_to(Vector2(target.x,target.z))<.00001,"Field visit changed its geographic coordinates")
		for tile in country.tiles.values():
			var members := {}
			for record in tile[1].specimens:
				var p:Vector3 = record.body.global_position
				var biome:String = country.land.habitat_at(p.x,p.z)
				if biome == "water": biome = "sea" if country.land.is_marine(p.x,p.z) else "fresh"
				check(record.id in Species.POOLS[biome],"Species outside its habitat: "+record.id)
				seen[record.id] = true
				if record.population>0:
					if not members.has(record.id): members[record.id] = []
					members[record.id].append(record)
			for id in members:
				var group:Array = members[id]
				var size:Vector2i = Species.Fauna.ANIMALS[id].size
				check(group.size()>=size.x and group.size()<=size.y,"Wrong group size for "+id)
				var homes := {}
				for member in group:
					check(member.population==group.size(),"Wrong displayed population for "+id)
					homes[member.home] = true
				check(homes.size()==group.size(),"Overlapping group members for "+id)
				if group.size()>1: seen_groups[id] = true
		country.watch_wildlife()
		check(country.observed!=null and country.help.text.contains(Species.ENTRIES[country.observed_kind][0]),"Site had no inspectable specimen: "+stations.titles[i])
		var before:String = country.observed_kind
		country.watch_wildlife()
		if i == 0: check(country.observed_kind!=before,"Observation did not cycle")
		country.closed.emit()
		await process_frame
	var needed := {}
	for pool in Species.POOLS.values():
		for id in pool: needed[id] = true
	for id in needed:
		check(seen.has(id),"Field itinerary lacks "+id)
	for id in ["boar","mallard","mackerel","blue_sheep","pika","sparrow"]:
		check(seen_groups.has(id),"Field itinerary lacks a group of "+id)
	var insect:Dictionary = Species.spawn(atlas,"butterfly",Vector3.ZERO,0.)
	Species.animate(insect,1.,6,12.,0.)
	check(insect.body.visible and insect.body.position.y>.4,"Spring butterfly should visit flowers")
	Species.animate(insect,1.,6,22.,0.)
	check(insect.body.position.y<.02,"Butterfly should rest after sunset")
	Species.animate(insect,1.,21,12.,0.)
	check(not insect.body.visible,"Butterfly should be absent during the winter solstice")
	if not failed: print("PASS seven habitat destinations, population sizes, observation camera and insect phenology")
	atlas.free()
	await create_timer(.15).timeout
	quit(int(failed))
