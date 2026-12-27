extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
func _initialize():run.call_deferred()

func run():
	var stag:=Node3D.new()
	root.add_child(stag)
	stag.rotation.y=.95
	stag.scale=Vector3.ONE*.75
	var rig:=Rig.new()
	stag.add_child(rig)
	rig.build(false,true,2.3)
	for fps in [15,24,60]:
		rig.listen(Vector3.ZERO,0.)
		rig.pose(.3,0.,0.,0.,0.,1.)
		var left:=rig.get_bone_pose_rotation(rig.EAR)
		var right:=rig.get_bone_pose_rotation(rig.EAR+1)
		var foot:=rig.get_bone_global_pose(rig.LEGS+3)
		for i in fps:rig.listen(-stag.basis.z,.1/fps)
		rig.pose(.3,0.,0.,0.,0.,1.)
		var a:=left.angle_to(rig.get_bone_pose_rotation(rig.EAR))
		var b:=right.angle_to(rig.get_bone_pose_rotation(rig.EAR+1))
		print(fps," Hz near ear ",a," far ear ",b)
		assert(a>.36 and a>2.*b and is_equal_approx(rig.listening.y,1.-exp(-1.3)))
		assert(foot.is_equal_approx(rig.get_bone_global_pose(rig.LEGS+3)))
		rig.listen(-stag.basis.x,0.)
		assert(rig.listening.is_equal_approx(Vector2.LEFT))
		rig.pose(.3,0.,0.,0.,0.,1.,true)
		assert(rig.listening==Vector2.ZERO)
	var peak:=0.
	var low:=PI
	for i in 72:
		rig.pose(i/24.,1./24.,5.,0.,0.,1.,false,Callable(),1.)
		var gap:=rig.get_bone_pose_rotation(rig.JAW).get_angle()
		peak=maxf(peak,gap)
		low=minf(low,gap)
	print("deer jaw radians ",low," to ",peak)
	assert(peak<.09 and peak-low>.045)
	stag.free()
	print("PASS yaw and scale, independent ears, unmoved hooves, death reset")
	quit()
