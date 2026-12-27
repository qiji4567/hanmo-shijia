extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")

func _initialize(): run.call_deferred()

func run():
	for wolf in [false,true]:
		for hz in [15.,24.,60.]:
			var body:=Node3D.new()
			root.add_child(body)
			var rig:=Rig.new()
			body.add_child(rig)
			rig.build(wolf,false,.5)
			var dt:float=1./hz
			var gaze_at_start:=0.
			var side:=0.
			var lift:=0.
			var last:=0.
			for i in int(3.*hz):
				var advance:=rig.steer(Vector3.FORWARD,dt)
				rig.pose(dt*i,dt,0.,0.,0.)
				if i==0:
					gaze_at_start=rig.gaze
					assert(advance<.01 and gaze_at_start>body.rotation.y)
				assert(body.rotation.y>=last-.0001 and body.rotation.y-last<=dt*2.36)
				last=body.rotation.y
				for leg in 4:
					var hoof:=Rig.LEGS+leg*4+3
					var diff:=rig.get_bone_global_pose(hoof).origin-rig.points[hoof]
					lift=maxf(lift,diff.y)
					side=maxf(side,absf(diff.z))
			assert(absf(last-PI*.5)<.003 and absf(rig.gaze)<.002)
			assert(lift>.032 and side>.023)
			var start:=rig.step
			rig.steer(Vector3.BACK,dt,false,1.)
			rig.pose(3.,dt,0.,1.,0.)
			assert(absf(last-body.rotation.y)<.001 and start==rig.step)
			rig.steer(Vector3.LEFT,0.)
			assert(rig.gaze==0. and rig.yaw_rate==0.)
			body.free()
	print("PASS deer and wolf head lead, turn rate, stepping, lateral sweep and bedding at 15/24/60 Hz")
	quit()
