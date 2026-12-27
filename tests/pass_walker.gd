extends SceneTree
const Space=preload("res://atlas/pedestrian_space.gd")
func height_at(x,z):return .011*x+.022*z
func _initialize():run.call_deferred()
func run():
	var actor=Node3D.new()
	root.add_child(actor)
	for role in ["行商","脚夫","乡人"]:
		var r={"row":[actor,null,null,null,null,role],"stage":"duty","walking":true}
		for offset in [-.63,0.,.43]:
			var last=Vector3.ZERO
			var gap=INF
			var nodded=false
			for k in 240:
				var t=k/24.
				var centre=Vector3(0.,0.,3.5-.72*t)
				var eye=Vector3(offset,1.68,0.)
				actor.position=centre
				actor.rotation.y=0.
				r.position=centre
				r.salute=""
				Space.pass_walker([r],eye,t,self)
				assert(r.position==centre)
				if r.salute=="nod":nodded=true
				if k>0:assert(last.distance_to(actor.position)<.083)
				last=actor.position
				gap=minf(gap,Vector2(last.x-offset,last.z).length())
			assert(gap>.81 and (role=="脚夫")!=nodded)
			assert(not r.has("bypass") and is_zero_approx(actor.position.x))
			print(role," offset ",offset," minimum ",gap)
	var group=[]
	for i in 3:
		var a=Node3D.new()
		root.add_child(a)
		a.position=Vector3(-.6+i*.6,0.,2.46)
		group.append({"row":[a,null,null,null,null,"脚夫" if i==0 else "乡人"],"stage":"duty","walking":true,"salute":""})
	Space.pass_walker(group,Vector3.UP*1.68,0.,self)
	assert(group[0].salute=="" and group[1].salute=="nod" and group[2].salute=="")
	for r in group:
		assert(r.has("bypass"))
		r.row[0].free()
	actor.free()
	print("PASS market walker side choice, continuous motion, nod, route preserved and lane restored")
	quit()
