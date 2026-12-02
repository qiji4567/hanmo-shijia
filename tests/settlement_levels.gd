extends SceneTree

const Places=preload("res://atlas/settlement_catalog.gd")
const Architecture=preload("res://atlas/city_architecture.gd")
const Townsfolk=preload("res://atlas/townsfolk.gd")
var failed:=false

func check(condition:bool,message:String)->void:
	if not condition:
		failed=true
		printerr(message)

func _initialize()->void: call_deferred("run")

func run()->void:
	var examples=["柳溪村","桑田乡","河津镇","许县","汉中","成都","洛阳"]
	var land=preload("res://atlas/district_land.gd").new()
	land.ground_material.shader=preload("res://atlas/district_ground.gdshader")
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
		model.free()
	land.free()
	if not failed: print("PASS seven settlement ranks, landmarks, populations and market activity")
	quit(1 if failed else 0)
