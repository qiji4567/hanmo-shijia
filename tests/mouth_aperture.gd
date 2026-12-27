extends SceneTree
const Head=preload("res://atlas/resident_head.gd")

func _initialize():run.call_deferred()

func run():
	var low=INF
	var high=0.
	var corners=INF
	var vertices=0
	for i in Head.FACIAL_SHAPES.size():
		var levels=Head.FACE_LEVELS[i/2]
		var mesh=Head.head_mesh(Head.FACIAL_SHAPES[i],levels,-1)
		var a=mesh.surface_get_arrays(0)
		var p=a[Mesh.ARRAY_VERTEX]
		var u=a[Mesh.ARRAY_TEX_UV2]
		var first=p.size()-75
		vertices+=p.size()
		assert(u.size()==p.size() and first%97==0)
		var found=0
		for j in range(72,first,97):
			if absf(p[j].y-levels.w)>.0002:continue
			var start=first if p[j].y<levels.w else first+60
			for k in 15:
				var idx=j-7+k
				var rim=start+k
				assert(p[idx].distance_to(p[rim])<.00001)
				assert(u[idx].x==u[rim].x and u[rim].y==1. and u[idx].y==0.)
			found+=1
		assert(found==2)
		for j in 5:
			for k in 15:
				var idx=first+j*15+k
				if k==0 or k==14:corners=minf(corners,absf(p[idx].x))
				assert(is_equal_approx(u[idx].x,1.-.25*j) and u[idx].y==1.)
				assert(p[idx].z<-.055)
		var width=p[first+67].y-p[first+7].y
		assert(width>.0002 and width<.0004)
		low=minf(low,width)
		high=maxf(high,width)
		assert(a[Mesh.ARRAY_INDEX].size()==((first/97-1)*96-14+56)*6)
	print("Heads ",Head.FACIAL_SHAPES.size()," vertices ",vertices," closed height ",low,"..",high," narrowest corner ",corners)
	assert(corners>.024)
	print("PASS face lip rims, jaw weights and pocket seams for all portraits")
	quit()
