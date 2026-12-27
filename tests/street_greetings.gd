extends SceneTree
const Greetings=preload("res://atlas/street_greetings.gd")
func _initialize():call_deferred("run")
func run():
	var routes=[]
	for i in 3:
		var actor=Node3D.new()
		root.add_child(actor)
		actor.position=Vector3(i*.55,0.,-3.*i)
		routes.append({"row":[actor,null,null,null,null,"行商"],"walking":true,"stage":"duty"})
	# No greeting for somebody walking in the same direction.
	Greetings.update(routes,0.,Vector3.ZERO)
	for r in routes:assert(r.salute=="")
	var a=routes[0]
	var b=routes[1]
	b.row[0].rotation.y=PI
	b.row[0].visible=false
	Greetings.update(routes,.1,Vector3.ZERO)
	assert(a.salute=="")
	b.row[0].visible=true
	Greetings.update(routes,.2,Vector3.ZERO)
	assert(a.salute=="greet" and b.salute=="nod" and routes[2].salute=="")
	assert(a.angle<0. and b.angle<0.)
	var models=[]
	for i in 2:
		var body=load("res://luoyang/person.gd").new()
		routes[i].row[0].add_child(body)
		body.build(i,33,false)
		models.append(body)
	for k in 160:
		var t=.2+k/60.
		Greetings.update(routes,t,Vector3.ZERO)
		for i in 2:
			var body=models[i]
			body.activity=routes[i].salute
			body.attention=routes[i].angle
			body.encounter=routes[i].beat
			body.follow(t,routes[i].row[0].position,0.,Vector2.ZERO,true)
		if k==62:
			assert(models[0].hold.x>.85 and models[1].hold.x<.1)
			assert(models[1].gaze.x>.135 and models[1].lean>.05)
	assert(a.salute=="" and b.salute=="" and models[0].hold.x<.02)
	Greetings.update(routes,5.,Vector3.ZERO)
	assert(a.salute=="")
	Greetings.update(routes,10.,Vector3.ZERO)
	assert(a.salute=="greet")
	b.stage="homeward"
	Greetings.update(routes,10.1,Vector3.ZERO)
	assert(a.salute=="" and b.salute=="")
	print("PASS visible encounter, delayed nod, release, cooldown and duty change")
	quit()
