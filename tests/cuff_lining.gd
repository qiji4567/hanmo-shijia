extends SceneTree
func _initialize():run.call_deferred()
func run():
	var completed=0
	for style in 5:
		var person=preload("res://luoyang/person.gd").new()
		root.add_child(person)
		person.build(style,15,false)
		for part in person.rig.body_parts:
			if not part.name.begins_with("Cuff"):continue
			var mesh=part.mesh
			var src=person.meshes["Cuff"+str(style)]
			for i in mesh.get_surface_count():
				var a=mesh.surface_get_arrays(i)
				var original=src.surface_get_arrays(i)
				var v=a[Mesh.ARRAY_VERTEX]
				var old=original[Mesh.ARRAY_VERTEX].size()
				if old==v.size():continue
				var size=33
				assert(v.size()==old+size*9)
				assert(a[Mesh.ARRAY_INDEX].size()==original[Mesh.ARRAY_INDEX].size()+9*32*6)
				for row in 9:
					var at=old+size*row
					assert(v[at].distance_to(v[at+size-1])<.0002)
					for j in size:
						var k=at+j
						assert(v[k].is_finite() and a[Mesh.ARRAY_NORMAL][k].is_normalized())
						if j>0:assert(v[k].distance_to(v[k-1])<.022)
						assert(a[Mesh.ARRAY_WEIGHTS][4*k+1]>.999)
						var response=a[Mesh.ARRAY_TEX_UV2][k].x
						if row==0:assert(absf(response-.28)<.002)
						if row==8:assert(.29<response and response<.45)
				completed+=1
		person.free()
	assert(completed==10)
	print("PASS ten cuffs, continuous seam, pinned lining, free edge")
	quit()
