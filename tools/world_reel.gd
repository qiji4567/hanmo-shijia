extends SceneTree
## The normal campaign scene with its existing pedestrians and clock.
## Godot --fixed-fps 24 --write-movie /tmp/world.avi --script tools/world_reel.gd
var atlas
var district
var tick:=0
var shot:=0
var cuts=[[3,96]]
var take=OS.get_environment("WORLD_TAKE")

func _initialize():
	call_deferred("start")

func start():
	if take=="life": cuts=[[1,120],[0,84],[3,84]]
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	district=atlas.district
	district.select_view(1)
	district.street()
	district.controls.hide()

func _process(_dt):
	if district==null: return false
	var actor=district.households.street_evening.routines[cuts[shot][0]].row[0]
	var u=float(tick)/cuts[shot][1]
	var offset=Vector3(1.28-1.6*u,0,-2.57-.36*u)
	var pitch=-.248
	match cuts[shot][0]:
		0: offset=Vector3(2.5-.68*u,0,-1.8-.6*u)
		1:
			offset=Vector3(1.03-u,0,-1.75-.59*u)
			pitch=-.22
	district.walker.position=actor.position+actor.basis*offset
	district.heading=actor.rotation.y+atan2(offset.x,offset.z)
	district.elevation=pitch
	district.refresh_camera()
	tick+=1
	if tick>=cuts[shot][1]:
		tick=0
		shot+=1
	return shot==cuts.size()
