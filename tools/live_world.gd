extends SceneTree
## Real in-game camera, daylight, then the district's own dusk command.
## --fixed-fps 24 --write-movie /tmp/world.avi --script tools/live_world.gd
var atlas
var d
var tick:=0
const LENGTH=492

func _initialize():
	call_deferred("start")

func start():
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.visit(0)
	d=atlas.district
	d.select_view(1)
	d.street()

func clean_view():
	var e=InputEventKey.new()
	e.pressed=true
	e.keycode=KEY_F8
	root.push_input(e)

func aim(point:Vector3,yaw:float,pitch:float):
	d.walker.position=point
	d.heading=yaw
	d.elevation=pitch
	d.refresh_camera()

func track(index:int,offset:Vector3,pitch:float):
	var a=d.households.street_evening.routines[index].row[0]
	aim(a.position+a.basis*offset,a.rotation.y+atan2(offset.x,offset.z),pitch)

func _process(_dt):
	if d==null:return false
	if tick==38:clean_view()
	if tick==43:assert(not d.controls.visible and not paused)
	if tick<92:
		aim(Vector3(-3.82,0.,22.7-.037*tick),-.253,.063)
	elif tick<186:
		var u=(tick-92)/94.
		track(1,Vector3(1.22-.81*u,0.,-1.62-.38*u),-.21)
	elif tick<262:
		var u=(tick-186)/76.
		track(0,Vector3(2.12-.84*u,0.,-1.39-1.05*u),-.257)
	elif tick<340:
		var u=(tick-262)/78.
		track(3,Vector3(.77-1.65*u,0.,-2.33-.56*u),-.24)
	else:
		if tick==340:
			atlas.wait_until_dusk()
			clean_view()
		if tick==383:clean_view()
		if tick==390:assert(not d.controls.visible and d.world_hour>16.)
		if tick<421:
			aim(Vector3(5.36,0.,7.34-.023*(tick-340)),-.89+.004*(tick-340),.076)
		else:
			aim(Vector3(-3.64,0.,20.4-.043*(tick-421)),-.29,.109)
	assert(not paused and d.visible and d.on_foot)
	tick+=1
	return tick==LENGTH
