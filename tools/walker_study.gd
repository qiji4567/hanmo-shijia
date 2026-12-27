extends RefCounted
## Feed movement through the district's collision-aware walker. Keep the
## playable follow camera, including its walls, pitch and character detail.
var d
var game
var start:Vector3
var travelled:=0.
var last:Vector3
var body_gap:=INF
var camera_gap:=INF
var partner:=""
var stopped:=0.

func open(atlas,_name):
	game=atlas
	d=game.district
	game.automatic=false
	d.heading=PI*.5
	d.start_walk(Vector3(-114.,0.,5.74))
	if not d.third_person:d.toggle_third_person()
	d.set_clean_view(true)
	d.elevation=.16
	d.refresh_camera()
	start=d.walker.position
	last=start
	print("Player ",d.town_name," ",start," camera ",d.camera.global_position)

func move(dt:float,tick:int):
	var walk=tick>=6 and tick<125
	var run=tick>=52 and tick<101
	d.heading=PI*.5-.198*sin(smoothstep(26.,112.,tick)*TAU)
	var direction=Vector3.FORWARD.rotated(Vector3.UP,d.heading)
	d.move_walker(direction if walk else Vector3.ZERO,dt,run)
	d.refresh_camera()

func frame(tick:int):
	var pos=d.walker.position
	assert(d.on_foot and d.third_person and d.camera.current)
	assert(d.walker_body.is_visible_in_tree() and d.walker_body.global_position.distance_to(pos)<.001)
	for i in d.townsfolk.people.size():
		var p=d.townsfolk.people[i][0]
		if not p.is_visible_in_tree():continue
		var gap=pos.distance_to(p.position)
		if gap<body_gap:
			body_gap=gap
			partner=d.townsfolk.states[i].name
		var lens=d.camera.position
		var head=p.position+Vector3.UP*1.47*p.scale.y
		camera_gap=minf(camera_gap,head.distance_to(Geometry3D.get_closest_point_to_segment(head,lens,pos+Vector3.UP*1.29)))
	travelled+=pos.distance_to(last)
	if tick>131:stopped+=pos.distance_to(last)
	last=pos
	if tick==142:
		print("Nearest citizen ",partner," body ",body_gap," lens corridor ",camera_gap)
		print("Walked ",travelled," straight ",pos.distance_to(start)," stop drift ",stopped," end ",pos)
		assert(travelled>9. and stopped<.001)
		if d.walker_body.get("gait")!=null:
			var gait=d.walker_body.gait
			print("Third-person support ",gait.contacts," resets ",gait.restarts," longest reach ",gait.max_reach)
	return tick>=143
