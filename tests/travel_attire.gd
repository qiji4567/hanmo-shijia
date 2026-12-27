extends SceneTree
const Walker=preload("res://atlas/walker_body.gd")
const Layers=preload("res://tests/resident_layers.gd")
func _initialize():run.call_deferred()
func flat(_x:float,_z:float)->float:return 0.
func run():
	var body=Walker.new()
	root.add_child(body)
	body.build()
	body.bind_ground(flat)
	var gear=body.gear
	var max_width=0.
	var width_at_speed=0.
	var swing=0.
	var stationary=0.
	for k in 165:
		var moving=k>4 and k<102
		var sprint=k>36 and k<95
		if moving:body.position.z-=(4.5 if sprint else 1.45)/30.
		body.present(moving,1./30.,0.,sprint)
		var suit=body.figure.get_node("Attire")
		var band=suit.get_node("TravelBelt")
		assert(band.skin and band.get_node(band.skeleton)==body.gait.drape)
		assert(body.walker_head.get_node("HairCord").visible)
		var bearing=gear.to_global(gear.HIP-Vector3.UP*.051)
		assert(bearing.distance_to(gear.bag.global_position)<.0001)
		assert(gear.swing.length()<=.411)
		if k%3==0:
			var points=Layers.deform(suit.get_child(0),Transform3D.IDENTITY)
			var width=0.
			for p in points:width=maxf(width,absf(p.x))
			max_width=maxf(max_width,width)
			if sprint:width_at_speed=maxf(width_at_speed,width)
		if k==160:stationary=gear.swing.length()
		swing=maxf(swing,gear.swing.length())
	print("Robe half width ",max_width," at speed ",width_at_speed," swing ",swing," settled ",stationary)
	assert(width_at_speed<.35 and swing>.065 and stationary<.015)
	body.position=Vector3(200.,0.,10.)
	body.present(false,1./30.,0.,false)
	assert(gear.swing==Vector2.ZERO)
	body.free()
	print("PASS skinned waist, moving travel pouch, hem width and teleport reset")
	quit()
