extends SceneTree
const Wildlife=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")

func _initialize():run.call_deferred()

func run():
	for name in ["竹里村","武威"]:
		var west:bool=name=="武威"
		var w:=Wildlife.new()
		root.add_child(w)
		w.build(190,name)
		var pop:=Journal.new().herd_for(name,190,94 if west else 220)
		w.sync_population(pop)
		w.hour=9.5
		var id:=21 if west else 18
		var calf:Dictionary=w.animals[id]
		assert(calf.mother==11 and not w.animals[11].alive)
		assert(pop.animals[11].cause==("被狼捕食" if west else "病亡"))
		w.social_step(.3)
		var guide:int=calf.escort
		assert(guide>=0)
		var adult:Dictionary=w.animals[guide]
		var gap:float=calf.body.position.distance_to(adult.body.position)
		print(name," guide ",guide," initial ",gap)
		var least:=INF
		for frame in 240:
			w.social_step(1./24.)
			w.clearance.sample(w.animals)
			for i in w.animals.size():
				var deer:Dictionary=w.animals[i]
				if not deer.get("alive",false):continue
				w.animate_deer(deer,frame/24.,1./24.,Vector3.INF,i)
				if deer.mother>=0 and w.animals[deer.mother].alive:assert(deer.escort==-1 and deer.mother!=guide)
			assert(calf.kin==-1 and calf.escort==guide)
			least=minf(least,calf.body.position.distance_to(adult.body.position))
		print(name," closest ",least," last ",calf.body.position.distance_to(adult.body.position))
		assert(least<2.5 and least>.65*(calf.body.scale.y+adult.body.scale.y)-.001)
		w.animate_deer(calf,11.,.04,calf.body.position+Vector3.RIGHT*2.,id)
		assert(calf.activity=="转身逃开")
		adult.sick=true
		w.quarry=calf
		w.social_step(.3)
		assert(calf.escort==-1)
		w.quarry={}
		for member in w.animals:
			if member.get("alive",false) and member.stage=="成年":member.sick=true
		w.social_step(.3)
		assert(calf.escort==-1)
		# Let the alarm from the visitor die out before testing sight.
		for wolf in w.wolves:wolf.body.position=Vector3(250.,0.,250.)
		for f in 96:
			w.social_step(1./24.)
			w.clearance.sample(w.animals)
			for j in w.animals.size():
				if w.animals[j].get("alive",false):w.animate_deer(w.animals[j],12.+f/24.,1./24.,Vector3.INF,j)
		print("After flight ",adult.warning," ",calf.warning," ",adult.activity," ",calf.activity)
		assert(adult.warning==0. and calf.warning==0.)
		adult.sick=false
		w.trunks.add((adult.body.position+calf.body.position)*.5,.8)
		w.social_step(.3)
		assert(calf.escort==-1)
		w.trunks.grid.clear()
		w.social_step(.3)
		assert(calf.escort==guide)
		adult.alive=false
		w.social_step(.3)
		assert(calf.escort==-1 and calf.mother==11 and pop.animals[id].mother==11)
		w.free()
	print("PASS orphan follows a free visible adult, respects mother pairs, pursuit, illness, occlusion and loss")
	quit()
