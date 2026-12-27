extends SceneTree
const Chat=preload("res://atlas/porch_chat.gd")
const Person=preload("res://luoyang/person.gd")
func _initialize():run.call_deferred()
func run():
	var rows=[]
	var speakers={}
	for i in 4:
		var chair=Node3D.new()
		var adult=Node3D.new()
		root.add_child(chair)
		root.add_child(adult)
		adult.position.x=(i-1.)*.92
		chair.position=adult.position+Vector3.FORWARD*.223
		var body=Person.new()
		adult.add_child(body)
		body.build([3,0,3,2][i],87+i,false)
		body.stool=true
		var home=Transform3D.IDENTITY
		if i==3:home.origin.x=8.
		rows.append({"home":home,"stage":"porch","sitting":true,"eating":false,"porch_time":13.,"stool":chair,"row":[adult],"body":body,"last":Vector3.INF,"feet":[Vector3.INF,Vector3.INF]})
	var fastest=0.
	var drift=0.
	var peak=0.
	var switched=0
	var current=-1
	var talk=-1
	var turn=0.
	for k in 325:
		var t=k/24.
		var speaking=0
		for i in 4:
			var r=rows[i]
			var body=r.body
			Chat.prepare(body,r,rows,t,Transform3D.IDENTITY)
			body.pose(t,0.,0.,1.)
			assert(body.partner.is_finite()==(i!=3))
			if r.body.speaking_turn:
				talk=i
				speaking+=1
				if body.jaw>.31:speakers[i]=true
				peak=maxf(peak,body.explain)
			var dir=body.rig.get_bone_global_pose(body.rig.HEAD).basis.z
			if r.last.is_finite():fastest=maxf(fastest,r.last.angle_to(dir)*24.)
			turn=maxf(turn,Vector3.BACK.angle_to(dir))
			r.last=dir
			for j in 2:
				var foot=body.rig.get_bone_global_pose(body.limbs[j]+6).origin
				if r.feet[j].is_finite():drift=maxf(drift,foot.distance_to(r.feet[j]))
				r.feet[j]=foot
		assert(speaking==1)
		if talk!=current:switched+=1
		current=talk
	rows[0].eating=true
	rows[1].stage="inside"
	for r in rows:
		Chat.prepare(r.body,r,rows,19.,Transform3D.IDENTITY)
		assert(not r.body.partner.is_finite() and not r.body.speaking_turn)
	print("Turns ",switched," replies ",speakers," speed ",rad_to_deg(fastest)," angle ",rad_to_deg(turn)," gesture ",peak," feet ",drift)
	assert(switched>=4 and speakers.size()==3 and peak>.52 and drift<.001)
	assert(turn>1.09 and turn<1.86 and fastest<4.7)
	print("PASS household-only seated turns, planted feet, movement and release during meal or absence")
	quit()
