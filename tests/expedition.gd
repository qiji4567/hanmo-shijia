extends SceneTree

func _initialize(): call_deferred("run")

func run():
	var ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.begin(0)
	var w=ui.world
	assert(w.dispatch([0,7],0,60,2)!="")
	assert(w.soldiers[0]==850 and w.stores[0]==1400)
	ui.order("出征")
	ui.select_city(2)
	ui.dispatch()
	assert(w.battle==null and w.army.force==510)
	ui.order("休养")
	assert(w.battle!=null)
	ui.retreat()
	ui.return_from_battle()
	assert(w.army.is_empty() and w.battle==null and w.soldiers[0]==850)
	for commander in 3:
		ui.begin(1)
		w=ui.world
		w.owner[3]=1
		assert(w.dispatch([1,3,2],commander,60,2)!="")
		assert(w.dispatch([1,3,4],commander,60,1)=="")
		w.act("休养",1)
		assert(w.army.step==1 and w.battle==null)
		w.act("休养",1)
		if commander==1:
			assert(w.battle!=null)
			for i in 5: w.battle.clash(i%3,0)
			w.finish_battle()
		else:
			assert(w.army.is_empty() and w.battle==null)
	print("PASS route validation, UI dispatch, monthly march, retreat, supply and settlement")
	quit()
