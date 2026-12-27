extends SceneTree
const Lod=preload("res://atlas/mesh_lod.gd")
func _initialize():run.call_deferred()
func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.set_process(false)
	atlas.automatic=false
	atlas.visit(0)
	var d=atlas.district
	d.select_view(8)
	print("district nodes ",d.find_children("*","",true,false).size()," meshes ",d.find_children("*","MeshInstance3D",true,false).size()," batches ",d.find_children("*","MultiMeshInstance3D",true,false).size())
	for label in ["草甸","街市","草甸复测"]:
		d.select_view(1 if label=="街市" else 8)
		var timings:=PackedFloat64Array()
		var updates:=PackedFloat64Array()
		for frame in 34:
			var t:=Time.get_ticks_usec()
			atlas._process(1./24.)
			var end:=Time.get_ticks_usec()
			Lod.present(d,d.on_foot or d.radius<180.,d.camera)
			if frame>=4:
				timings.append((Time.get_ticks_usec()-end)*.001)
				updates.append((end-t)*.001)
		timings.sort()
		updates.sort()
		print("%s radius %.1f tick %.3f p95 %.3f repeat LOD %.3f p95 %.3f ms"%[label,d.radius,updates[15],updates[28],timings[15],timings[28]])
	atlas.queue_free()
	await process_frame
	quit()
