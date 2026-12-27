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
	for key in ["road-0-41","road-0-42","road-0-17"]:
		var attributes=[]
		for offset in [0.,278.]:
			var p=Party.new()
			road.add_child(p)
			p.build("行人",key)
			p.set_process(false)
			var peak=0.
			var touch=0
			var worst=0.
			for i in 175:
				p.position=Vector3(offset,0.,offset+i*.043)
				p.pose(i*.043,true,false)
				cam.position=p.position+Vector3(1.,1.,2.)
				cam.look_at(p.position+Vector3.UP)
				p._process(1./24.)
				if p.pack:
					peak=maxf(peak,p.pack.offset.length())
					var b=p.detailed
					if b.hold.y>.99:
						var knot=p.pack.to_global(p.pack.KNOT)
						worst=maxf(worst,knot.distance_to(b.palm(1)))
						touch+=1
			var look=[p.detailed.dress,p.detailed.identifier,p.pack!=null]
			if attributes.is_empty():attributes=look
			assert(attributes==look)
			if p.pack:
				print(key," offset ",peak," hand ",worst," held frames ",touch)
				assert(peak>.002 and peak<.037 and worst<.068 and touch>18)
				cam.position.x+=96.
				p._process(.033)
				assert(not p.detailed.visible and p.detailed.last_ground==Vector3.INF)
				p.position.x+=96.
				p._process(.033)
				assert(p.pack.offset.is_zero_approx())
			else:assert(p.traveler_key%5==0)
			p.free()
	print("PASS stable traveler appearance, bundle inertia, strap reach and re-entry")
	quit()
