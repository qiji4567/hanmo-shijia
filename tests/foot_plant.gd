extends SceneTree
func _initialize():call_deferred("run")
func run():
	var holder:=Node3D.new()
	root.add_child(holder)
	holder.scale=Vector3.ONE*1.04
	var body=load("res://luoyang/person.gd").new()
	holder.add_child(body)
	body.build(3,33,false)
	var feet=[Vector3.ZERO,Vector3.ZERO]
	var worst=0.
	var average=0.
	var samples=0
	for k in 400:
		holder.position.z=-k*.87/60.
		body.follow(k/60.,holder.position,0.,Vector2.ZERO,true)
		for j in 2:
			var u=fposmod(body.phase/PI+(1-j),2.)
			var shoe=body.global_transform*body.rig.get_bone_global_pose(body.limbs[j]+6).origin
			if k>50 and u>.17 and u<.81:
				var speed=Vector2(shoe.x-feet[j].x,shoe.z-feet[j].z).length()*60.
				average+=speed
				worst=maxf(worst,speed)
				samples+=1
			feet[j]=shoe
	print("stance mean m/s=",average/samples," max m/s=",worst," samples=",samples)
	assert(samples>150 and average/samples<.012 and worst<.085)
	holder.position.x+=11.
	body.follow(7.,holder.position,0.,Vector2.ZERO,false)
	for j in 2:
		var foot=body.rig.get_bone_global_pose(body.limbs[j]+6).origin
		assert(foot.is_finite() and absf(foot.x)<.18)
	print("PASS support phase ankle drift and relocation")
	quit()
