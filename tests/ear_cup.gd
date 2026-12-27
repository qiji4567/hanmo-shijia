extends SceneTree
const Cup=preload("res://atlas/guest_ear_cup.gd")
const Layers=preload("res://tests/resident_layers.gd")
const Hand=preload("res://tests/hand_surface.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
const UP=Basis(Vector3.LEFT,Vector3.BACK,Vector3.UP)

static func clearance(point:Vector3):
	# Radius of the solid exterior at the sampled height. The rim, wall
	# and ear thickness are those used for the in-game triangles.
	var half=.0
	for k in range(3,14):
		var a=Cup.PROFILE[k]
		var b=Cup.PROFILE[k+1]
		if point.y>=a.y:
			half=lerpf(a.x,b.x,clampf(inverse_lerp(a.y,b.y,point.y),.0,1.))
	var body=maxf(Vector2(point.x,point.z*Cup.RATIO).length()-half,point.y-Cup.SURFACE)
	var planar=Vector2((absf(point.x)-.046)*.86,point.z).length()-.054
	var ear=maxf(maxf(planar,.042-absf(point.x)),maxf(Cup.UNDER-point.y,point.y-Cup.SURFACE))
	return minf(body,ear)

func _initialize():run.call_deferred()
func run():
	var room=Node3D.new()
	root.add_child(room)
	var model=Cup.make(room,0)
	print("Mesh ",model.mesh.get_faces().size()/3," bounds ",model.mesh.get_aabb())
	var lowest=INF
	var depth=INF
	var missed=.0
	var collisions=0
	var inspect=Hand.new()
	for s in [-1,1]:
		var wrist=Node3D.new()
		wrist.add_child(MeshInstance3D.new())
		room.add_child(wrist)
		var hand=Fingers.fit(wrist,s)
		var a=hand.hand.mesh.surface_get_arrays(0)
		for tick in 31:
			var slide=smoothstep(.0,20.,tick)
			var grip=smoothstep(20.,30.,tick)
			var origin=Cup.WRIST
			origin.x=(origin.x+.073*(1.-slide))*s
			origin.y-=.003*(1.-grip)
			hand.cradle_cup(grip)
			var gaps=[INF,INF,INF,INF,INF,INF]
			var locations=[null,null,null,null,null,null]
			var points=Layers.deform(hand.hand,Transform3D(UP,origin))
			for i in points.size():
				var p=points[i]
				var g=clearance(p)
				var group=floori(a[Mesh.ARRAY_TEX_UV][i].x)-2
				if g<gaps[group]:
					gaps[group]=g
					locations[group]=p
				depth=minf(depth,g)
				lowest=minf(lowest,p.y)
			if tick%5==0:collisions+=inspect.check_folds(points,a[Mesh.ARRAY_INDEX])
			if tick==30:
				print("Hand ",s," gaps ",gaps," at ",locations)
				for j in [1,2,3,4,5]:missed=maxf(missed,gaps[j])
			elif gaps.min()<-.0003 and tick%5==0:print("Approach ",tick," ",gaps.min()," ",locations[gaps.find(gaps.min())])
			if tick==30:hand.close(.0)
	print("Floor ",lowest," deepest ",depth," missed ",missed," intersections ",collisions)
	inspect.free()
	room.free()
	assert(depth>-.00035 and lowest>.0 and missed<.001 and collisions==0)
	print("PASS both hands slide into the ears, settle and grip above the worktop")
	quit()
