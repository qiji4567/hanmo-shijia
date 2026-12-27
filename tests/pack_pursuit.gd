extends SceneTree
const Pack=preload("res://atlas/local_wildlife.gd")
func _initialize():run.call_deferred()
func run():
	for hz in [15,24,60]:
		var w:=Pack.new()
		root.add_child(w)
		w.build(193)
		w.hour=17.75
		var dt:float=1./hz
		var split:=false
		var delta:=0.
		var first:=Vector3.ZERO
		for i in range(9*hz):
			w.animate(i*dt,dt)
			if not w.quarry.is_empty():
				var primary:Dictionary=w.wolves[w.lead_wolf]
				var other:Dictionary=w.wolves[1-w.lead_wolf]
				if i==0: first=w.second_side
				assert(first.dot(w.second_side)>.999)
				assert(primary.activity=="追赶鹿群" and other.activity=="从侧面包抄")
				var gap:Vector3=other.body.position-primary.body.position
				delta=maxf(delta,gap.dot(first))
				var flank:=w.pursuit_goal(1-w.lead_wolf,other.body.position)
				if w.prey_velocity.length()>2. and flank.distance_to(w.quarry.body.position)>2.:
					split=true
			if not w.carcass.is_empty():
				var spot:Vector3=w.carcass.fallen_at
				assert(w.wolves.any(func(m):return m.body.position.distance_to(spot)<.85))
				break
		print(hz," Hz lateral separation ",delta," m, chase ",w.chase_time)
		assert(not w.carcass.is_empty() and split and delta>1.5)
		w.free()
	print("PASS pursuit leader, intercept, committed flank, physical contact at three time steps")
	quit()
