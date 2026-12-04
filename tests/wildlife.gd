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
	var species=preload("res://atlas/field_species.gd")
	for kind in ["fox","boar","yak"]:
		var animal:Dictionary=species.spawn(wildlife,kind,Vector3.ZERO,.4)
		var mesh:MeshInstance3D=animal.walker
		var leg_weights:=Array(mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2])
		check(leg_weights.any(func(w:Vector2):return w.x==1.) and leg_weights.any(func(w:Vector2):return w.x==2.),
			"Missing diagonal foot groups for "+kind)
		var active_hour:=19.5 if kind=="fox" else 10.
		species.animate(animal,12.,4,active_hour,0.)
		var previous:Vector3=animal.body.position
		species.animate(animal,12.01,4,active_hour,0.)
		var travel:Vector3=(animal.body.position-previous).normalized()
		check(travel.dot(animal.body.basis.x.normalized())>.98,"Walking backwards: "+kind)
	if not failed: print("PASS feeding, roosts, patrols, diagonal foot groups and travel headings")
	wildlife.free()
	quit(1 if failed else 0)
