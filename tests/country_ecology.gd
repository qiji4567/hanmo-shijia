extends SceneTree

const Ecology = preload("res://atlas/country_ecology.gd")
const Settlement = preload("res://atlas/country_settlement.gd")
const Life = preload("res://atlas/country_life.gd")
const SEED := 190

# A fixed glade, wetland and woodland share a tile. The same checks also run in
# whole water and alpine tiles, where there must be no crops or households.
class TestLand:
	extends RefCounted
	var uniform_biome := ""
	var centre := Vector2.ZERO
	var grid_offset := Vector2i.ZERO

	func height_at(x:float,z:float) -> float:
		return 2.0 + sin((x-centre.x)*0.004)*0.24 + sin((z-centre.y)*0.011)*0.16

	func water_height_at(_x:float,_z:float) -> float:
		return 2.15

	func is_marine(_x:float,_z:float) -> bool:
		return uniform_biome == "water"

	func habitat_at(x:float,_z:float) -> String:
		if not uniform_biome.is_empty():
			return uniform_biome
		if x < centre.x-155.0: return "water"
		if x < centre.x-100.0: return "shore"
		if x > centre.x+110.0: return "woodland"
		return "plain"

var failed := false

func check(ok:bool, message:String) -> void:
	if not ok:
		printerr(message)
		failed = true

func _initialize() -> void:
	call_deferred("run")

func build_tile(land,cell:Vector2i) -> Node3D:
	var tile := Node3D.new()
	root.add_child(tile)
	var settlement := Settlement.new()
	var ecology := Ecology.new()
	var life := Life.new()
	# Modules are siblings, positioned at the tile's centre by the streaming view.
	for child in [settlement,ecology,life]:
		tile.add_child(child)
		child.position = Vector3(cell.x*512,0,cell.y*512)
	settlement.build(land,cell,SEED)
	ecology.build(land,cell,SEED,settlement)
	life.build(land,cell,SEED,settlement)
	life.present(0,0,10,{})
	return tile

func inspect_mosaic(land:TestLand,cell:Vector2i) -> Array:
	var tile := build_tile(land,cell)
	var settlement = tile.get_child(0)
	var ecology = tile.get_child(1)
	var life = tile.get_child(2)
	check(not settlement.anchors.is_empty(), "Occupied glade should produce a household")
	var snapshot: Array = [settlement.footprints.duplicate()]
	check(life.people.size() >= 4,"Expected farmers, traders and transport")
	for person in life.people:
		snapshot.append(person.actor.position.snappedf(0.001))
		snapshot.append(person.activity)
		if person.actor.visible:
			var p:Vector3 = person.actor.global_position
			check(land.habitat_at(p.x,p.z) == "plain","Village worker left the glade")
			check(absf(p.y-land.height_at(p.x,p.z)) < 0.02,"Actor left local terrain")
	var counts := {}
	for group in ecology.find_children("*","MultiMeshInstance3D",true,false):
		for key in ["limbs","pine","leaf","grass","reeds","rock"]:
			if group.multimesh.mesh != ecology.shapes[key]:
				continue
			counts[key] = group.multimesh.instance_count
	check(counts.get("limbs",0)>0 and counts.get("leaf",0)>0 and counts.get("reeds",0)>0,
		"Glade and bank should show tree branches, leaf canopies and reed beds")
	snapshot.append(counts)
	check(not ecology.herd.is_empty() and not ecology.birds.is_empty() and not ecology.fish.is_empty(),"Mixed tile lacks deer, shore birds or fish")
	for deer in ecology.herd:
		var p:Vector3 = deer.body.global_position
		check(land.habitat_at(p.x,p.z) in ["plain","woodland"] and not settlement.occupied(p.x,p.z),"Grazing deer overlapped a marsh or village")
		snapshot.append(deer.home)
	for bird in ecology.birds:
		var p:Vector2 = bird.roost + Vector2(ecology.position.x,ecology.position.z)
		check(land.habitat_at(p.x,p.y)=="shore" and not settlement.occupied(p.x,p.y),"Shore bird lacks a dry roost")
		snapshot.append(bird.roost)
	for fish in ecology.fish:
		var p:Vector3 = fish.ring.global_position
		check(land.habitat_at(p.x,p.z) == "water", "Fish school spawned on land")
		snapshot.append(fish.ring.position)
	ecology.present(0,3,23,{"snow":0.7})
	check(not ecology.deciduous.visible and ecology.pine_material.get_shader_parameter("snow")>0.6,"Winter canopy or snow failed")
	for bird in ecology.birds:
		check(absf(bird.body.position.y - ecology.height(bird.roost) - 0.32) < 0.01,"Night bird left its roost")
	ecology.present(0,0,10,{})
	check(ecology.deciduous.visible,"Canopy did not regrow")
	life.present(0,0,23,{})
	for person in life.people:
		if person.actor.visible:
			check(person.activity == "巡夜","Night shift exposed a daytime worker")
	if cell == Vector2i.ZERO and not ecology.herd.is_empty() and not ecology.birds.is_empty():
		check_approach(ecology)
	tile.free()
	return snapshot

