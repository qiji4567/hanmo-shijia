extends SceneTree
const Party=preload("res://atlas/road_party.gd")
const Rig=preload("res://atlas/draft_rig.gd")
class Slope:
	extends Node3D
	var grade:=Vector2(.061,-.055)
	func surface_y(p:Vector2)->float:return 2.1+grade.dot(p)
func _initialize():run.call_deferred()
func run():
	var road:=Slope.new()
	root.add_child(road)
	for kind in ["马车","驴车"]:
		var party:=Party.new()
		road.add_child(party)
		party.build(kind)
		party.pose(0.,false,false)
		var worst:=0.
		for k in 16:
			party.rotation.y=TAU*k/16.
			var p:=Vector2.from_angle(k*.36)*26.
			party.position=Vector3(p.x,road.surface_y(p),p.y)
			party._update_equid(0.,1.)
			var rig:=party.draft
			for i in 4:
				var sole:=rig.to_global(rig.get_bone_global_pose(Rig.LEGS+i*4+3)*Vector3(.074,-.156,0.))
				var y:=road.surface_y(Vector2(sole.x,sole.z))
				worst=maxf(worst,absf(y-sole.y))
		print(kind," largest standing gap ",worst)
		assert(worst<.001)
		road.grade=Vector2(1.,.6)
		party._update_equid(.025,1.)
		for dy in party.draft.hoof_delta:assert(dy>-.075 and dy<.141)
		road.grade=Vector2.ZERO
		party.position=Vector3(123.,2.1,0.)
		party._update_equid(.025,1.)
		for dy in party.draft.hoof_delta:assert(absf(dy)<.001)
		road.grade=Vector2(.061,-.055)
		party.free()
	road.free()
	print("PASS four independent draft soles on rotated cross slopes, limited reach, jumps and donkey tack scale")
	quit()
