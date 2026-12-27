extends SceneTree
const Party=preload("res://atlas/road_party.gd")
const Roads=preload("res://atlas/country_roads.gd")
const Ground=preload("res://atlas/country_land.gd")
class Surface:
	extends Node3D
	func surface_y(_p:Vector2)->float:return 0.
func _initialize():run.call_deferred()
func run():
	var land:=Ground.new()
	var roads:=Roads.new()
	roads.land=land
	var middle:=Vector2(31.,-.86)
	land.projected_origin=Ground.project(middle)
	var route:={"points":PackedVector2Array([middle-Vector2(.06,0.),middle+Vector2(.06,0.)]),"distances":PackedFloat64Array([0.,3940.])}
	var surface:=Surface.new()
	root.add_child(surface)
	for kind in ["马车","驴车"]:
		var party:=Party.new()
		surface.add_child(party)
		party.build(kind)
		party.rotation.y=PI*.5
		var prior:=Vector3.INF
		var stance:=false
		var worst:=0.
		var sum:=0.
		var count:=0
		for i in 120:
			var metres:float=i/24.
			var p:=roads.route_position(route,.5+metres/3940.)
			party.position=Vector3(p.x,0.,p.y)
			party.pose(metres,true,true,"挽车")
			party._update_equid(1./24.,1.)
			var rig:=party.draft
			var foot:=rig.to_global(rig.get_bone_global_pose(13)*Vector3(.074,-.156,0.))
			var down:=rig.step>.04 and rig.step<.58
			if down and stance:
				worst=maxf(worst,absf(foot.x-prior.x))
				sum+=absf(foot.x-prior.x)
				count+=1
			prior=foot
			stance=down
		print(kind," horizontal slip, mean mm ",1000.*sum/count," worst mm ",1000.*worst)
		assert(count>40 and worst<.002)
		party.free()
	roads.free()
	land.free()
	surface.free()
	print("PASS ground-space road projection, travel-based strides and stance slip on both carts")
	quit()
