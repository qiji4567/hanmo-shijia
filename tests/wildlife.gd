extends SceneTree

var failed:=false

func check(condition:bool,message:String)->void:
	if not condition:
		failed=true
		printerr(message)

func _initialize()->void:
	var wildlife=preload("res://atlas/local_wildlife.gd").new()
	root.add_child(wildlife)
	wildlife.build(193)
	check(wildlife.birds.size()==12 and wildlife.wolves.size()==2,"Expected both flocks and the wolf pair")
	for sample in [[2.,"夜栖"],[6.25,"飞行"],[9.,"觅食"],[13.,"午歇"],[16.,"觅食"],[22.,"夜栖"]]:
		wildlife.hour=sample[0]
		wildlife.animate(10.,0.)
		for bird in wildlife.birds:
			check(bird.activity==sample[1],"Incorrect bird activity at %.2f"%sample[0])
			match bird.activity:
				"夜栖","午歇":
					check(bird.body.position.is_equal_approx(bird.perch),"Resting bird must be supported by its branch")
				"飞行":
					check(bird.body.position.y>bird.patch.y+.5,"Departing bird must clear the meadow")
				"觅食":
					check(bird.body.position.is_equal_approx(bird.patch),"Feeding bird must stand on the ground")
	wildlife.hour=10.
	wildlife.animate(10.,0.)
	var den:Vector3=wildlife.wolves[0].body.position
	wildlife.hour=14.
	wildlife.animate(18.,0.)
	check(den.is_equal_approx(wildlife.wolves[0].body.position),"Resting wolf drifted")
	wildlife.hour=19.
	wildlife.animate(22.,0.)
	check(den.distance_to(wildlife.wolves[0].body.position)>2.,"Wolf did not patrol at dusk")
	if not failed: print("PASS wildlife feeding, roosting, flight and wolf patrol")
	wildlife.free()
	quit(1 if failed else 0)
