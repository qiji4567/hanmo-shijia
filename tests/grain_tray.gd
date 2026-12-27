extends SceneTree
const Resident=preload("res://atlas/village_resident.gd")
func _initialize():call_deferred("run")
func run():
	var actor=Resident.new()
	root.add_child(actor)
	actor.person_id="lin_po"
	actor.years_seen=56
	actor.near_style=1
	actor.add_child(actor.figure)
	actor.add_child(actor.pick_area)
	actor.figure.add_child(actor.head)
	actor.arms=[Node3D.new(),Node3D.new()]
	for arm in actor.arms:actor.figure.add_child(arm)
	actor.bowl=MeshInstance3D.new()
	actor.figure.add_child(actor.bowl)
	actor.bowl.hide()
	actor.worn={"coat":"短褐","hat":"","shoes":"草鞋"}
	var error=0.
	var high=0.
	var low=INF
	var shift=0.
	for k in 385:
		actor.update_detail(k/60.,false,true,"work","摊主")
		if k<45:continue
		var tray=actor.grain_tray
		assert(tray.is_visible_in_tree())
		high=maxf(high,tray.position.y)
		low=minf(low,tray.position.y)
		shift=maxf(shift,tray.drift.length())
		for j in 2:
			var grip=actor.near_body.palm(j)
			var rim=tray.to_global(Vector3((2*j-1)*.19,.023,0.))
			error=maxf(error,rim.distance_to(grip))
	print("rim gap m ",error," lift ",high-low," grain travel ",shift)
	assert(error<.035 and high-low>.11 and shift>.002 and shift<.0161)
	actor.update_detail(6.5,true,true,"walk","摊主")
	assert(not actor.grain_tray.visible)
	actor.update_detail(6.55,false,false,"work","摊主")
	assert(not actor.grain_tray.visible and not actor.high_detail)
	print("PASS tray grip, inspection lift, grain inertia, leaving and distance")
	quit()
