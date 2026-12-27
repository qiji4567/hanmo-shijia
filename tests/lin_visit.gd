extends SceneTree
func _initialize():run.call_deferred()
func run():
	var actor=load("res://luoyang/person.gd").new()
	root.add_child(actor)
	actor.build(1,"lin_po".hash(),false)
	actor.age_face(56)
	actor.activity="sift"
	var tray=preload("res://atlas/grain_tray.gd").new()
	actor.add_child(tray)
	var gaze_count=0
	var nod=0.
	var settle=-1.
	var reach=0.
	for k in 282:
		var offset=k%144
		actor.customer.target=Vector3(.59,1.66,-1.66) if offset<30 else Vector3(.59,1.66,1.66)
		actor.pose(k/30.,0.,0.,0.)
		tray.follow(actor,1./30.)
		if offset<30:assert(actor.watching<.001)
		if offset==56:settle=-1.
		if offset>=56 and offset<=64:
			settle=maxf(settle,actor.gaze.x)
		if offset==75:nod=maxf(nod,settle-actor.gaze.x)
		if actor.watching>.85:
			assert(tray.visible)
			gaze_count+=1
			reach=maxf(reach,actor.gaze.y)
		if offset>126:
			assert(actor.watching<.001 and actor.gaze.x>.29)
	print("held frames ",gaze_count," turn ",reach," nod ",nod)
	assert(gaze_count>60 and gaze_count<98 and reach>.235 and nod>.055)
	actor.activity=""
	actor.pose(10.,0.,0.,0.)
	assert(actor.visitor_pause==0. and actor.customer.greeting==0.)
	print("PASS two greetings, ignores rear, resumes work, leaves the stall")
	quit()
