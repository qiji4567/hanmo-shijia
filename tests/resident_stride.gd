extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
const Stride=preload("res://atlas/resident_stride.gd")
func _initialize():run.call_deferred()

func run():
	var land=Land.new()
	land.build(190,100.)
	var folk=Folk.new()
	root.add_child(folk)
	folk.build("洛阳",land)
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	var row=folk.people[0]
	var actor=row[0]
	var record=folk.assignments[0]
	var props=actor.get_meta("head")
	var coat=actor.get_node("Attire")
	var title=record.profile.name
	var stance=0
	var high=0.
	var deep=0.
	var slip=0.
	var knee=0.
	var largest=0.
	var speed=0.
	var count=0
	for fps in [24,60]:
		var feet=[Vector3.INF,Vector3.INF]
		var prev=Vector3.INF
		for k in fps*5:
			var t=2.+float(k)/fps
			view.position=actor.position+Vector3(-1.,1.5,2.)
			folk.animate(t,10.)
			if k<1:continue
			var state=folk.resident_state(0)
			assert(actor==row[0] and actor.get_meta("head")==props and actor.get_node("Attire")==coat)
			assert(actor.position.is_equal_approx(state.position) and state.name==title and state.status=="当值")
			var driver=actor.get_meta("stride_driver")
			assert(driver.enabled and driver.rigs.size()==2)
			for j in 2:
				var rig=driver.rigs[j]
				var leg=row[3][j]
				var shoe=leg.get_node("ClothShoe")
				assert(shoe.skin.get_bind_count()==4 and shoe.get_node(shoe.skeleton)==rig)
				var ankle=rig.get_bone_global_pose(2)
				var sole=rig.to_global(ankle*(Vector3.DOWN*Stride.ANKLE))
				var touch=sole.y-land.height_at(sole.x,sole.z)
				high=maxf(high,touch)
				var shin=rig.get_bone_pose_rotation(1)
				knee=maxf(knee,shin.get_angle())
				var u=fposmod(driver.phase+j,2.)
				if u>.27 and u<.74:
					stance+=1
					if feet[j].is_finite():slip=maxf(slip,sole.distance_to(feet[j]))
					feet[j]=sole
					deep=maxf(deep,absf(touch))
				else:feet[j]=Vector3.INF
				if j==0:
					if prev.is_finite():speed=maxf(speed,prev.distance_to(sole)*fps)
					prev=sole
				count+=1
		var gait=actor.get_meta("stride_driver")
		largest=maxf(largest,gait.max_reach)
		print("At ",fps," Hz world ankle ",deep," slip ",slip," knee ",rad_to_deg(knee)," peak ",high," extension ",largest," speed ",speed," support ",gait.contacts)
		view.position+=Vector3(70.,20.,0.)
		folk.animate(7.1,10.)
		assert(not gait.enabled)
		for rig in gait.rigs:assert(rig.get_bone_pose_rotation(1).is_equal_approx(Quaternion.IDENTITY))
	var trouser=row[3][0].get_node("Trousers")
	var a=trouser.mesh.surface_get_arrays(0)
	var mixed=0
	for i in a[Mesh.ARRAY_VERTEX].size():
		var sum=0.
		for j in 4:sum+=a[Mesh.ARRAY_WEIGHTS][i*4+j]
		assert(absf(sum-1.)<.0001)
		if a[Mesh.ARRAY_WEIGHTS][i*4]>.01 and a[Mesh.ARRAY_WEIGHTS][i*4+1]>.01:mixed+=1
	print("Measured ",count," legs, planted ",stance,", knee vertices ",mixed)
	assert(mixed>170 and stance>150 and knee>.60 and high>.06)
	assert(slip<.009 and deep<.007 and speed<4.5)
	land.free()
	print("PASS original city actor, skinned knee, ground support and distance release")
	quit()
