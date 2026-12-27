extends SceneTree
const Party=preload("res://atlas/road_party.gd")
class Surface:
	extends Node3D
	func surface_y(_p:Vector2):return 0.

func _initialize():run.call_deferred()
func run():
	var road:=Surface.new()
	root.add_child(road)
	var cam:=Camera3D.new()
	road.add_child(cam)
	cam.current=true
	cam.position=Vector3.UP*1.4
	for kind in ["马车","驴车","行人"]:
		var p:=Party.new()
		road.add_child(p)
		p.build(kind,"road-0-17")
		p.set_process(false)
		cam.rotation=Vector3.ZERO
		for i in 8:
			p.position=Vector3(0.,0.,17.+.1*i)
			p.pose(i*.1,true,true,"挽车")
			p._process(1./24.)
			assert(not p.draft and not p.detailed and p.driver.visible)
		# Just outside the edge, load before the leading hoof appears.
		var edge:=cam.project_position(Vector2(root.get_visible_rect().size.x,root.get_visible_rect().size.y*.5),16.)
		p.position=Vector3(edge.x+1.,0.,edge.z)
		p._process(1./24.)
		assert(p.detailed and p.detailed.visible and not p.driver.visible)
		if kind!="行人":
			assert(p.draft and p.draft.visible and not p.far_animal.visible)
			assert(is_equal_approx(p.ground_metres,.7))
		var model=p.detailed
		p.position=Vector3(0.,0.,52.)
		p._process(1./24.)
		assert(not model.visible and p.driver.visible)
		p.position=Vector3(0.,0.,15.)
		cam.look_at(p.position+Vector3.UP)
		p._process(1./24.)
		assert(model==p.detailed and model.visible)
		p.free()
	road.free()
	print("PASS road parties defer unseen rigs, preload at frame edge and reuse across turns")
	quit()
