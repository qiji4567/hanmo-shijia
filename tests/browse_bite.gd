extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
const Grass=preload("res://atlas/meadow_tracks.gd")
func _initialize():run.call_deferred()

func run():
	var flat:=func(_p):return 0.
	var field:=Grass.new()
	for calf in [false,true]:
		var body:=Node3D.new()
		root.add_child(body)
		body.position=Vector3(3.,0.,57.)
		body.scale=Vector3.ONE*(.71 if calf else 1.09)
		var rig:=Rig.new()
		body.add_child(rig)
		rig.build(false,false,.14,calf)
		var deer:={"body":body,"rig":rig}
		for hz in [15,24,60]:
			field.clear()
			rig.pose(.32,0.,0.,0.,1.,0.,false,flat)
			deer.water_trip=1.
			field.trace(deer,.19)
			deer.water_trip=0.
			field.trace(deer,0.)
			field.trace(deer,.19,Vector3(200.,0.,0.))
			deer.tuft=Vector2.INF
			field.trace(deer,.19)
			assert(rig.mouthful==null or not rig.mouthful.visible)
			deer.erase("tuft")
			field.trace(deer,.19)
			assert(rig.mouthful!=null and rig.mouthful.visible)
			var feed:=rig.mouthful
			var remaining:=feed.length_left
			rig.pose(.32,0.,0.,0.,1.,0.,false,flat)
			assert(feed.length_left==remaining)
			var duration:=0.
			while feed.visible and duration<4.:
				duration+=1./hz
				rig.pose(.32+duration,1./hz,0.,0.,1.,0.,false,flat)
				assert(feed.length_left<remaining)
				remaining=feed.length_left
				assert(feed.position.distance_to(rig.muzzle_point())<.078)
			print(hz," Hz calf ",calf," bite seconds ",duration)
			assert(duration>1.1 and duration<2.2)
			rig.pose(.32,0.,0.,0.,1.,0.,false,flat)
			for i in 6:field.trace(deer,1.)
			assert(feed.visible)
			feed.hide()
			field.trace(deer,.22)
			assert(not feed.visible)
			field.clear()
			field.trace(deer,.19)
			assert(feed.visible)
			rig.pose(.42,.1,0.,0.,0.,1.)
			assert(not feed.visible)
		body.free()
	print("PASS adult and calf gather, chew, pause, alarm, bare ground, water and missing tuft")
	quit()
