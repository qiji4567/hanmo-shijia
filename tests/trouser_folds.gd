extends SceneTree
const Walker=preload("res://atlas/walker_body.gd")
const Stride=preload("res://atlas/resident_stride.gd")
func _initialize():run.call_deferred()
func floor_y(_x:float,_z:float)->float:return .0

func run():
	var actor=Walker.new()
	root.add_child(actor)
	actor.build()
	actor.bind_ground(floor_y)
	var gait=actor.gait
	for hz in [24,60]:
		var knee=0.
		var ankle=0.
		var asymmetry=0.
		var release=0.
		var diff=0.
		var last=Vector2.ZERO
		for k in 4*hz:
			var t=float(k)/hz
			actor.figure.position=Vector3.FORWARD*minf(t,3.)*4.1
			gait.drive(actor.row,t,t<3.,actor,Vector2.ZERO,t<3.)
			for j in 2:
				var piece=gait.cloth_legs[j]
				assert(piece.get_blend_shape_count()==2)
				var a=piece.get_blend_shape_value(0)
				var b=piece.get_blend_shape_value(1)
				assert(a>=0. and b>=0. and a+b<=1.00001)
				knee=maxf(knee,a)
				ankle=maxf(ankle,b)
				if j==0:
					if k>0:diff=maxf(diff,last.distance_to(Vector2(a,b)))
					last=Vector2(a,b)
				if t>3.8:release=maxf(release,a+b)
			var leg=gait.cloth_legs[1]
			asymmetry=maxf(asymmetry,absf(leg.get_blend_shape_value(0)-last.x))
		print(hz," Hz knee ",knee," ankle ",ankle," asymmetry ",asymmetry," settled ",release," frame ",diff)
		assert(knee>.32 and ankle>.13 and asymmetry>.16 and release<.24)
		gait.relax()
		for piece in gait.cloth_legs:
			assert(piece.mesh==Stride.pants)
			for j in 2:assert(piece.get_blend_shape_value(j)==.0)
	var mesh=Stride.pants
	var base=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var shapes=mesh.surface_get_blend_shape_arrays(0)
	var peak=[.0,.0]
	for j in 2:
		var verts=shapes[j][Mesh.ARRAY_VERTEX]
		for i in base.size():
			var press=base[i].distance_to(verts[i])
			peak[j]=maxf(press,peak[j])
			if base[i].y>-.06:assert(press<.00001)
	print("Vertices ",base.size()," peak displacement, metres ",peak)
	assert(peak[0]>.007 and peak[1]>.003)
	actor.free()
	print("PASS dual sewn folds, normalized pressure, leg independence, release and loose layers")
	quit()
