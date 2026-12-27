extends SceneTree
func _initialize():call_deferred("run")
func run():
	var body=load("res://luoyang/person.gd").new()
	root.add_child(body)
	body.build(3,47,false)
	body.activity="read"
	var slips=load("res://atlas/bamboo_register.gd").new()
	body.add_child(slips)
	var gap=0.
	var high=-INF
	var low=INF
	var peak=-1.
	var forward=1.
	for i in 360:
		body.pose(i/60.,i*.062,.75,0.)
		slips.hold(body)
		if i<30:continue
		assert(slips.visible and slips.get_child_count()==12)
		high=maxf(high,slips.position.y)
		low=minf(low,slips.position.y)
		peak=maxf(peak,body.gaze.x)
		forward=minf(forward,body.gaze.x)
		for j in 2:
			var rim=slips.to_global(Vector3(.103*(2*j-1),-.023,.007))
			gap=maxf(gap,rim.distance_to(body.palm(j)))
	print("grip gap m ",gap," rise ",high-low," gaze ",forward,"..",peak)
	assert(gap<.025 and high-low>.16 and peak>.31 and forward<.08)
	print("PASS bound slips held at two edges, lift, scan and check road")
	quit()
