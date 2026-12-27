extends RefCounted
## Start from a live entry in the road book. Enter the ordinary country view
## and walk against the flow of traffic on the other side of the wheel ruts.
var game
var d
var crew
var origin:Vector3
var road_angle:float
var min_gap:=INF
var distance:=0.
var altitude:=Vector2(INF,-INF)
var prior:Vector3
var start_crew:Vector3
var worst_surface:=0.
var last_walking:=Vector3.INF
var resting_slip:=0.
var gaze_peak:=0.
var turn_peak:=0.
var rate_peak:=0.
var last_yaw:=0.
var looking:=0
var closest_guide:=INF

func open(atlas,study:String):
	game=atlas
	game.automatic=false
	game.road_button.pressed.emit()
	var skip=OS.get_environment("TRAVELER_SKIP").to_int()
	for route in game.road_atlas.layout.routes:
		if "洛阳" not in [route.a,route.b]:continue
		for party in game.roads.traffic_on(route.a,route.b,game.atmosphere_time+10.):
			if party.kind!=("驴车" if study=="country_donkey" else "马车") or not party.moving:continue
			if skip>0:
				skip-=1
				continue
			game.inspect_party(route,party)
			d=game.country
			crew=d.transport.actors[party.id]
			start_crew=crew.position
			var forward=Vector2(crew.basis.z.x,crew.basis.z.z)
			var spot=Vector2(start_crew.x,start_crew.z)+forward*12.-forward.orthogonal()*2.30
			d.move_target(spot)
			if not d.on_foot:d.toggle_foot()
			if not d.third_person:d.toggle_third_person()
			d.heading=crew.rotation.y
			d.elevation=.125
			road_angle=d.heading
			d.move_camera()
			d.controls.hide()
			origin=d.walker_body.position
			prior=origin
			print("From ",route.a," to ",route.b," passing ",party.id," ",party.driver," ",start_crew," feet ",origin," direction ",forward)
			game.automatic=true
			assert(d.on_foot and d.third_person and not d.sailing and d.transport.followed.is_empty())
			return
	assert(false,"No moving carriage on a route near the capital")

func frame(tick:int):
	if tick==5:Input.action_press("ui_up")
	if tick==123:Input.action_release("ui_up")
	d.heading=road_angle+.112*sin(TAU*smoothstep(21.,122.,tick))
	var body=d.walker_body
	assert(d.camera.current and body.is_visible_in_tree())
	var face=body.awareness
	gaze_peak=maxf(gaze_peak,absf(face.yaw))
	turn_peak=maxf(turn_peak,absf(face.shoulder))
	rate_peak=maxf(rate_peak,absf(face.yaw-last_yaw)*24.)
	if absf(face.yaw)>.27:looking+=1
	last_yaw=face.yaw
	var p=body.position
	closest_guide=minf(closest_guide,p.distance_to(crew.driver.global_position))
	var h=d.walker_surface(p.x,p.z)
	worst_surface=maxf(worst_surface,absf(h-p.y))
	altitude=Vector2(minf(altitude.x,h),maxf(altitude.y,h))
	distance+=p.distance_to(prior)
	prior=p
	min_gap=minf(min_gap,p.distance_to(crew.position))
	if tick>128:
		if last_walking.is_finite():resting_slip=maxf(resting_slip,p.distance_to(last_walking))
		last_walking=p
	if tick==142:
		var stride=body.gait
		print("Road walk ",distance," gap ",min_gap," altitude ",altitude," surface ",worst_surface," stop drift ",resting_slip," traffic ",crew.position.distance_to(start_crew))
		print("Attention frames ",looking," head ",rad_to_deg(gaze_peak)," shoulder ",rad_to_deg(turn_peak)," speed ",rate_peak," end ",last_yaw," guide ",closest_guide)
		print("Supports ",stride.contacts," restarts ",stride.restarts," travel gear ",body.gear.peak)
		assert(distance>7.8 and distance<8.4 and resting_slip<.0001)
		assert(crew.position.distance_to(start_crew)>3. and min_gap>1.32 and min_gap<3.2)
		assert(stride.contacts>30 and stride.restarts<3 and stride.strength==0.)
		assert(worst_surface<.01)
	return tick>=143
