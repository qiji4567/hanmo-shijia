extends SceneTree
const Walker=preload("res://atlas/walker_body.gd")
const Stride=preload("res://atlas/resident_stride.gd")
func _initialize():run.call_deferred()
func floor_y(_x:float,_z:float)->float:return .0

func run():
	var actor=Walker.new()
	root.add_child(actor)
	actor.build()
	actor.bind_ground(floor_y)
	var gait=actor.gait
	var shoe=actor.legs[0].get_node("ClothShoe")
	var a=shoe.mesh.surface_get_arrays(0)
	var low=[]
	var mix_count=0
	for i in a[Mesh.ARRAY_VERTEX].size():
		var p=a[Mesh.ARRAY_VERTEX][i]
		var w=a[Mesh.ARRAY_WEIGHTS][4*i+3]
		if p.y<-.631:low.append([p,w])
		if w>.01 and w<.99:mix_count+=1
	print("Sole vertices ",low.size()," mixed across forefoot ",mix_count)
	assert(mix_count>10 and low.size()>60)
	for hz in [24,60]:
		for mode in 3:
			gait.relax()
			gait.controlled=mode!=0
			var speed=[1.04,1.45,4.52][mode]
			var deepest=0.
			var push=0
			var heel=0.
			var peak=0.
			var rise=0.
			var pinned=0.
			var previous=[Vector3.INF,Vector3.INF]
			for k in 3*hz:
				var t=float(k)/hz
				actor.figure.position=Vector3.FORWARD*t*speed
				gait.drive(actor.row,t,true,actor,Vector2.ZERO,mode==2)
				if k<hz*.36:continue
				for j in 2:
					var rig=gait.rigs[j]
					assert(rig.find_bone("Ball")==3 and rig.get_bone_parent(3)==2)
					var old=rig.global_transform*rig.get_bone_global_pose(2)*gait.bindings.get_bind_pose(2)
					var front=rig.global_transform*rig.get_bone_global_pose(3)*gait.bindings.get_bind_pose(3)
					var turn=rig.get_bone_pose_rotation(3).get_angle()
					peak=maxf(peak,turn)
					var stance=turn>.055 and gait.last_step[j]<gait.contact
					for sample in low:
						var p=sample[0]
						var v=(old*p).lerp(front*p,sample[1])
						deepest=minf(deepest,v.y)
						if stance and p.z<-.104 and p.y<-.649:
							pinned=maxf(pinned,absf(v.y))
						if stance and p.z>.06 and p.y<-.649:heel=maxf(heel,v.y)
					if stance:
						var tip=front*Vector3(0.,-.650,-.140)
						if previous[j].is_finite():rise=maxf(rise,tip.distance_to(previous[j]))
						previous[j]=tip
						push+=1
					else:previous[j]=Vector3.INF
			print(hz," Hz mode ",mode," push ",push," forefoot deg ",rad_to_deg(peak)," heel ",heel," y ",pinned," slip ",rise," min ",deepest)
			assert(push>4 and peak>.28 and heel>.047 and pinned<.002 and rise<.002 and deepest>-.002)
	gait.relax()
	for rig in gait.rigs:assert(rig.get_bone_pose_rotation(3).get_angle()<.001)
	actor.free()
	print("PASS weighted sole support across heel rise, walking, running and release")
	quit()
