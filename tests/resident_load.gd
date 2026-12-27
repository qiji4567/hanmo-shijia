extends SceneTree
const Folk=preload("res://atlas/townsfolk.gd")
const Land=preload("res://atlas/district_land.gd")
const Cargo=preload("res://atlas/citizen_load.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")

func _initialize():run.call_deferred()

func fingertips(rig:Skeleton3D):
	var hand=rig.hand
	var a=hand.mesh.surface_get_arrays(0)
	var bones=[]
	for i in rig.get_bone_count():
		bones.append(rig.get_bone_global_pose(i)*hand.skin.get_bind_pose(i))
	var gaps=[1.,1.,1.,1.,1.,1.]
	var close=0
	var deepest=0.
	var inside=0
	for i in a[Mesh.ARRAY_VERTEX].size():
		var v=a[Mesh.ARRAY_VERTEX][i]
		var p=Vector3.ZERO
		var group=5
		for j in 4:
			var b=a[Mesh.ARRAY_BONES][4*i+j]
			var w=a[Mesh.ARRAY_WEIGHTS][4*i+j]
			p+=w*(bones[b]*v)
			if b>0 and w>.45:group=int((b-1)/3.)
		var r=Vector2(p.y-Fingers.GRIP.y,p.z-Fingers.GRIP.z).length()-.0208
		gaps[group]=minf(gaps[group],r)
		if r<-.0005:inside+=1
		if absf(r)<.004:close+=1
		deepest=minf(deepest,r)
	print("Skin-shaft minima ",gaps," close vertices ",close," intrusions ",inside," depth ",deepest)
	return gaps

func run():
	var land=Land.new()
	land.build(190,100.)
	var folk=Folk.new()
	root.add_child(folk)
	folk.build("洛阳",land)
	var view=Camera3D.new()
	root.add_child(view)
	view.current=true
	var row=folk.people[0]
	var actor=row[0]
	var record=folk.assignments[0]
	var arm=row[4][0]
	var wrist=arm.get_meta("wrist")
	var high=0.
	var bend=0.
	var sweep=0.
	var sampled=0
	var gaps
	var scale_before=arm.scale
	for k in 195:
		var t=2.+k/30.
		view.position=actor.position+Vector3(-1.,1.5,2.)
		folk.animate(t,10.)
		if k<1:continue
		var pole=actor.get_node("ShoulderPole")
		assert(pole.visible and pole.get_meta("product")==record.job.product)
		var fingers=wrist.get_node("Knuckles")
		assert(fingers.get_bone_count()==16 and fingers.hand.skin.get_bind_count()==16)
		assert(fingers.hand.get_node(fingers.hand.skeleton)==fingers)
		if k==2:
			gaps=fingertips(fingers)
			assert(pole.hooks[0].mesh==pole.textile_basket and pole.hooks[0].mesh!=pole.basket)
		var target=pole.to_global(Vector3.BACK*Cargo.GRIP_Z)
		high=maxf(high,target.distance_to(wrist.to_global(Fingers.GRIP)))
		var elbow=arm.get_meta("elbow")
		var dir=wrist.global_position-elbow.global_position
		bend=maxf(bend,dir.angle_to(-wrist.global_basis.y))
		for item in actor.get_meta("burden"):assert(not item.visible)
		for h in pole.hooks:sweep=maxf(sweep,h.global_basis.y.angle_to(Vector3.UP))
		sampled+=1
		if k==70:arm.scale=Vector3(.82,.89,.82)
		if k==130:arm.scale=Vector3(1.22,1.,1.22)
	arm.scale=scale_before
	view.position+=Vector3(70.,20.,0.)
	folk.animate(8.55,10.)
	assert(not actor.get_node("ShoulderPole").visible)
	for item in actor.get_meta("burden"):assert(item.visible)
	assert(wrist.scale.is_equal_approx(Vector3.ONE))
	view.position=actor.position+Vector3(-2.,1.,-1.)
	folk.animate(8.6,10.)
	assert(actor.get_node("ShoulderPole").visible)
	assert(actor.get_node("ShoulderPole").hooks.size()==2)
	print("Samples ",sampled," wrist gap ",high," deviation ",rad_to_deg(bend)," basket ",rad_to_deg(sweep))
	assert(high<.0002 and sweep>.015 and bend<1.25)
	assert(gaps.min()>-.0004 and gaps.max()<.0015)
	land.free()
	print("PASS citizen shoulder, hand skin, grip and cargo levels")
	quit()
