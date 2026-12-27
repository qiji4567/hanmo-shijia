extends SceneTree
const Meadow=preload("res://atlas/meadow_floor.gd")
func _initialize():
	for mesh in [Meadow.new().tuft(850,true),Meadow.new().tuft(1721,false),Meadow.new().blossoms(531)]:
		var a:Array=mesh.surface_get_arrays(0)
		var coords:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
		var roots:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
		var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var petals:=0
		var discs:=0
		for i in range(0,ids.size(),3):
			var v:=coords[ids[i]].y
			for j in range(i,i+3):
				var p:=coords[ids[j]]
				assert(roots[ids[j]]==roots[ids[i]] and absf(p.x)<=1.)
				assert((v>=2.)==(p.y>=2.) and (v==4.)==(p.y==4.))
			if v==4.:discs+=1
			elif v>=2.:petals+=1
		if discs>0:
			assert(discs==32 and petals==256)
		else:assert(petals==0)
	print("PASS vein coordinates, 32 curved petals and raised discs, integral roots, separate stem tags")
	quit()
