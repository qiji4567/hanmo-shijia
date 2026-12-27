extends "res://tests/draft_blink.gd"
const Animal=preload("res://atlas/woodland_rig.gd")
func run():
	for species in 4:
		var wolf:=species==3
		var breed:=0 if wolf else species
		var actor:=Node3D.new()
		root.add_child(actor)
		var rig:=Animal.new()
		actor.add_child(rig)
		rig.build(wolf,false,.24,false,breed)
		for young in [false,true]:
			rig.set_appearance(false,young)
			var center:Vector3=rig.coat.get_shader_parameter("eye_center")
			assert(center==rig.Model.eye_center(wolf,young,breed))
			check_surface(rig,4.5,center,rig.Model.eye_radii(wolf,young),rig.Model.eye_slope(wolf,young))
			var closed:=0
			var partial:=0
			for i in 300:
				rig.pose(i/60.,1./60.,0.,0.,1.)
				if rig.blink==0.:continue
				var axes:=rig.get_bone_global_pose(rig.HEAD).basis
				assert(axes.y.is_equal_approx(rig.coat.get_shader_parameter("head_up")))
				assert(axes.z.is_equal_approx(rig.coat.get_shader_parameter("head_side")))
				if rig.blink==1.:closed+=1
				else:partial+=1
			assert(closed>=2 and partial>9)
			rig.pose(.5,0.,0.,1.,0.)
			assert(rig.blink>.80)
			rig.pose(.5,0.,0.,1.,0.,1.)
			assert(rig.blink==0.)
			rig.steer(Vector3.FORWARD,.1,true)
			rig.pose(.5,.1,0.,0.,0.,1.)
			assert(rig.coat.get_shader_parameter("look_ahead")>.05)
			rig.pose(.5,.1,0.,0.,0.,0.,true)
			assert(rig.blink==1.)
		actor.free()
	print("PASS deer, roe, red deer and wolf eyelids, juvenile refit, grazing, rest, alert and gaze")
	quit()
