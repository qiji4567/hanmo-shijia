extends SceneTree
const Life=preload("res://atlas/local_wildlife.gd")
const Trees=preload("res://atlas/trunk_clearance.gd")
func _initialize():run.call_deferred()

func rays():
	for i in 32:
		var trees:=Trees.new()
		var forward:=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/32.)
		var side:=forward.cross(Vector3.UP)
		var eye:=Vector3(-31.95,.82,8.01)
		var target:=eye+forward*23.
		trees.add(eye-forward*2.,1.)
		trees.add(target+forward*2.,1.)
		trees.add(eye+forward*14.+side*.52,.46)
		assert(not trees.screened(eye,target,.21))
		trees.add(eye+forward*17.,.18)
		assert(trees.screened(eye,target,.21))
		assert(not trees.screened(eye,target,.45))

func run():
	rays()
	var w:=Life.new()
	root.add_child(w)
	w.build(190)
	w.hour=17.75
	var a:=w.WOLF_DEN
	for hunter in w.wolves:hunter.body.position=a
	var dam:Dictionary=w.animals[3]
	var calf:Dictionary=w.animals[4]
	calf.stage="幼年"
	calf.mother=3
	calf.body.position=a+Vector3(11.,0.,0.)
	dam.body.position=a+Vector3(9.6,0.,0.)
	dam.body.scale=Vector3.ONE
	calf.body.scale=Vector3.ONE*.92
	assert(w.family_screen(a,calf)>.99)
	assert(is_same(w.choose_quarry(),dam))
	dam.body.position.z+=2.
	assert(w.family_screen(a,calf)==0. and is_same(w.choose_quarry(),calf))
	dam.body.position.z-=2.
	dam.alive=false
	assert(w.family_screen(a,calf)==0.)
	w.trunks.add(a+Vector3.RIGHT*6.,.62)
	assert(w.choose_quarry().is_empty())
	w.wolves[1].body.position.z+=3.
	assert(is_same(w.choose_quarry(),calf))
	for hz in [15,24,60]:
		w.wolves[0].body.position=a
		w.wolves[1].body.position=a+Vector3.BACK*3.
		calf.body.position=a+Vector3.RIGHT*11.
		w.quarry=calf
		w.begin_pursuit()
		calf.velocity=Vector3.RIGHT*3.
		w.follow_trail(.12)
		var velocity:=w.prey_velocity
		w.wolves[1].body.position=a
		calf.body.position.z+=.54
		calf.velocity=Vector3.FORWARD*8.
		for i in hz:w.follow_trail(1./hz)
		assert(is_equal_approx(w.hidden_for,1.))
		assert(w.prey_velocity==velocity and absf(w.trail_point().z-a.z)<.001)
		assert(w.trail_point().x>w.last_seen.x and w.trail_point().x-w.last_seen.x<1.2)
		w.wolves[1].body.position.z+=3.
		w.follow_trail(1./hz)
		assert(w.hidden_for==0. and w.trail_point()==calf.body.position)
		# With no opening, both break off. No kill, no transfer of food.
		for wolf in w.wolves:wolf.body.position=a
		w.trunks.grid.clear()
		w.trunks.add(a+Vector3.RIGHT*9.,2.1)
		w.chase_time=0.
		var searched:=false
		for i in 2*hz:
			w.animate_wolves(i/float(hz),1./hz)
			if w.wolves[0].activity=="循迹搜寻":searched=true
			if w.quarry.is_empty():break
		print(hz," Hz lost after ",w.hidden_for," s")
		assert(searched and w.quarry.is_empty() and w.recover_time>0.)
		assert(calf.alive and w.carcass.is_empty() and w.pack_fullness==0.)
		w.trunks.grid.clear()
		w.trunks.add(a+Vector3.RIGHT*6.,.62)
	w.free()
	print("PASS trunk screening, doe protection, alternate angle, reacquisition and escape without food")
	quit()
