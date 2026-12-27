extends SceneTree
const Ends=preload("res://atlas/roof_ends.gd")
func _initialize():run.call_deferred()
func run():
	var e=Ends.new()
	var a=Ends.shape().surface_get_arrays(0)
	var count=a[Mesh.ARRAY_INDEX].size()/3
	assert(count==60)
	for p in a[Mesh.ARRAY_VERTEX]:assert(p.is_finite())
	for x in [Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD]:
		for sign_dir in [-1.,1.]:
			var direction=x.cross(Vector3.UP)*sign_dir
			e.batches.clear()
			e.strip(x*4.,x*4.+direction*1.31+Vector3.UP*.18,x,.44)
			var row=e.batches.values()[0]
			assert(row.size()==5)
			for placement in row:
				assert(placement.basis.z.dot(x)>.88)
				assert(placement.basis.y.y>.88 and absf(placement.basis.determinant()-1.)<.001)
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	for index in [0,24,29]:
		atlas.visit(index)
		var d=atlas.district
		var city=atlas.scenario.cities[index]
		var map=atlas.relief.lonlat(city[1],city[2])
		var w=atlas.climate.sample_at(map.x,map.z).duplicate()
		w.snow=.32
		w.wetness=.67
		d.elapsed_climate=1.
		d.present(.016,w,"冬",atlas.SKIES[w.kind],11.)
		var tiles=d.get_node("RoofEnds")
		for group in tiles.get_children():
			assert(group.multimesh.mesh==Ends.shape())
			var m=group.material_override
			assert(is_equal_approx(m.get_shader_parameter("snow"),.32))
			assert(is_equal_approx(m.get_shader_parameter("wet"),.67))
		print(city[0]," ",tiles.get_meta("tile_count")," tiles ",tiles.get_child_count()," batches")
		d.leave()
		await process_frame
	print("PASS four roof directions, curved tile geometry, wet and snow material propagation")
	quit()
