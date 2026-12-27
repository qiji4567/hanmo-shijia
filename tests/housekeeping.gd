extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
const Layers=preload("res://tests/resident_layers.gd")
const Meal=preload("res://atlas/resident_meal.gd")
const Stride=preload("res://atlas/resident_stride.gd")
func _initialize():run.call_deferred()
func run():
	var land=Land.new()
	var layout=preload("res://atlas/city_layout.gd").make(6)
	land.build(190,100.,layout,"洛阳")
	var interior=Node3D.new()
	root.add_child(interior)
	preload("res://atlas/shop_joinery.gd").new().furnish(interior,land,layout.sites)
	var town=Folk.new()
	root.add_child(town)
	town.build("洛阳",land)
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	var r=town.assignments[38]
	var row=town.people[38]
	var actor=row[0]
	view.position=r.work_position+Vector3(-1.,1.35,1.16)
	town.set_observer(r.work_position,6.,38)
	var high=0.
	var drag=0.
	var upper=-INF
	var lower=INF
	var top=0.
	var span=-INF
	var start=INF
	var slip=0.
	var prior=[Vector3.INF,Vector3.INF]
	var surface=0.
	var depth=INF
	var edge=INF
	for k in range(0,192):
		var t=k/24.
		town.animate(t,10.)
		var state=town.resident_state(38)
		assert(state.action=="擦拭几案" and state.status=="当值" and state.position==actor.position)
		assert(actor.has_meta("housekeeping"))
		var chore=actor.get_meta("housekeeping")
		var gait=actor.get_meta("stride_driver")
		assert(chore.active and chore.cloth.is_visible_in_tree() and gait.enabled)
		for tool in actor.get_meta("simple_broom"):assert(not tool.visible)
		var p=chore.pad_center
		assert(absf(p.y-.553)<.0001)
		start=minf(start,p.x)
		span=maxf(span,p.x)
		if chore.miss>high:
			high=chore.miss
			if high>.001 and k%7==0:print("drift ",k," ",high," goal ",chore.hand_goals," wrist ",(Meal.wrist_pose(row[4][1])*chore.PAD)," shoulder ",row[4][1].position)
		for j in 2:
			var ankle=gait.rigs[j].get_bone_global_pose(2)
			var sole=row[3][j].transform*(ankle*(Vector3.DOWN*Stride.ANKLE))
			if prior[j].is_finite():slip=maxf(slip,sole.distance_to(prior[j]))
			else:prior[j]=sole
			var hand=gait.free_curls[j].hand
			if k%4==0:
				var palm=Layers.deform(hand,Meal.wrist_pose(row[4][j]))
				var lowest=INF
				for v in palm:
					lowest=minf(lowest,v.y-chore.hand_goals[j].y)
				upper=maxf(upper,lowest)
				lower=minf(lower,lowest)
		for v in chore.cloth.slack:drag=maxf(drag,v.length())
		if k%6==0:
			var verts=Layers.deform(chore.cloth.get_node("Linen"),chore.cloth.transform)
			for v in verts:
				depth=minf(depth,v.y-p.y)
				edge=minf(edge,-v.z-.525)
				top=maxf(top,v.y-p.y)
		if k%8==0:
			var hit=Layers.overlap(row,gait.drape)
			surface=maxf(surface,hit[0])
	print("Wrist miss ",high," pad range ",span-start," drag ",drag," linen y ",depth," .. ",top," edge ",edge)
	print("Foot slide ",slip," hand vs surface ",lower," .. ",upper," leg vs garment ",surface)
	town.animate(8.1,16.9)
	assert(not actor.get_meta("housekeeping").active and not actor.get_meta("housekeeping").cloth.visible)
	assert(actor.get_meta("stride_driver").work_shift==Vector3.ZERO)
	town.animate(8.2,10.)
	assert(actor.get_meta("housekeeping").active)
	view.position+=Vector3.RIGHT*70.
	town.animate(8.3,10.)
	assert(not actor.get_meta("housekeeping").active)
	land.free()
	assert(high<.0015 and span-start>.26 and drag>.003 and slip<.002)
	assert(depth>=-.0001 and top<.025 and edge>.0 and lower>-.002 and upper<.004 and surface<.001)
	print("PASS actual guesthouse employee, pressed palms, floor, free hem, table, release and distance culling")
	quit()
