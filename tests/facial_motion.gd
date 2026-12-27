extends SceneTree
func _initialize():call_deferred("run")
func run():
	var subjects=[]
	for i in 2:
		var body=load("res://luoyang/person.gd").new()
		root.add_child(body)
		body.build(1,36,false)
		body.age_face(56 if i==0 else 22)
		body.activity="sift" if i==0 else ""
		subjects.append(body)
	var a=subjects[0]
	var b=subjects[1]
	assert(a.skin_layer!=b.skin_layer)
	assert(a.skin_layer.get_shader_parameter("maturity")>.5 and b.skin_layer.get_shader_parameter("maturity")==0.)
	var closed=0
	var gap=0.
	for k in 236:
		a.position.x=.05*k
		for body in subjects:body.pose(k/30.,0.,0.,0.)
		assert(a.expression.z==b.expression.z)
		if a.expression.z>.8:closed+=1
		if k>20 and k<90:assert(a.expression.y<-.003 and b.expression.y==0.)
		var throat:Transform3D=a.skin_layer.get_shader_parameter("collar")
		var head=a.rig.get_bone_global_pose(a.rig.HEAD)
		var chest=a.rig.get_bone_global_pose(a.rig.CHEST)
		var bind:Vector3=a.rig.rest_points[a.rig.HEAD]-a.rig.rest_points[a.rig.CHEST]
		gap=maxf(gap,(head*throat).origin.distance_to(chest*bind))
	print("blink samples ",closed," collar gap ",gap)
	assert(closed>0 and closed<14 and gap<.001)
	print("PASS stable blink, shared-mesh age isolation, tray gaze, neck to chest")
	quit()
