extends SceneTree
const Life=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")
const Pop=preload("res://atlas/herbivore_population.gd")
func _initialize():run.call_deferred()
func run():
	var adult:=[]
	for town in ["辽东","洛阳","武威"]:
		var sizes:=[]
		for born in [-41,-260,-1200]:
			var j:=Journal.new()
			var pop:=j.herd_for(town,190,0)
			var record:Dictionary=pop.animals[3]
			record.born=born
			var w:=Life.new()
			root.add_child(w)
			w.build(190,town)
			w.sync_population(pop)
			w.history.hour=17
			w.hour=17.75
			var deer:Dictionary=w.animals[3]
			deer.body.position=w.WOLF_DEN+Vector3(2.1,0.,0.)
			deer.body.rotation.y=0.
			w.wolves[0].body.position=w.WOLF_DEN
			w.wolves[0].body.rotation.y=0.
			w.quarry=deer
			w.begin_pursuit()
			for f in 60:
				w.animate_wolves(f*.01,.01)
				if f==0:assert(w.carcass.is_empty() and record.alive)
				if not w.carcass.is_empty():break
			assert(not w.carcass.is_empty() and not record.alive)
			var portion:float=w.carcass.meat_left
			j.remember_hunt(record,town)
			assert(is_equal_approx(portion,j.town_history(town).pack.fullness))
			assert(portion>=.50 and portion<=1.)
			assert(town!="辽东" or "狍" in w.pack_brief())
			# The same kill must not grow when restored after a calendar jump.
			pop.day+=400
			assert(is_equal_approx(portion,Pop.deer_meal(pop,record,w.cervid)))
			record.condition=40
			assert(Pop.deer_meal(pop,record,w.cervid)<=portion)
			sizes.append(portion)
			w.free()
		print(town," 41 / 260 / 1200 days ",sizes)
		assert(sizes[0]<sizes[1] and sizes[1]<sizes[2])
		adult.append(sizes[2])
	assert(adult[0]<adult[1] and adult[1]<=adult[2])
	print("PASS species, age, condition, same food at live kill and calendar tick, frozen size after death")
	quit()
