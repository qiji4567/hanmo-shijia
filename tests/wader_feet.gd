extends SceneTree
const Wader=preload("res://atlas/wader_rig.gd")

func _initialize():run.call_deferred()

func run():
	var w:=Wader.new()
	root.add_child(w)
	w.build(.25)
	for ground:float in [.31,.32,.327]:
		var both:int=0
		for i in 300:
			w.pose(i*.04,.04,0.,true,false,0.,ground)
			var left:=w.get_bone_global_pose(Wader.FOOT_L).origin
			var right:=w.get_bone_global_pose(Wader.FOOT_R).origin
			assert(absf(minf(left.y,right.y)+ground-.006)<.0002)
			if left.y>right.y+.014:both|=1
			if right.y>left.y+.014:both|=2
		assert(both==3)
	w.pose(3.,0.,1.,false,false,0.,.32)
	assert(is_equal_approx(w.get_bone_global_pose(Wader.FOOT_L).origin.y,-.314))
	w.pose(3.,0.,1.,false,false,.095,.32)
	var first:=w.get_bone_global_pose(Wader.FOOT_L).origin
	var second:=w.get_bone_global_pose(Wader.FOOT_R).origin
	assert(first.x<second.x-.02 and first.y>second.y+.02)
	w.pose(3.,0.,1.,false,false,1.,.32)
	assert(w.get_bone_global_pose(Wader.FOOT_R).origin.x<-.28)
	w.free()
	print("PASS independent left and right hocks, planted pecks, staggered retraction and trailing toes")
	quit()
