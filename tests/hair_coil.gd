extends SceneTree
func _initialize():run.call_deferred()
func run():
	var factory=preload("res://luoyang/person.gd")
	factory.prepare()
	for style in [1,4]:
		var head=factory.meshes["Head"+str(style)]
		var labels=[]
		var rows=0
		for i in head.get_surface_count():
			var label=head.surface_get_material(i).resource_name
			labels.append(label)
			if label!="Hair":continue
			var data=head.surface_get_arrays(i)
			var v=data[Mesh.ARRAY_VERTEX]
			var n=data[Mesh.ARRAY_NORMAL]
			var indices=data[Mesh.ARRAY_INDEX]
			for j in indices:assert(j>=0 and j<v.size())
			for j in range(v.size()-65*21*2,v.size(),65):
				assert(v[j].distance_to(v[j+64])<.0001)
				assert(n[j].distance_to(n[j+64])<.002)
				rows+=1
			for j in v.size():
				assert(n[j].is_finite() and v[j].is_finite() and n[j].length()>.98)
		assert(rows==42)
		for label in ["Woman","Eyes","eyelashes01","Metal","Silk","Hair","wood"]:assert(label in labels)
		print("style ",style," closed loops ",rows)
	print("PASS tied hair, closed cross sections, normals and face surface preservation")
	quit()
