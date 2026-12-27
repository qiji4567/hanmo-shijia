extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")

func _initialize():run.call_deferred()

func run():
	for kind in 4:
		var actor:=Node3D.new()
		root.add_child(actor)
		var rig:=Rig.new()
		actor.add_child(rig)
		rig.build(kind==3,false,.4,false,kind%3)
		for hz in [15,24,60]:
			for sign_turn in [-1.,1.]:
				var dt:float=1./hz
				rig.pose(0.,0.,0.,0.,0.)
				rig.foot_yaw=sign_turn*4.
				for frame in ceili(.25*hz):
					rig.pose(dt*frame,dt,4.,0.,0.,1.)
					assert(absf(rig.bend)>absf(rig.counter_swing) and absf(rig.counter_swing)>absf(rig.brush_lag))
				var tilt:=rig.get_bone_pose_rotation(Rig.RIBS).get_euler()
				assert(tilt.x*sign_turn< -.15 and tilt.y*sign_turn>.13)
				assert(rig.get_bone_pose_rotation(Rig.PELVIS).is_equal_approx(Quaternion.IDENTITY))
				var previous:=rig.brush_lag
				rig.foot_yaw=0.
				rig.pose(.3,dt,4.,0.,0.,1.)
				assert(rig.brush_lag*sign_turn>previous*sign_turn)
				for frame in 2*hz:rig.pose(.4+frame*dt,dt,0.,0.,0.)
				assert(absf(rig.bend)+absf(rig.counter_swing)+absf(rig.brush_lag)<.001)
				rig.foot_yaw=4.
				rig.pose(3.,dt,4.,0.,0.,1.)
				rig.pose(3.,dt,0.,0.,0.,0.,true)
				assert(rig.bend==0. and rig.brush_lag==0.)
		actor.free()
	print("PASS rib bank, tail lag, pelvis frame, settle and fall across three cervids and wolves at 15/24/60 Hz")
	quit()
