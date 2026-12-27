extends SceneTree
const Party=preload("res://atlas/road_party.gd")
class Surface:
	extends Node3D
	func surface_y(_p:Vector2):return 0.
func _initialize():run.call_deferred()
func run():
	var road=Surface.new()
	root.add_child(road)
	var cam=Camera3D.new()
	road.add_child(cam)
	cam.current=true
	for kind in ["马车","驴车"]:
		var p=Party.new()
		road.add_child(p)
		p.set_process(false)
		p.build(kind,"road-test")
		p.exposure(1,{"wind":Vector2(3.,-.6)})
		var step=0.
		var low=3.
		var high=0.
		var maximum=0.
		var slack=0.
		var avg=0.
		for k in 234:
			var walk=k<72 or k>171
			if walk:step+=.046
			p.position.z=step
			p.pose(step,walk,true,"挽车" if walk else "饮水")
			cam.position=p.position+Vector3(.78,1.3,2.58)
			cam.look_at(p.position+Vector3.UP)
			p._process(1./24.)
			var lead=p.lead
			assert(p.detailed.activity=="lead_cart" and lead.visible)
			assert(lead.chain[0].distance_to(lead.anchor)<.0001)
			assert(lead.chain[-1].distance_to(lead.grip)<.054)
			var distance=0.
			for i in lead.LINKS:
				var size=lead.chain[i].distance_to(lead.chain[i+1])
				assert(is_finite(size) and lead.chain[i].y>.015)
				maximum=maxf(maximum,size-lead.pitch)
				distance+=size
			avg+=absf(distance-lead.pitch*lead.LINKS)
			low=minf(low,lead.anchor.y)
			high=maxf(high,lead.anchor.y)
			if walk:slack=maxf(slack,distance-lead.chain[0].distance_to(lead.chain[-1]))
		print(kind," anchor ",low," .. ",high," max stretch ",maximum," mean error ",avg/234.," slack ",slack)
		assert(low<.3 and high>1.21 and slack>.06)
		assert(maximum<.011 and avg/234.<.012 and p.lead.tail_tip.is_finite())
		cam.position.x+=50.
		p._process(.033)
		assert(not p.lead.visible)
		cam.position.x-=50.
		p._process(.033)
		assert(p.lead.visible and p.lead.chain[0]==p.lead.anchor)
		p.free()
	print("PASS lead attached through walking, watering and re-entry")
	quit()
