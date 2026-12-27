extends SceneTree
const Wildlife=preload("res://atlas/local_wildlife.gd")
func _initialize():run.call_deferred()
func run():
	var w:=Wildlife.new()
	root.add_child(w)
	assert(w.pasture_edge(12.,1.)==50.9)
	# South wall, pier and projecting gate towers from the capital.
	w.pasture_stones.assign([Rect2(16.36,36.625,213.68,16.75),Rect2(12.04,38.06,4.32,13.88),
		Rect2(17.,51.862,5.2,4.5),Rect2(21.1,50.712,4.,3.6)])
	w.build(190,"洛阳")
	for size in [.42,.72,1.08,1.36]:
		var last:=w.pasture_edge(0.,size)
		for i in 3500:
			var x:=i*.01
			var edge:=w.pasture_edge(x,size)
			assert(absf(edge-last)<.01002)
			last=edge
			for rect in w.pasture_stones:
				var distance:=Vector2(x,edge).distance_to(Vector2(x,edge).clamp(rect.position,rect.end))
				assert(distance>=1.64*size+.109)
	var min_gap:=INF
	for hz in [15,24,60]:
		for i in hz*8:
			for j in 3:
				var member:Dictionary=w.animals[j]
				var before:Vector3=member.body.position
				var observer:=Vector3(14.+sin(i*2./hz)*7.,0.,59.)
				w.animate_deer(member,float(i)/hz,1./hz,observer)
				var p:Vector3=member.body.position
				assert(p.distance_to(before)*hz<3.401)
				for rect in w.pasture_stones:
					var a:=Vector2(p.x,p.z)
					min_gap=minf(min_gap,a.distance_to(a.clamp(rect.position,rect.end))/member.body.scale.y)
	assert(min_gap>1.64)
	print("minimum scaled root clearance ",min_gap)
	w.free()
	print("PASS 14000 wall and pier samples, continuous clearance and escape speed at 15/24/60 Hz")
	quit()
