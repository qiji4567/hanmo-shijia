extends SceneTree
const Wildlife = preload("res://atlas/local_wildlife.gd")
const Marks = preload("res://atlas/meadow_tracks.gd")
const Wader = preload("res://atlas/wader_rig.gd")

func _initialize() -> void: run.call_deferred()

func run() -> void:
	var wildlife := Wildlife.new()
	root.add_child(wildlife)
	wildlife.build(419)
	wildlife.hour=10.
	wildlife.history.hour=10
	var tracks := Marks.new()
	var bird:Dictionary=wildlife.birds[0]
	var rig:Wader=bird.rig
	var head := rig.get_bone_global_pose(Wader.SKULL).origin
	var feet := rig.get_bone_global_pose(Wader.LEGS).origin
	var peck := false
	var stepped := false
	for i in 70:
		wildlife.animate(i*.1,.1)
		tracks.update(wildlife,.1,Vector3.INF)
		for deer in wildlife.animals:
			if deer.activity=="换一丛草": stepped=true
		peck = peck or rig.get_bone_global_pose(Wader.SKULL).origin.y < head.y-.04
		assert(rig.get_bone_global_pose(Wader.LEGS).origin.is_equal_approx(feet))
	assert(peck)
	assert(rig.get_bone_count()==10 and rig.binds.get_bind_count()==10)
	var grazed := false
	for value:Vector2 in tracks.cells.values():
		if value.y>.2: grazed=true
	assert(grazed and not tracks.cells.is_empty())
	assert(stepped)
	var spot := Vector3(31.,0,62.)
	var pixel := Vector2i((Vector2(spot.x,spot.z)-Marks.AREA.position)*Marks.PIXELS)
	tracks.update(wildlife,.14,spot)
	assert(tracks.image.get_pixelv(pixel).r>.61)
	tracks.relax(3.,0)
	assert(tracks.image.get_pixelv(pixel).r==0. and not tracks.cells.is_empty())
	tracks.relax(3.,48)
	assert(tracks.cells.is_empty())
	for t in 8: wildlife.animate(7.+t*.05,.05,bird.patch)
	assert(bird.activity=="受惊飞起" and rig.spread>.8)
	assert(not is_zero_approx(rig.get_bone_pose_rotation(Wader.LEFT_TIP).x))
	wildlife.free()
	print("PASS neck peck with planted feet, articulated primaries, hoof contact, temporary footsteps and grazed turf regrowth")
	quit()
