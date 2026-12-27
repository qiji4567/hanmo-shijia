extends SceneTree
const Cuts=preload("res://atlas/cut_stalks.gd")
func _initialize():call_deferred("run")
func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	var grain=preload("res://tests/village_reap.gd").autumn(atlas.village_world)
	atlas.visit(24)
	var d=atlas.district
	d.select_view(1)
	d.street()
	var f=d.households
	var worker=f.residents.he_zhao
	var stand=d.grain_rows
	for mesh in [stand.multimesh.mesh,stand.get_node("EarDetail").multimesh.mesh]:
		var ids={}
		for c in mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:ids[roundi(c.a*255.)]=true
		assert(ids.size()==24 and ids.has(0) and ids.has(23))
		assert(mesh.get_meta("stems").size()==24)
	var count=0
	var held=0
	var dropped=0
	var settled=0
	for k in 276:
		d.camera.global_position=worker.global_position+Vector3(-2,1.35,1.25)
		d.camera.look_at(worker.global_position+Vector3.UP)
		f.animate(k/24.)
		d.harvest_visuals()
		if not stand.has_meta("stubble"):continue
		var marks=stand.get_meta("stubble")
		for piece in marks.pieces:
			if piece.resting:
				settled+=1
				continue
			piece._process(1./24.)
			assert(piece.base.is_finite() and piece.tip.is_finite())
			assert(absf(piece.tip.distance_to(piece.base)-piece.span)<.009)
			if piece.worker!=null and piece.age>.207:
				assert(piece.to_global(Vector3.UP*.54).distance_to(worker.near_body.palm(1))<.001)
				held+=1
			if piece.worker==null:
				assert(piece.base.y>=piece.soil and piece.tip.y>=piece.soil)
				dropped+=1
		if marks.count>count:
			assert(worker.near_body.cutting)
			count=marks.count
			print("Frame ",k," cut count ",count," at ",marks.last_cut)
		assert(Cuts.sweep(stand,worker.field_tools,worker.near_body)==0)
		assert(atlas.village_world.farm_view().ripe==grain)
	print("Gather ",held," fall ",dropped," rest ",settled)
	assert(held>20 and dropped>30 and settled>60)
	assert(count>=2 and count<24)
	var mask=stand.get_meta("stubble")
	var changed=0
	for pixel in mask.pixels.get_data():
		if pixel>0:changed+=1
	assert(changed==count)
	d.set_farm({"stage":"stubble","crop":"粟"})
	for piece in mask.pieces:assert(piece.is_queued_for_deletion())
	assert(not stand.has_meta("stubble") and not stand.material_override.get_shader_parameter("has_stubble"))
	print("PASS both LODs share cut stems, no repeated harvest, cleared after season")
	quit()
