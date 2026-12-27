extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
const Marks=preload("res://atlas/meadow_tracks.gd")

func _initialize():run.call_deferred()

func run():
	var marks:=Marks.new()
	var offset:=Vector3(-110.,0.,96.)
	for young in [false,true]:
		var body:=Node3D.new()
		root.add_child(body)
		var rig:=Rig.new()
		body.add_child(rig)
		rig.build(false,false,.14,young)
		var member:={"body":body,"rig":rig}
		body.position=Vector3(97.,11.,-33.)
		body.rotation.y=1.16
		var axis:=Vector2(body.basis.x.x,body.basis.x.z)
		for size:float in [.72,1.,1.23]:
			body.scale=Vector3.ONE*size
			for slope:float in [-.10,0.,.10]:
				var floor_at:=func(p:Vector2)->float:return 11.+slope*axis.dot(p-Vector2(97.,-33.))
				var bounds:=Vector2(INF,-INF)
				for i in 64:
					rig.pose(i/24.,0.,0.,0.,1.,0.,false,floor_at)
					var tip:=body.transform*rig.muzzle_point()
					var gap:float=(tip.y-floor_at.call(Vector2(tip.x,tip.z)))/size
					bounds=Vector2(minf(gap,bounds.x),maxf(gap,bounds.y))
					var half:=rig.get_bone_pose_rotation(Rig.WITHERS)
					assert((half*half).angle_to(rig.get_bone_pose_rotation(Rig.NECK))<.002)
				print("fawn=",young," size=",size," slope=",slope," gap=",bounds)
				assert(bounds.x>.07 and bounds.y<.101 and bounds.y-bounds.x>.016)
				marks.clear()
				marks.trace(member,1.,offset,11.,floor_at)
				assert(marks.cropped(body.transform*rig.muzzle_point()+offset)>.06)
				marks.clear()
				for high:float in [-.6,.6]:
					marks.trace(member,1.,offset,11.,func(_p):return 11.+high)
				member.water_trip=1.
				marks.trace(member,1.,offset,11.,floor_at)
				member.water_trip=0.
				for value:Vector2 in marks.cells.values():assert(value.y==0.)
		body.free()
	print("PASS hillside feeding, shoulder skin, scaled jaw and terrain-relative bite marks")
	quit()
