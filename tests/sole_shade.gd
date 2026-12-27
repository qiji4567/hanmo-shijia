extends SceneTree
const Walker=preload("res://atlas/walker_body.gd")
func _initialize():run.call_deferred()
func flat(_x:float,_z:float)->float:return .0
func run():
	var actor=Walker.new()
	root.add_child(actor)
	actor.build()
	actor.bind_ground(flat)
	var gait=actor.gait
	var shadow=gait.ground_shade
	var lift=0
	var gentle=0
	var air=0
	var planted=0
	var peak=.0
	for k in 240:
		var t=float(k)/60.
		var walk=clampf(t-.45,.0,1.55)
		var run=clampf(t-2.,.0,1.4)
		actor.figure.position=Vector3.FORWARD*(walk*1.23+run*4.1)
		gait.drive(actor.row,t,t>.45 and t<3.4,actor,Vector2.ZERO,t>2.)
		assert(shadow.visible and shadow.multimesh.visible_instance_count==shadow.used and shadow.used<=5)
		for j in 2:
			var heel=shadow.rear[j]
			var toe=shadow.fore[j]
			peak=maxf(peak,toe-heel)
			if heel<.27 and toe>.55:lift+=1
			if heel>.54 and toe>.56:planted+=1
			if heel<.02 and toe<.02:air+=1
			if heel>.19 and heel<.44:gentle+=1
	print("Planted ",planted," ball only ",lift," fading ",gentle," flight ",air," max difference ",peak)
	assert(lift>5 and air>8 and planted>70 and gentle>7)
	gait.relax()
	assert(not shadow.visible)
	actor.free()
	print("PASS support shade, heel-off, flight, fading and distance release")
	quit()
