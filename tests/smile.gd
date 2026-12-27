extends SceneTree
const Person=preload("res://luoyang/person.gd")
func _initialize():run.call_deferred()
func run():
	var actor=Person.new()
	var control=Person.new()
	root.add_child(actor)
	root.add_child(control)
	for body in [actor,control]:
		body.build(1,"lin_po".hash(),false)
		body.activity="sift"
	for hz in [24,60]:
		var lag=0.
		var peak=0.
		var drop=0.
		var last=0.
		for k in 5*hz:
			var t=float(k)/hz
			actor.customer.target=Vector3(.33,1.67,-1.4 if t<.5 else 1.4)
			for body in [actor,control]:body.pose(t+5.*float(hz),0.,0.,0.)
			if t<.5:assert(actor.smile<.001)
			peak=maxf(peak,actor.smile)
			lag=maxf(lag,actor.smile-actor.cheek)
			drop=maxf(drop,actor.cheek-actor.smile)
			assert(absf(actor.smile-last)<.16)
			last=actor.smile
			for layer in actor.face_layers:
				assert(layer.get_shader_parameter("warmth").is_equal_approx(Vector2(actor.smile,actor.cheek)))
			assert(control.smile==0. and control.cheek==0.)
		print(hz," peak ",peak," rising difference ",lag," falling difference ",drop)
		assert(peak>.89 and lag>.085 and drop>.073 and last<.001)
	actor.free()
	control.free()
	print("PASS smile follows visitor, cheek delay and release, isolated face controls at 24 and 60 Hz")
	quit()
