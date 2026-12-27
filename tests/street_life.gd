extends SceneTree
## Exercise a complete arrival, pause and departure using real shop positions.
const Market = preload("res://luoyang/market.tscn")

func _initialize():
	call_deferred("run")

func run():
	var scene = Market.instantiate()
	scene.setup("洛阳", 6, 190)
	root.add_child(scene)
	scene.set_process(false)
	var stopped := false
	var resumed := false
	var start_at := 0.0
	for i in 1800:
		scene.time += 1.0 / 30.0
		for j in range(1, scene.walkers.size(), 3):
			scene.advance_walker(j, 1.0 / 30.0)
			var row = scene.walkers[j]
			var gait = row[2]
			if gait.browsing > .99 and gait.speed == 0.0:
				assert(abs(row[0].position.x) > 1.9)
				assert(abs(row[0].transform.basis.z.x) > .88)
				row[0].set_meta("stopped", true)
				stopped = true
				start_at = maxf(start_at, gait.travel)
			if row[0].has_meta("stopped") and gait.speed == 1.0 and gait.browsing == 0.0:
				resumed = true
		if resumed: break
	assert(stopped and resumed and start_at > 0.0)
	print("PASS customer turned, waited at the stall and resumed walking")
	quit()
