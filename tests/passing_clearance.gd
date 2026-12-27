extends SceneTree
const Traffic=preload("res://atlas/street_greetings.gd")
func height_at(x:float,z:float):return .02*x+.036*z
func _initialize():call_deferred("run")
func run():
	for separation in [0.,.2336,.60,1.2]:
		var routes=[]
		for i in 2:
			var actor=Node3D.new()
			root.add_child(actor)
			routes.append({"row":[actor,null,null,null,null,"行商"],"stage":"duty"})
		var nearest=INF
		var last=0.
		for k in 321:
			for i in 2:
				var pos=Vector3((k-160)*.025*(1.-2.*i),0.,i*separation)
				routes[i].position=pos
				pos.y=height_at(pos.x,pos.z)
				routes[i].row[0].position=pos
			Traffic.give_way(routes,self)
			var a=routes[0].row[0].position
			var b=routes[1].row[0].position
			assert(absf(a.y-height_at(a.x,a.z))<.00001)
			assert(absf(last-a.z)<.016)
			last=a.z
			assert(routes[0].position.z==0. and a.x==routes[0].position.x)
			nearest=minf(nearest,a.distance_to(b))
		print("before ",separation," after ",nearest)
		assert(nearest>.859 and absf(last)<.0001)
		for r in routes:r.row[0].free()
	print("PASS pair clearance, continuous displacement, ground contact and return to lane")
	quit()
