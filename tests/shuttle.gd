extends SceneTree
const World=preload("res://life/village_world.gd")
const District=preload("res://atlas/district.gd")
const Shuttle=preload("res://luoyang/shuttle.gd")
func _initialize():run.call_deferred()
func run():
	var world=World.new()
	world.setup(190,17)
	var home=world.state.households.he
	var cloth=home.cloth
	var hemp=home.hemp
	var result=world.act("lin_xiu","daily_work")
	assert(result=="" and home.cloth==cloth+1 and home.hemp==hemp-1)
	var d=District.new()
	root.add_child(d)
	d.build("柳溪村",190,100.,SystemFont.new(),0,world)
	var folk=d.households
	var person=folk.residents.lin_xiu
	assert(d.focus_resident("lin_xiu"))
	var guest=folk.residents.song_qin
	var attended=0
	var released=0
	var min_span=1.
	var max_span=0.
	var min_gap=1.
	var max_gap=0.
	var wrist_angle=0.
	var weak=0.
	var taut=1.
	for k in 250:
		folk.animate(k/24.,17.)
		if k<28:continue
		var body=person.near_body
		var tool=person.spindle
		assert(body.activity=="thread" and tool.is_visible_in_tree() and not person.shuttle.visible)
		assert(guest.position.distance_to(person.position)>1.2)
		assert(body.folds.get_shader_parameter("woad")==true)
		assert(guest.near_body.folds.get_shader_parameter("woad")!=true)
		assert(body.face.visibility_range_end==0. and body.skirt.visibility_range_end==0.)
		assert(body.sleeves[0].materials[0].get_shader_parameter("woad")==true)
		if guest.near_body.neighbour.is_finite():
			if absf(guest.near_body.gaze.y)>.18:attended+=1
			if absf(guest.near_body.gaze.y)<.06:released+=1
		var span=tool.tip.distance_to(tool.end)
		min_span=minf(min_span,span)
		max_span=maxf(max_span,span)
		if span>.31:taut=minf(taut,tool.sag)
		if span<.12:weak=maxf(weak,tool.sag)
		var gap=Shuttle.finger(body.rig,4).distance_to(Shuttle.finger(body.rig,3))
		min_gap=minf(min_gap,gap)
		max_gap=maxf(max_gap,gap)
		for j in 2:
			var q=body.rig.get_bone_pose_rotation(body.limbs[j]+3)
			wrist_angle=maxf(wrist_angle,(q*Vector3.DOWN).angle_to(Vector3.DOWN))
		var l=body.rig.get_bone_global_pose(body.limbs[0]+3)
		assert(tool.tool.position.distance_to(l*Shuttle.GRIP)<.0001)
		assert(tool.tool.basis.is_conformal() and tool.tool.basis.determinant()>.99)
		for j in Shuttle.N:
			var link=tool.yarn.multimesh.get_instance_transform(j)
			assert(link.is_finite())
	print("draw ",min_span," .. ",max_span," sag ",taut," .. ",weak," pinch ",min_gap," .. ",max_gap," bend ",rad_to_deg(wrist_angle))
	assert(min_gap>.012 and max_gap<.018 and max_span-min_span>.21 and weak-taut>.03)
	print("watch ",attended," released ",released," separation ",guest.position.distance_to(person.position))
	assert(attended>40 and released>16)
	person.pose(11.,"weave",false)
	person.update_detail(11.,false,false,"weave","织工")
	assert(not person.spindle.visible and person.shuttle.visible)
	person.update_detail(11.1,false,true,"weave","织工")
	assert(person.spindle.is_visible_in_tree() and not person.shuttle.visible)
	person.pose(11.15,"walk",true)
	person.update_detail(11.15,true,true,"walk","织工")
	assert(not person.spindle.visible and not person.shuttle.visible)
	assert(home.cloth==cloth+1 and home.hemp==hemp-1)
	d.free()
	print("PASS registered weaver, yarn tension, finger pinch, distance, leaving and one household settlement")
	quit()
