extends SceneTree
const Rig=preload("res://atlas/woodland_rig.gd")
const Life=preload("res://atlas/local_wildlife.gd")
func _initialize():run.call_deferred()

func run():
	var w:=Life.new()
	root.add_child(w)
	w.build(190)
	w.hour=10.
	var receiver:Dictionary=w.animals[0]
	var source:Dictionary=w.animals[1]
	var third:Dictionary=w.animals[2]
	var here:=Vector3(12,0,64)
	receiver.body.rotation.y=0.
	receiver.body.position=here
	source.body.position=here+Vector3(0,0,5)
	third.body.position=here-Vector3(0,0,6)
	# The turn ends before the next sample, but its position stays audible.
	w.animate_deer(source,.04,.04,source.body.position+Vector3.BACK*9.5)
	assert(source.flight_at.is_finite())
	var start:Vector3=source.flight_at
	source.activity="抬头警戒"
	w.social_step(.3)
	assert(receiver.warn_from==start and not source.flight_at.is_finite())
	var before:Vector3=receiver.body.position
	w.animate_deer(receiver,.1,.1,here-Vector3(0.,0.,20.))
	assert(receiver.body.position.is_equal_approx(before))
	assert(receiver.rig.listening.y<-.6 and receiver.activity=="抬头警戒")
	w.social_step(.3)
	assert(third.warning==0.)
	w.animate_deer(receiver,.2,.1,here-Vector3(0.,0.,12.))
	assert(receiver.rig.listening.y>.4)
	source.activity="低头啃草"
	for f in 25:w.animate_deer(receiver,.2+.1*f,.1,Vector3.INF)
	assert(receiver.warning==0. and receiver.rig.listening.length()<.08)
	w.free()
	var raise:=[]
	for breed in 3:
		var actor:=Node3D.new()
		root.add_child(actor)
		var rig:=Rig.new()
		actor.add_child(rig)
		rig.build(false,false,.23,false,breed)
		for fps in [15,24,60]:
			rig.pose(.0,0.,0.,0.,0.)
			rig.pose(.1,1./fps,3.,0.,0.,1.)
			assert(rig.tail_signal>rig.tail_tip and rig.tail_tip>0.)
			for i in fps:rig.pose(.1+i/float(fps),1./fps,3.,0.,0.,1.)
			assert(rig.tail_signal>.99 and rig.tail_tip>.97)
			if fps==60:raise.append(rig.get_bone_pose_rotation(Rig.TAIL).get_angle())
			for i in fps*2:rig.pose(1.2+i/float(fps),1./fps,0.,0.,0.)
			assert(rig.tail_signal<.002 and rig.tail_tip<.004)
			rig.pose(.1,0.,5.,0.,0.,1.,true)
			assert(rig.tail_signal==0. and rig.tail_tip==0.)
		actor.free()
	print("tail radians sika roe red ",raise)
	assert(raise[0]>raise[2] and raise[2]>raise[1])
	print("PASS local witness direction, direct priority, no relay, species-specific tail lag and reset")
	quit()
