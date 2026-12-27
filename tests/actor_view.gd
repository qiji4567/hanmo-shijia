extends SceneTree
const View=preload("res://luoyang/actor_view.gd")
class Lane:
	extends Node3D
	func surface_y(_p:Vector2):return 0.
func _initialize():run.call_deferred()
func run():
	var lane=Lane.new()
	root.add_child(lane)
	lane.position=Vector3(310,8,-17)
	var camera=Camera3D.new()
	lane.add_child(camera)
	camera.make_current()
	for kind in ["行人","马车","驴车"]:
		var party=preload("res://atlas/road_party.gd").new()
		lane.add_child(party)
		party.build(kind,"road-0-41")
		party.set_process(false)
		camera.fov=58.
		var previous=null
		for d in [27.,28.3,29.1,27.99,31.8,32.1,30.,27.]:
			camera.position=Vector3.BACK*d
			party._process(1./24.)
			var near=d!=32.1 and d!=30.
			assert(party.detailed.visible==near and party.driver.visible!=near)
			if kind!="行人":assert(party.lead.visible==near)
			if previous!=null:assert(previous==party.detailed)
			previous=party.detailed
		camera.fov=22.
		camera.position=Vector3.BACK*41.
		party._process(1./24.)
		assert(party.detailed.visible and View.detailed(camera,lane.global_position,false))
		if kind!="行人":assert(party.draft.visible and party.lead.visible)
		assert(View.distance2(camera,lane.global_position,true)<View.distance2(camera,lane.global_position))
		camera.position=Vector3.FORWARD*41.
		party._process(1./24.)
		assert(not party.detailed.visible and not View.detailed(camera,lane.global_position,true))
		party.free()
	camera.fov=58.
	camera.position=Vector3.BACK*33.
	assert(View.detailed(camera,lane.global_position,true) and not View.detailed(camera,lane.global_position,false))
	camera.fov=16.
	camera.position=Vector3.BACK*55.
	assert(not View.detailed(camera,lane.global_position,true))
	print("PASS camera zoom, crowd hysteresis, driver, animal and lead continuity")
	quit()
