extends SceneTree
## The courtyard flame is physical in the same local space as the seat.
func _initialize():run.call_deferred()
func run():
	var game=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(game)
	game.automatic=false
	game.visit(0)
	var d=game.district
	d.street()
	var h=d.hearths
	var worker=d.households.street_evening.routines[0]
	game.advance_time(10.31)
	game._process(.01)
	for step in 50:
		if worker.stage=="homeward":break
		d.elapsed+=.15
		d.households.animate(d.elapsed,d.local_hour)
	assert(worker.stage=="homeward")
	var home=worker.home
	var at=home*Vector3(-1.,1.61,2.)
	var target=h.sites.filter(func(s):return s.porch.origin==home.origin)[0]
	var bounds=target.lamp_stand
	var wick=target.supper_wick
	assert(bounds.mesh and absf(bounds.position.y-d.land.height_at(bounds.position.x,bounds.position.z))<.001)
	assert(wick.distance_to(bounds.transform*preload("res://atlas/porch_lamp.gd").WICK)<.001)
	assert(h.lamps.size()==4)
	h.present(0.,20.32,at,Vector2.ZERO)
	var active=h.lamps.filter(func(light):return light.visible and light.shadow_enabled)
	print("Reached ",d.town_name," ",worker.stage," sites ",h.sites.size()," wick ",wick," lights ",active.size())
	assert(active.size()==1 and active[0].position.distance_to(wick)<.01)
	assert(active[0].light_energy>1. and active[0].omni_range<6.)
	h.present(0.,20.32,at+Vector3.UP*20.,Vector2.ZERO)
	assert(h.lamps.all(func(light):return not light.shadow_enabled))
	h.present(0.,12.,at,Vector2.ZERO)
	assert(h.lamps.all(func(light):return not light.visible))
	h.present(0.,20.32,at,Vector2.ZERO)
	assert(h.lamps[-1].shadow_enabled)
	for r in h.routines:
		if r.home.origin==worker.home.origin:r.stage="inside"
	h.present(0.,20.32,at,Vector2.ZERO)
	assert(target.strength==0. and h.lamps.all(func(light):return not light.visible or light.position!=wick))
	print("PASS night meal light shares four-light pool, grounded, sleeps, daylight and distance release")
	quit()
