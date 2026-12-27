extends SceneTree
const Baskets=preload("res://atlas/porter_baskets.gd")
func _initialize():run.call_deferred()
func run():
	for hz in [24,60]:
		var actor=Node3D.new()
		root.add_child(actor)
		actor.scale=Vector3.ONE*.97
		var bag=Baskets.new()
		actor.add_child(bag)
		var peak=0.
		var gap=0.
		var split=0.
		for k in range(9*hz):
			var t=k/float(hz)
			var walk=minf(t,3.)
			actor.position=Vector3(.025*sin(walk*4.12),.02*cos(walk*8.24),walk*.76)
			actor.rotation.y=PI*smoothstep(3.35,5.5,t)
			bag.update(t)
			var delta=[]
			for i in 2:
				var c=bag.hooks[i]
				var payload=c.to_global(Vector3.DOWN*bag.ARM)
				gap=maxf(gap,payload.distance_to(bag.ends[i]))
				var shift=payload-c.global_position
				delta.append(shift)
				peak=maxf(peak,Vector2(shift.x,shift.z).length())
				assert(shift.y<-.425 and c.global_basis.is_conformal())
				if t>8.8:assert(Vector2(shift.x,shift.z).length()<.003)
			split=maxf(split,delta[0].distance_to(delta[1]))
		print(hz," Hz peak swing ",peak," mismatch ",gap," difference ",split)
		assert(peak>.045 and peak<.16 and gap<.0001 and split>.02)
		actor.position=Vector3(89.,2.,0.)
		bag.update(9.)
		for j in 2:assert(bag.velocity[j].is_zero_approx())
		actor.free()
	print("PASS loaded basket starts, stops, turn, strap length, settling and teleport")
	quit()
