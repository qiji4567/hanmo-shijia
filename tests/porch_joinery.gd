extends SceneTree
func _initialize():run.call_deferred()
func run():
	var game=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(game)
	game.automatic=false
	game.visit(0)
	var d=game.district
	d.street()
	var f=d.households
	var places=f.street_evening.routines.filter(func(r):return r.has("stand"))
	var target=places[0]
	var collision={}
	var wood=target.stand.get_child(0).mesh
	print("Checking ",places.size()," places")
	for r in places:
		var table=r.stand
		assert(table.visible and r.stool.visible)
		assert(table.get_child_count()==1 and table.get_child(0).mesh==wood)
		assert(r.stool.get_child_count()==1 and r.stool.get_child(0).mesh!=wood)
		for leg in [r.stool,table]:
			var p=leg.position
			assert(absf(p.y-d.land.height_at(p.x,p.z))<.001)
		var surface=table.transform*(Vector3.UP*.656)
		assert(surface.distance_to(r.dish_spot-Vector3.UP*.039)<.001)
		assert(absf(r.stool.to_local(f.to_global(r.seat)).z-.223)<.001)
		assert(table.basis.z.is_equal_approx(r.stool.basis.z))
		assert(r.row[0].is_inside_tree())
		collision[r.row[0].name]=0
	game.advance_time(10.31)
	game._process(.01)
	var from=target.stand.global_transform
	for i in 256:
		d.elapsed+=.15
		f.animate(d.elapsed,d.local_hour)
		assert(target.stand.visible and target.stand.global_transform==from)
		for r in places:
			if r.stage!="homeward":continue
			for o in places:
				var p=o.stand.to_local(r.row[0].global_position)
				var distance=Vector2(maxf(absf(p.x)-.216,0.),maxf(absf(p.z)-.151,0.)).length()
				if distance<.174:
					print("Close ",r.row[0].name," ",o.row[0].name," pos ",p," at ",r.position)
					collision[r.row[0].name]+=1
	print("Standing in table envelope ",collision)
	assert(target.stage=="porch")
	assert(collision.values().max()==0)
	for r in places:
		if r.load_prop==null or not r.has("rack"):continue
		for o in places:
			if o.seat.distance_to(r.seat)>2.:continue
			for j in 32:
				var p=o.stand.to_local(f.to_global(r.rack*Vector3(0.,0.,.694*(j/15.5-1.))))
				assert(absf(p.x)>.241 or absf(p.z)>.176)
	print("PASS stable supper furniture, shared bevelled meshes, floor and bowl height")
	quit()
