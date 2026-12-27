extends SceneTree
const Rig=preload("res://atlas/wader_rig.gd")
func _initialize():run.call_deferred()
func grade(p:Vector2)->float:
	return 2.+p.dot(Vector2(.056,-.041))
func clearance(p:Vector3)->float:
	return p.y-grade(Vector2(p.x,p.z))
func run():
	var body:=Node3D.new()
	root.add_child(body)
	var rig:=Rig.new()
	body.add_child(rig)
	rig.build(.4)
	body.position.y=2.32
	for hz in [15,24,60]:
		var minimum:=INF
		var lower:=INF
		var max_gap:=0.
		var touches:=0
		for j in 8:
			body.rotation.y=j*PI*.25
			for i in hz*6:
				rig.pose(float(i)/hz,1./hz,0.,true,false,0.,.32,grade)
				var top:=body.transform*rig.get_bone_global_pose(Rig.SKULL)*Vector3(.275,-.009,0.)
				var bottom:=body.transform*rig.get_bone_global_pose(Rig.MANDIBLE)*Vector3(.199,.003,0.)
				lower=minf(lower,clearance(bottom))
				minimum=minf(minimum,clearance(top))
				if rig.dip>.999:
					if absf(clearance(top))<.004:touches+=1
					assert(absf(rig.get_bone_pose_rotation(Rig.MANDIBLE).z)<.001)
				var planted:=INF
				for foot in [Rig.FOOT_L,Rig.FOOT_R]:
					var toe:=body.transform*rig.get_bone_global_pose(foot)*Vector3(.074,-.006,0.)
					planted=minf(planted,clearance(toe))
				max_gap=maxf(max_gap,absf(planted))
		print(hz," Hz upper ",minimum," lower ",lower," supported toe max ",max_gap," contacts ",touches)
		assert(touches>8 and minimum>-.001 and lower>-.001 and max_gap<.001)
	body.free()
	print("PASS sloping shore, opposed headings, both halves of bill and weight-bearing toe")
	quit()
