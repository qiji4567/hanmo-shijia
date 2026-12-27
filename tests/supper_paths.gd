extends SceneTree
func _initialize():call_deferred("run")
func run():
	var atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.advance_time(7.45)
	atlas.visit(0)
	var d=atlas.district
	d.select_view(1)
	d.street()
	var f=d.households
	var s=f.street_evening
	var paths=preload("res://atlas/porch_paths.gd").new()
	var elder=s.routines[41]
	var farmer=s.routines[28]
	var dest:Vector3=farmer.seat
	dest.y=0.
	var best:=INF
	var max_speed:=0.
	var prev:Vector3=farmer.position
	for frame in 160:
		s.present(frame/24.,17.46,f.on_shift,d.land,null,f.duty_lantern)
		if frame>0:max_speed=maxf(max_speed,prev.distance_to(farmer.position)*24.)
		prev=farmer.position
		var p=elder.stand.to_local(farmer.row[0].global_position)
		var edge=Vector2(maxf(absf(p.x)-.216,0.),maxf(absf(p.z)-.151,0.)).length()
		best=minf(best,edge)
	assert(farmer.stage=="porch" and farmer.position.distance_to(dest)<.01)
	assert(elder.stand.visible and best>.56 and max_speed<1.48)
	# The expanded street grid can already route around the stand. Also
	# approach the same seat directly across the occupied spot to force a detour.
	var obstacle:Vector3=elder.stand.position
	obstacle.y=0.
	var start:=dest+dest.direction_to(obstacle)*2.8
	var incoming:={"row":farmer.row,"position":start,"seat":dest,"leg":0,
		"points":PackedVector3Array([dest]),"stage":"homeward"}
	s._clear_supper(incoming)
	assert(incoming.get("avoided_stand","")==elder.row[0].name)
	assert(incoming.points[-1].distance_to(dest)<.01)
	for point in incoming.points:
		assert(Geometry3D.get_closest_point_to_segment(obstacle,start,point).distance_to(obstacle)>=.785)
		assert(s.routes.clear_walk(start,point))
		start=point
	print("Minimum distance ",best," max speed ",max_speed)
	# A meal cannot pull someone through the house. Test an open approach
	# and the same segment separated by a rotated, expanded wall.
	var a=Vector3(0.,0.,-1.9)
	var b=Vector3(0.,0.,1.2)
	assert(not paths.around_stand(a,b,Vector3.ZERO).is_empty())
	var wall=Transform3D(Basis(Vector3.UP,.18),Vector3.ZERO)
	paths._buildings.append([Rect2(-3,-.5,6,1),wall.affine_inverse(),Vector2(3.,.5)])
	assert(not paths.clear_walk(a,b))
	assert(paths.around_stand(a,b,Vector3.ZERO).is_empty())
	print("PASS supper detour reaches original seat at walking speed, blocked detours rejected")
	quit()
