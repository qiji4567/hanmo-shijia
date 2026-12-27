extends SceneTree
## Both turn directions, under the same route clock as the market.
const Schedule=preload("res://atlas/street_evening.gd")
func _initialize():call_deferred("run")
func run():
	var schedule=Schedule.new()
	for i in [0,3]:
		var parent=Node3D.new()
		root.add_child(parent)
		var body=load("res://luoyang/person.gd").new()
		parent.add_child(body)
		body.build(i,33,false)
		var r={"row":[parent,Vector3.ZERO,Vector3(7.,0.,0.),null,null,"行商"],"duty_time":12.4+(i%4)-Schedule.TURN_SECONDS,"pivot":0.}
		var last=[Vector3.ZERO,Vector3.ZERO]
		var high=[0,0]
		var planted=0.
		var start=0.
		for k in 157:
			schedule._duty(r,i,0. if k==0 else .01,false)
			parent.position=r.position
			body.pivot=r.pivot
			body.follow(k*.01,parent.position,0.,Vector2.ZERO,r.walking)
			if k==0:start=parent.rotation.y
			if k<156:assert(not r.walking and absf(parent.position.x-7.)<.001)
			for j in 2:
				var foot=body.global_transform*body.rig.get_bone_global_pose(body.limbs[j]+6).origin
				if foot.y>.11 and last[j].y<=.11:high[j]+=1
				# During each 39-tick swing, test the opposite, planted shoe.
				var swinging=(int(k/39.)+1-i%2)%2
				if k%39>0 and j!=swinging:
					planted=maxf(planted,foot.distance_to(last[j]))
				last[j]=foot
		print(i," lifts ",high," support delta ",planted)
		assert(high==[2,2] and planted<.002)
		assert(cos(parent.rotation.y-start)<-.999)
		schedule._duty(r,i,.02,false)
		assert(r.walking and r.position.x<7.)
		parent.free()
	print("PASS turn on both sides with alternating support and on-time departure")
	quit()
