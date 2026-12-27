extends SceneTree
const Wildlife=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")
func _initialize():run.call_deferred()
func run():
	for fps:int in [15,24,60]:
		for town in ["邺","竹里村"]:
			var j:=Journal.new()
			var w:=Wildlife.new()
			root.add_child(w)
			w.build(190)
			w.sync_population(j.herd_for(town,190,60))
			w.bind_life_history(j.town_history(town))
			w.hour=10.
			w.history.hour=1450
			w.animate(0.,0.)
			var before:=w.pack_fullness
			var dt:=1./fps
			var first:={}
			var last:={}
			var ate:={}
			for f in 20*fps:
				var now:=f*dt
				var walker:=w.WOLF_DEN+Vector3.FORWARD*5. if now<4. else Vector3.INF
				var prior:=w.pups.map(func(p):return p.body.position)
				w.animate(now,dt,walker)
				if f==fps*3:
					assert(w.wolves[1].activity=="守在窝前" and w.wolves[1].rig.focus>.93)
					assert(w.wolves[1].body.position.z<w.WOLF_DEN.z-.8)
					assert(w.wolves[1].body.basis.x.normalized().dot(Vector3.FORWARD)>.84)
					assert(w.provided_day==-1 and w.pack_fullness==before)
				for i in w.pups.size():
					var p:Dictionary=w.pups[i]
					var step:Vector3=p.body.position-prior[i]
					assert(Vector2(step.x,step.z).length()<dt*2.81)
					if p.activity=="竖耳听动静" and not first.has(i):first[i]=f
					if p.activity=="退回窝后" and not last.has(i):last[i]=f
					if p.activity=="低头接食":
						assert(now>4.)
						ate[i]=true
					if f==fps*4-1:assert(p.body.position.z>w.WOLF_DEN.z+.28)
			print(town," ",fps," listen ",first," retreat ",last," fed ",ate.size())
			assert(first.size()==w.pups.size() and last.size()==first.size())
			assert(first.values().max()>first.values().min())
			assert(ate.size()==w.pups.size() and w.provided_day==60)
			assert(is_equal_approx(w.pack_fullness,before-.034*w.pups.size()))
			assert(w.wolves[1].activity!="守在窝前")
			assert(Journal.new().restore(j.snapshot().duplicate(true),1450))
			w.free()
	print("PASS adult guard, staggered listening, retreat, recovery, unduplicated feeding and history")
	quit()
