extends SceneTree
const Space=preload("res://atlas/pedestrian_space.gd")
const Party=preload("res://atlas/road_party.gd")
func _initialize():run.call_deferred()
func run():
	var loaded=0
	for kind in ["马车","驴车","行人"]:
		var actor=Party.new()
		root.add_child(actor)
		actor.build(kind)
		actor.position=Vector3(3.,0.,-5.)
		var scale_m=Party.DONKEY_SCALE if actor.donkey else 1.
		for k in 8:
			actor.rotation.y=TAU*k/8.
			for z in ([-2.5,-1.92,-1.1,-.38,.0,.61,.95] if actor.neck else [0.]):
				var origin=actor.to_global(Vector3(-2.36,0.,z*scale_m))
				var move=actor.basis.x*5.
				var traffic=Space.traffic_space(origin,move,{"actor":actor})
				var step=Space.clip(origin,move,[],traffic)
				var hit=actor.to_local(origin+step)
				assert(hit.x<-.45 and hit.x> -1.2)
				if z==-1.92:assert(hit.x<-.83)
				assert(Space.clip(origin+step,-move,[],Space.traffic_space(origin+step,-move,{"actor":actor})).is_equal_approx(-move))
				loaded+=1
		actor.hide()
		assert(Space.traffic_space(actor.position,Vector3.ONE,{"actor":actor}).is_empty())
		actor.free()
	print("PASS ",loaded," vehicle side approaches, rotation, walking parties, cart wheels, retreat, hidden")
	quit()
