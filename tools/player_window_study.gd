extends RefCounted
## Use the same F action and collision-aware approach as a walking player.
var d
var window
var origin:Vector3
var target:=.0
var hold:=0
var miss:=0.
var changes:=0
var last:=Vector2.ZERO
var first:=false
var step_size:=.0
var prior:=Vector3.ZERO

func open(game,view:String):
	d=game.district
	game.automatic=false
	window=d.shop_daylight.shutter
	assert(is_instance_valid(window) and not window.staffed)
	first=view=="window_first"
	d.third_person=not first
	d.start_walk(window.to_global(Vector3(.793,-window.Y+.047,.801)))
	origin=d.walker.position
	prior=origin
	var rear=window.global_basis.z
	d.heading=atan2(rear.x,rear.z)+(.19 if first else -.66)
	d.elevation=-.285 if first else .20
	d.camera.fov=74. if first else 37.
	d.set_clean_view(true)
	d.refresh_camera()
	print(d.town_name," ",d.shutter_option()," player ",origin," shutter ",window.fractions," first ",first)

func move(_dt:float,_tick:int):
	pass

func frame(tick:int):
	step_size=maxf(step_size,prior.distance_to(d.walker.position))
	prior=d.walker.position
	if tick==5:
		var key=InputEventKey.new()
		key.pressed=true
		key.physical_keycode=KEY_F
		last=window.fractions
		d._unhandled_input(key)
		target=d.shutter_action.aim
		print("F action ",d.shutter_action.active," start ",last," target ",target," eye ",d.view_inspection_height)
		assert(d.shutter_action.active)
	if tick>=6:
		if d.shutter_action.held:hold+=1
		if window.fractions!=last:changes+=1
		miss=maxf(miss,d.shutter_action.grip_error)
		last=window.fractions
		if tick%24==0:print("Step ",tick," ",window.to_local(d.walker.position)," ",window.fractions," grip ",miss)
	if tick==142:
		print("Player moved ",origin.distance_to(d.walker.position)," peak step ",step_size," held ",hold," frames ",changes," miss ",miss," active ",d.shutter_action.active)
		assert(step_size<.095 and hold>=27 and changes>20 and miss<.001 and window.fractions==Vector2.ONE*target)
		assert(not d.shutter_action.active and not window.occupied and d.third_person!=first)
	return tick>=143
