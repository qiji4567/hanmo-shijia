extends SceneTree
## Measure clearance to the woven bowl and the circular rim separately.
const Person=preload("res://luoyang/person.gd")
const Tray=preload("res://atlas/grain_tray.gd")
func _initialize():run.call_deferred()
func gap(p:Vector3):
	var q=Vector2(Vector2(p.x,p.z).length(),p.y)
	var end=Vector2(.2174,.054)
	var bottom=Vector2(.155,0.)
	var wall=q.distance_to(Geometry2D.get_closest_point_to_segment(q,bottom,end))
	if q.x<bottom.x:wall=minf(wall,absf(q.y))
	return minf(wall,q.distance_to(end)-.006)
func run():
	var body=Person.new()
	root.add_child(body)
	body.build(1,"lin_po".hash(),false)
	body.activity="sift"
	var tray=Tray.new()
	body.add_child(tray)
	var closest=[1.,1.,1.,1.,1.,1.]
	var farthest=[-1.,-1.,-1.,-1.,-1.,-1.]
	for i in 215:
		body.pose(i/30.,0.,0.,0.)
		tray.follow(body,1./30.)
		if i<18:continue
		var rig=body.rig
		assert(body.tray_contact)
		for cuff in body.sleeves:
			for m in cuff.materials:
				assert(m.get_shader_parameter("tray_axis").is_equal_approx(tray.basis.x))
				assert(m.get_shader_parameter("tray_origin").is_equal_approx(tray.position))
				assert(m.get_shader_parameter("tray_up").is_equal_approx(tray.basis.y))
		var frame=tray.transform.affine_inverse()
		for j in 2:
			var palm=frame*rig.get_bone_global_pose(body.limbs[j]+3)

			for digit in 6:
				var points=[]
				var radius=.0115 if digit==4 else .009
				if digit==5:
					points=[palm*(Vector3.DOWN*.031),palm*(Vector3.DOWN*.06),palm*(Vector3.DOWN*.076)]
					radius=.019
				else:
					var b=rig.digit_base(j,digit)
					var tip=frame*rig.get_bone_global_pose(b+1)
					points=[frame*rig.get_bone_global_pose(b).origin,tip.origin,tip*(Vector3.DOWN*rig.FINGER_LENGTH[digit]*.48)]
				var d=1.
				for k in 2:
					for t in 9:d=minf(d,gap(points[k].lerp(points[k+1],t/8.))-radius)
				closest[digit]=minf(closest[digit],d)
				farthest[digit]=maxf(farthest[digit],d)

	print("min ",closest," max ",farthest)
	assert(closest.min()>-.0001 and farthest.max()<.003)
	body.activity=""
	body.pose(7.3,0.,0.,0.)
	assert(not body.tray_contact)
	for cuff in body.sleeves:
		for m in cuff.materials:assert(m.get_shader_parameter("tray_axis").is_zero_approx())
	print("PASS both palms and ten digits clear the tray across a full cycle")
	quit()