func check_approach(ecology) -> void:
	var eye := Camera3D.new()
	ecology.add_child(eye)
	eye.make_current()
	var deer:Dictionary = ecology.herd[0]
	var p:Vector2 = deer.home - deer.dir*3.0
	eye.position = Vector3(p.x,ecology.height(p)+1.68,p.y)
	ecology.present(1.5,0,10,{})
	check(deer.head.rotation.z>0 and Vector2(deer.body.position.x,deer.body.position.z).distance_to(p)>6.0,
		"Approaching a deer should raise its head and move it away along its glade")
	var bird:Dictionary = ecology.birds[0]
	p = bird.roost
	eye.position = Vector3(p.x,ecology.height(p)+1.68,p.y)
	ecology.present(1.0,0,23,{})
	check(bird.body.position.y>ecology.height(p)+4.0,"Shore bird did not take flight")
	eye.free()
	ecology.present(10.0,0,23,{})
	check(is_equal_approx(bird.body.position.y,ecology.height(p)+0.32),"Shore bird did not return to its original roost")

func check_wilderness(biome:String) -> void:
	var land := TestLand.new()
	land.uniform_biome = biome
	var tile := build_tile(land,Vector2i.ZERO)
	var town = tile.get_child(0)
	var ecology = tile.get_child(1)
	var life = tile.get_child(2)
	check(town.anchors.is_empty() and town.footprints.is_empty() and town.get_child_count()==0,
		"House, road or crop geometry found in " + biome)
	check(life.people.is_empty() and life.routes.is_empty(),"Residents found in " + biome)
	for group in ecology.find_children("*","MultiMeshInstance3D",true,false):
		check(biome != "water" and group.multimesh.mesh not in [ecology.shapes.limbs,ecology.shapes.reeds,ecology.shapes.pine],
			"Terrestrial plants in water, or trees/reeds above treeline")
	check(ecology.herd.is_empty() and ecology.birds.is_empty(),"Lowland wildlife in " + biome)
	check(ecology.fish.is_empty(),"Freshwater fish found above treeline or in the open sea")
	tile.free()

func check_geography() -> void:
	var data := preload("res://atlas/relief.gd").new()
	data.build(SEED)
	var land := preload("res://atlas/country_land.gd").new()
	# East China Sea, Tibetan Plateau and the Taklamakan interior.
	for sample in [[Vector2(126,30),"water"],[Vector2(91,32.7),"highland"],[Vector2(83,38),"arid"]]:
		var lonlat:Vector2 = sample[0]
		var map := Vector2((lonlat.x-103.0)*2.8,(34.0-lonlat.y)*2.4)
		land.setup(data,map,SEED)
		var point := land.from_map(map)
		check(land.habitat_at(point.x,point.y) == sample[1],"Unexpected atlas habitat at " + str(lonlat))
	land.free()

func run() -> void:
	check_geography()
	var land := TestLand.new()
	var first := inspect_mosaic(land,Vector2i.ZERO)
	var again := inspect_mosaic(land,Vector2i.ZERO)
	check(first == again,"Reloading changed houses, vegetation, residents or animals")
	# Another point of entry loads this same world cell at a different local origin.
	var shifted_cell := Vector2i(1,-1)
	land.grid_offset = -shifted_cell
	land.centre = Vector2(shifted_cell)*512.0
	var shifted := inspect_mosaic(land,shifted_cell)
	check(first == shifted,"Changing map entry point changed the same world tile")
	check_wilderness("water")
	check_wilderness("highland")
	if not failed:
		print("PASS streamed habitats, village occupations, animal placement, seasonal cover and deterministic reload")
	quit(int(failed))
