extends SceneTree
const Wardrobe=preload("res://atlas/wardrobe.gd")
const Meal=preload("res://atlas/resident_meal.gd")
const Bowl=preload("res://atlas/meal_bowl.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
const Jobs=preload("res://atlas/city_jobs.gd")
func _initialize():run.call_deferred()

func run():
	var land=preload("res://atlas/district_land.gd").new()
	land.build(190,100.)
	var town=preload("res://atlas/townsfolk.gd").new()
	root.add_child(town)
	town.build("洛阳",land)
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	var counts=[0,0,0]
	var worst=0.
	var grip=0.
	var palm=0.
	var peak_speed=0.
	var sampled=0
	var worst_angle=0.
	var max_spin=0.
	var max_joint=0.
	var b_angle=0.
	var high=0.
	for i in town.people.size():
		var job=town.assignments[i].job
		var h=fposmod(job.start-.26,24.)
		if job.role in ["更夫","巡吏","摊主"] or not preload("res://atlas/census.gd").eating(h):
			h=fposmod(job.end+.23,24.)
			if job.role in ["更夫","巡吏","摊主"] or not preload("res://atlas/census.gd").eating(h):continue
		var row=town.people[i]
		var actor=row[0]
		var left=row[4][0].get_meta("wrist")
		var right=row[4][1].get_meta("wrist")
		var face=actor.get_node("Head/Face")
		var old=actor.get_meta("meal_bowl")
		var original=old.mesh
		var tools={}
		for wrist in [left,right]:
			for part in wrist.get_children():
				if part is MeshInstance3D and part.get_index()>0 and part!=old:tools[part]=part.visible
		var before=town.states[i].name
		town.evaluate_resident(town.assignments[i],town.states[i],row,0.,h,view)
		view.position=actor.position+Vector3(1.,1.4,-1.8)
		var bite=0
		var scoop=0
		var chew=0
		var previous=Vector3.INF
		var rotation=Quaternion.IDENTITY
		var last_angle=.0
		for k in 149:
			var t=k/24.
			town.evaluate_resident(town.assignments[i],town.states[i],row,t,h,view)
			var data=actor.get_meta("meal_motion")
			assert(data.active and data.near and old.is_visible_in_tree() and data.spoon.is_visible_in_tree())
			assert(old.mesh==Bowl.models[false] and old.get_parent()==left and data.spoon.get_parent()==right)
			for part in tools:assert(not part.visible)
			assert(town.states[i].action.begins_with("正在用") and town.states[i].name==before)
			assert(absf(Wardrobe.motion_value(face,&"bite_open")-data.jaw)<.0001)
			var current=Meal.wrist_pose(row[4][1]).basis.orthonormalized().get_rotation_quaternion()
			if k>0:
				max_spin=maxf(max_spin,current.angle_to(rotation)*24.)
				max_joint=maxf(max_joint,absf(last_angle-data.angle)*24.)
			rotation=current
			last_angle=data.angle
			var le=left.get_parent()
			b_angle=maxf(b_angle,rad_to_deg((left.global_position-le.global_position).angle_to(-left.global_basis.y)))
			worst_angle=maxf(worst_angle,rad_to_deg(data.angle))
			high=maxf(high,data.elbow_height)
			var tip=data.spoon.to_global(Meal.EDGE)
			var hand=right.to_global(Fingers.SPOON_GRIP)
			var support=left.to_global(Meal.PALM)
			grip=maxf(grip,hand.distance_to(data.spoon.to_global(Meal.HOLD)))
			palm=maxf(palm,support.distance_to(old.to_global(Meal.REST)))
			if previous.is_finite():peak_speed=maxf(peak_speed,previous.distance_to(tip)*24.)
			previous=tip
			if data.bite>.999:
				bite+=1
				worst=maxf(worst,tip.distance_to(actor.to_global(data.lip)))
			if data.dip>.98 and old.to_local(data.spoon.to_global(Vector3(.143,0.,0.))).y<.024:scoop+=1
			if data.phase>3.35 and data.jaw>.10 and not data.grains.visible:chew+=1
		print(i," ",before," ",h," bite ",bite," scoop ",scoop," chew ",chew," lip ",worst," support ",palm," speed ",peak_speed)
		assert(bite>5 and scoop>4 and chew>7)
		counts[0]+=bite
		counts[1]+=scoop
		counts[2]+=chew
		sampled+=1
		view.position+=Vector3.UP*53.
		town.evaluate_resident(town.assignments[i],town.states[i],row,6.3,h,view)
		var data=actor.get_meta("meal_motion")
		assert(old.visible and old.mesh==original and not data.near and not data.spoon.visible)
		town.evaluate_resident(town.assignments[i],town.states[i],row,6.4,fposmod(job.start+.8,24.),view)
		assert(not old.visible and not data.active and town.states[i].status=="当值")
		for part in tools:assert(part.visible==tools[part])
		assert(Wardrobe.motion_value(face,&"bite_open")==0.)
	print("Right wrist bend ",worst_angle," elbow height ",high," spin ",max_spin," joint rate ",max_joint," left ",b_angle)
	print("Total ",sampled," contacts ",counts," hand ",grip," palm ",palm," bite error ",worst," peak speed ",peak_speed)
	assert(worst_angle<32. and high<1.27 and b_angle<35. and max_spin<2. and max_joint<2.)
	assert(sampled>=6 and grip<.002 and palm<.002 and worst<.003 and peak_speed<1.6)
	view.free()
	town.free()
	land.free()
	print("PASS registered meals, utensils, spoon to mouth, stowed tools and distance release")
	quit()
