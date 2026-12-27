extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
const Wardrobe=preload("res://atlas/wardrobe.gd")
const Body=preload("res://atlas/resident_head.gd")
const Drape=preload("res://atlas/resident_drape.gd")
const Stride=preload("res://atlas/resident_stride.gd")

func _initialize():run.call_deferred()

func check_weights(suit:Node3D):
	var count=0
	var drape=suit.get_node("Drape")
	for piece in suit.get_children():
		if not piece is MeshInstance3D:continue
		assert(piece.skin and piece.get_node(piece.skeleton)==drape)
		assert(drape.get_bone_count()==piece.skin.get_bind_count())
		var a=piece.mesh.surface_get_arrays(0)
		for i in a[Mesh.ARRAY_VERTEX].size():
			var total=0.
			for k in 4:
				var b=a[Mesh.ARRAY_BONES][i*4+k]
				assert(b>=0 and b<drape.get_bone_count())
				total+=a[Mesh.ARRAY_WEIGHTS][i*4+k]
			assert(absf(1.-total)<.00011)
			count+=1
	return count

func run():
	var land=Land.new()
	land.build(190,100.)
	var folk=Folk.new()
	root.add_child(folk)
	folk.build("洛阳",land)
	var row=folk.people[37]
	var agent=row[0]
	var profile=folk.assignments[37].profile
	var stride=Stride.new()
	agent.rotation=Vector3.ZERO
	agent.position=Vector3(0.,land.height_at(0.,0.),0.)
	stride.fit(row)
	var weighted=0
	var panels=0
	var peak=0.
	var worst=0.
	var rebound=0.
	for cut in [3,4,7,2,6,1,8,5,9,0]:
		Wardrobe.apply(agent,row[4],cut*1000+106)
		Body.shape_figure(agent,row[4],row[3],profile,row[5])
		Wardrobe.set_wind(Vector2(6.2,.3))
		Wardrobe.set_wet(.15)
		var before=0.
		for k in 100:
			agent.position.z=-minf(k,70.)/30.
			agent.position.y=land.height_at(0.,agent.position.z)
			stride.drive(row,2.+k/30.,k<=70,land)
			var cloth=stride.drape
			if k==0:
				assert(cloth.cut==cut)
				weighted+=check_weights(agent.get_node("Attire"))
			for i in cloth.anchors.size():
				var disp=cloth.offsets[i]
				assert(disp.is_finite() and disp.length()<.371)
				worst=maxf(worst,cloth.floors[i]-disp.dot(cloth.outward[i]))
				panels+=1
			peak=maxf(peak,cloth.peak)
			if k==71:
				before=cloth.offsets[0].x
				Wardrobe.set_wind(Vector2.ZERO)
			if k==97:rebound=maxf(rebound,absf(before-cloth.offsets[0].x))
		print("Cut ",cut," pressure ",stride.drape.presses," travel ",stride.drape.peak," gap ",worst)
		stride.relax()
		for off in stride.drape.offsets:assert(off==Vector3.ZERO)
	print("Cloth vertices ",weighted," panels ",panels," peak ",peak," penetration ",worst," recovery ",rebound)
	assert(worst<.0002 and rebound>.012 and peak>.105)
	land.free()
	print("PASS ten cuts, limb constraints, wind recovery, rest and refitting")
	quit()
