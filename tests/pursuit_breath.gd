extends SceneTree
const Wildlife=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")
const RangeLife=preload("res://atlas/woodland_range.gd")

func _initialize():run.call_deferred()

func run():
	var w:=Wildlife.new()
	root.add_child(w)
	w.build(190)
	var pop:=Journal.new().herd_for("洛阳",190,0)
	w.sync_population(pop)
	var x:Dictionary=w.animals[6]
	var y:Dictionary=w.animals[7]
	for a in w.animals:a.home=w.FIRST_HOMES[0]
	for a in [x,y]:
		a.home=w.WOLF_DEN
		a.body.position=a.home+Vector3.RIGHT*8.
		a.body.scale=Vector3.ONE
		a.stage="成年"
		a.sick=false
	assert(is_same(w.choose_quarry(),x))
	pop.animals[7].sick=true
	assert(is_same(w.choose_quarry(),y))
	y.sick=true
	assert(Wildlife.endurance(y)<Wildlife.endurance(x))
	y.sick=false
	pop.animals[7].sick=false
	y.condition=.54
	pop.animals[7].condition=54
	assert(is_same(w.choose_quarry(),y))
	assert(RangeLife.prey_weight(pop,pop.animals[7])>RangeLife.prey_weight(pop,pop.animals[6]))
	var before:=var_to_bytes(pop)
	for hz in [15,24,60]:
		for a in [x,y]:
			a.exertion=0.
			for i in 5*hz:Wildlife.exert(a,1./hz,6.,Wildlife.endurance(a),true)
		assert(y.exertion>x.exertion+.1)
		assert(absf(x.exertion-30./78.)<.001)
		for i in 9*hz:Wildlife.exert(y,1./hz,0.,Wildlife.endurance(y),false)
		assert(y.exertion==0.)
	assert(var_to_bytes(pop)==before)
	var rig=w.wolves[0].rig
	var jaw_before:=0.
	var jaw_after:=0.
	for i in 48:
		rig.pose(i/24.,1./24.,0.,0.,0.,0.,false,Callable(),.9)
		jaw_before+=absf(rig.get_bone_pose_rotation(rig.JAW).z)
	for i in 48:
		rig.pose(i/24.+2.,1./24.,0.,0.,0.)
		jaw_after+=absf(rig.get_bone_pose_rotation(rig.JAW).z)
	assert(jaw_before>.6 and jaw_after<.01)
	w.free()
	print("PASS prey selection, distance-based exertion, recovery, jaw and preserved campaign condition")
	quit()
