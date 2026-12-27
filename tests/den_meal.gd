extends SceneTree
const Wildlife=preload("res://atlas/local_wildlife.gd")
const Journal=preload("res://atlas/field_journal.gd")
func _initialize():run.call_deferred()
func setup(journal:Journal,town:String)->Wildlife:
	var w:=Wildlife.new()
	root.add_child(w)
	w.build(190)
	w.sync_population(journal.herd_for(town,190,60))
	w.bind_life_history(journal.town_history(town))
	w.hour=10.
	w.history.hour=1450
	w.animate(0.,0.)
	return w
func run():
	for town in ["邺","竹里村","洛阳"]:
		var j:=Journal.new()
		var w:=setup(j,town)
		assert(not w.pups.is_empty())
		var before:=w.pack_fullness
		var ate:={}
		var delivered:=false
		var reducing:=false
		for i in 240:
			w.animate(i/24.,1./24.)
			if w.morsel!=null and w.morsel.visible:
				if w.morsel.position.is_equal_approx(w.DEN_TABLE):delivered=true
				if w.morsel.scale.x<.6:reducing=true
			for k in w.pups.size():
				if w.pups[k].activity=="低头接食":ate[k]=true
			if i==96:print(town," ",w.wolves[0].activity," ",w.wolves[0].body.transform*w.wolves[0].rig.muzzle_point()-w.DEN_TABLE," ",w.den_ready," ",w.pups[0].activity)
		print(town," pups ",w.pups.size()," ate ",ate.size()," fullness ",before," to ",w.pack_fullness)
		if town=="洛阳":
			assert(ate.is_empty() and w.provided_day==-1 and w.morsel==null)
			w.free()
			continue
		assert(delivered and reducing and not w.morsel.visible)
		assert(ate.size()==w.pups.size() and w.provided_day==60)
		assert(is_equal_approx(w.pack_fullness,before-.034*w.pups.size()))
		var after:=w.pack_fullness
		var saved:=j.snapshot().duplicate(true)
		assert(Journal.new().restore(saved,1450))
		assert(not Journal.valid_histories(j.animal_histories,1450,{town:{"animals":[]}}))
		var prior_version:=saved.duplicate(true)
		prior_version.animal_histories[town].pack.erase("provided_day")
		assert(Journal.new().restore(prior_version,1450))
		w.free()
		w=setup(j,town)
		for i in 100:w.animate(i/24.,1./24.)
		assert(w.provided_day==60 and is_equal_approx(w.pack_fullness,after))
		j.town_history(town).pack.provided_day=61
		assert(not Journal.new().restore(j.snapshot(),1450))
		w.free()
	print("PASS litter feeding, hungry den, single debit and saved delivery")
	quit()
