extends SceneTree
const Trees=preload("res://atlas/trunk_clearance.gd")
func _initialize():
	var map:=Trees.new()
	var center:=Vector3(-76.8,0.,96.)
	map.add(center,.48)
	for degrees in range(0,360,30):
		var heading:=Vector3.RIGHT.rotated(Vector3.UP,deg_to_rad(degrees))
		var start:=center-heading*5.5
		var goal:=center+heading*5.5
		for i in 100:
			var waypoint:=map.detour(start,goal,.78)
			var step:=map.slide(start,start.move_toward(waypoint,.21),.59)
			assert(step.distance_to(center)>1.05 and step.distance_to(start)<.211)
			start=step
		assert(start.distance_to(goal)<.01)
	print("PASS 12 approaches across grid boundary, no trunk overlap or accelerated steps")
	quit()
