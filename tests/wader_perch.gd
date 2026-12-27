extends SceneTree
const Wader=preload("res://atlas/wader_rig.gd")
const Wildlife=preload("res://atlas/local_wildlife.gd")
func _initialize():run.call_deferred()

func run():
	var life:=Wildlife.new()
	root.add_child(life)
	life.build(190)
	var weights:=[0.,0.,0.,0.,0.,0.]
	var mesh:=Wader.geometry.surface_get_arrays(0)
	for i in mesh[Mesh.ARRAY_BONES].size():
		var bone:int=mesh[Mesh.ARRAY_BONES][i]
		if bone>=Wader.GRIP_L:weights[bone-Wader.GRIP_L]+=mesh[Mesh.ARRAY_WEIGHTS][i]
	for n in weights:assert(n>1.)
	var worst:=0.
	var samples:=0
	for time in [1.,9.,13.,16.,22.]:
		life.hour=time
		for bird:Dictionary in life.birds:
			life.animate_bird(bird,time,0.,Vector3.INF)
			var rig:Wader=bird.rig
			var body:Node3D=bird.body
			for foot in [Wader.FOOT_L,Wader.FOOT_R]:
				var grip:=Wader.GRIP_L if foot==Wader.FOOT_L else Wader.GRIP_R
				if bird.activity=="觅食":
					for i in 3:assert(rig.get_bone_pose_rotation(grip+i).is_equal_approx(Quaternion.IDENTITY))
					continue
				var pos:=body.transform*rig.get_bone_global_pose(foot).origin
				var delta:Vector3=pos-bird.seat
				var crosswise:=absf(delta.dot(body.basis.x))
				worst=maxf(worst,crosswise)
				assert(absf(absf(delta.dot(body.basis.z))-.042)<.001)
				assert(absf(delta.y-.029)<.001)
				var fore:=rig.get_bone_global_pose(grip+1)*Vector3(.042,-.002,0.)
				var rear:=rig.get_bone_global_pose(grip+2)*Vector3(-.024,-.003,0.)
				assert(fore.y<-.352 and rear.y<-.336)
				assert(fore.x>-.035 and rear.x<-.077)
				# The phalanx must clear the core while its tip turns below the twig.
				var base:=rig.get_bone_global_pose(grip+1).origin
				for j in 9:
					var v:=base.lerp(fore,j/8.)
					assert(Vector2(v.x+.053,v.y+.35).length()>.023)
				samples+=1
	print("toe weights ",weights," samples ",samples," lateral offset mm ",worst*1000.)
	assert(samples==72 and worst<.001)
	life.free()
	print("PASS two roosts, 24 feet, grasp and release through rest and foraging")
	quit()
