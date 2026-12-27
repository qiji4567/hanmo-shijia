extends RefCounted
## Follow the registered city actor through the existing resident panel camera.
## The job, costume, path and clock come from the playable atlas.
var d
var resident:int
var actor:Node3D
var record
var study:String
var start:Vector3
var road_yaw:float
var top:float
var bottom:=INF
var closest:=INF
var partner:=-1
var bites:=0
var presses:=0
var up:=0.
var food:=0
var worst:=0.
var close_talk:=false
var linen_talk:=false
var eye_work:=false
var shutter_ask:=false
var held_samples:=0
var words:=0
var returned:=0
var transit:=false
var hours:=0.

func open(game,name:String):
	d=game.district
	study=name
	# A minimized recording shares the desktop with other applications.
	# Drive the camera via this script only, without consuming live input.
	d.set_process_unhandled_input(false)
	d.set_physics_process(false)
	shutter_ask=OS.get_environment("CITIZEN_ANGLE")=="shutter_ask"
	linen_talk=OS.get_environment("CITIZEN_ANGLE")=="linen_talk"
	eye_work=OS.get_environment("CITIZEN_ANGLE")=="eye_work"
	close_talk=OS.get_environment("CITIZEN_ANGLE")=="address" or linen_talk or eye_work
	transit=OS.get_environment("CITIZEN_ANGLE") in ["transit","sole"]
	if OS.has_environment("CITIZEN_PARTNER"):partner=OS.get_environment("CITIZEN_PARTNER").to_int()
	resident=OS.get_environment("RESIDENT_INDEX").to_int()
	assert(resident>=0 and resident<d.townsfolk.people.size())
	actor=d.townsfolk.people[resident][0]
	record=d.townsfolk.assignments[resident]
	game.automatic=false
	if OS.has_environment("CITIZEN_SECONDS"):
		d.elapsed+=OS.get_environment("CITIZEN_SECONDS").to_float()
		d.townsfolk.animate(d.elapsed,d.townsfolk.current_hour)
	if OS.get_environment("CITIZEN_ANGLE") in ["millet","spoon","address"]:
		var meal=preload("res://atlas/resident_meal.gd")
		var speed=1.+.053*sin(record.profile.voice+record.profile.age*.37)
		var first=1.98 if close_talk else .0
		d.elapsed+=fposmod(first-(d.elapsed+record.phase)*speed,meal.PERIOD)/speed
		d.townsfolk.animate(d.elapsed,d.townsfolk.current_hour)
	if OS.get_environment("CITIZEN_ANGLE")=="linen" or linen_talk:
		var speed=1.+.055*sin(record.profile.voice)
		var period=preload("res://atlas/linen_handling.gd").PERIOD
		var mark=1.20 if linen_talk else .14
		d.elapsed+=fposmod(mark-(d.elapsed+record.phase)*speed,period)/speed
		d.townsfolk.animate(d.elapsed,d.townsfolk.current_hour)
	if OS.get_environment("CITIZEN_ANGLE")=="inventory" or eye_work:
		var speed=1.+.055*sin(record.profile.voice)
		var period=preload("res://atlas/guest_inventory.gd").PERIOD
		var first=2.28 if eye_work else .26
		d.elapsed+=fposmod(first-(d.elapsed+record.phase)*speed,period*3.)/speed
		d.townsfolk.animate(d.elapsed,d.townsfolk.current_hour)
	d.observe_resident(resident)
	if OS.get_environment("CITIZEN_ANGLE")=="wipe":d.cycle_resident_focus()
	if transit:
		hours=d.townsfolk.current_hour
		game.automatic=true
		if OS.get_environment("CITIZEN_ANGLE")=="sole":
			d.cycle_resident_focus()
			d.cycle_resident_focus()
		print("Automatic commute at ",hours," rate ",game.observation_clock_rate())
	# A new watch can be kilometres from the previous street camera.
	# Let the same district evaluation release the distance cull first.
	if not actor.visible:
		d.townsfolk.animate(d.elapsed,d.townsfolk.current_hour)
	d.set_clean_view(true)
	start=actor.position
	var status=d.townsfolk.resident_state(resident)
	road_yaw=atan2(status.facing.x,status.facing.y)
	print("Resident ",d.town_name," ",resident," ",status.name," ",status.age," ",status.action," ",start," ",road_yaw)
	assert(actor.visible and d.watched==resident)
	if shutter_ask:
		d.third_person=false
		d.start_walk(start+actor.basis.orthonormalized()*Vector3(1.54,.0,.39))
		for step in 133:
			d.elapsed+=1./24.
			d.townsfolk.animate(d.elapsed,d.townsfolk.current_hour)
		d.set_clean_view(false)
		d.update_activity(.4)
		print("Guest option ",d.shutter_button.text," ",record.shutter.fractions," ",d.walker.position)
		assert(d.shutter_option()=="请关窗" and record.shutter.fractions==Vector2.ONE)
	if close_talk:
		d.third_person=false
		var spot=Vector3(-.824,.0,-1.597) if linen_talk else Vector3(-.99,.0,-1.09)
		if eye_work:spot=Vector3(-.368,.0,-1.51)
		d.start_walk(start+actor.basis.orthonormalized()*spot)
	view(0.)

func view(u:float):
	if shutter_ask:
		var gaze=actor.to_global(Vector3(.0,1.32,-.322))-d.walker.position-Vector3.UP*d.EYE_HEIGHT
		d.heading=atan2(-gaze.x,-gaze.z)
		d.elevation=atan2(gaze.y,Vector2(gaze.x,gaze.z).length())
		d.camera.fov=44.
		d.refresh_camera()
		return
	if close_talk:
		var gaze=Vector3(.0,1.214,-.203) if linen_talk else Vector3(.0,1.36,-.10)
		var diff=actor.to_global(gaze)-d.walker.position-Vector3.UP*d.EYE_HEIGHT
		if eye_work:diff=actor.get_meta("head").global_position-Vector3.UP*.047-d.walker.position-Vector3.UP*d.EYE_HEIGHT
		d.heading=atan2(-diff.x,-diff.z)
		d.elevation=atan2(diff.y,Vector2(diff.x,diff.z).length())
		d.camera.fov=40. if linen_talk else 37.
		if eye_work:d.camera.fov=34.-16.*smoothstep(.04,.34,u)*(1.-smoothstep(.60,.92,u))
		d.refresh_camera()
		return
	d.radius=3.61-.18*u
	d.heading=road_yaw+1.40-.97*u
	d.elevation=.12+.027*u
	if transit:
		d.radius=4.04-.31*sin(u*PI)
		d.heading=road_yaw+1.16+.77*u
		d.elevation=.075
		d.target=actor.position+Vector3.UP*.88
		if OS.get_environment("CITIZEN_ANGLE")=="sole":
			assert(d.watch_focus==2)
			d.target=d.resident_focus_point(d.townsfolk.resident_state(resident))
			d.elevation=.068+.054*sin(u*PI)
			d.radius=1.77-.48*sin(u*PI)
			d.heading=road_yaw+1.91-.76*u
	if OS.get_environment("CITIZEN_ANGLE")=="broadside":
		d.radius=3.81
		d.heading=road_yaw+1.75-.66*u
		d.elevation=.085
		d.target=actor.position+Vector3.UP*.89
	if OS.get_environment("CITIZEN_ANGLE")=="wipe":
		var zoom=smoothstep(.19,.57,u)*(1.-smoothstep(.80,1.,u))
		d.radius=2.63-1.36*zoom
		d.heading=road_yaw-1.35+.92*u
		d.elevation=.265+.24*zoom
		var aim=d.resident_focus_point(d.townsfolk.resident_state(resident))
		d.target=actor.to_global(Vector3(.0,.71,-.32)).lerp(aim,zoom)
		if OS.get_environment("STUDY_PADS")=="1":
			var close_view=smoothstep(.03,.36,u)*(1.-smoothstep(.78,.99,u))
			d.radius=2.09-1.18*close_view
			d.elevation=.22+.52*close_view
			d.heading=road_yaw-1.10+.82*u
			d.target=actor.to_global(Vector3(.0,.78,-.34).lerp(Vector3(.087,.626,-.648),close_view))
	if OS.get_environment("CITIZEN_ANGLE")=="sweep":
		var zoom=smoothstep(.12,.52,u)*(1.-smoothstep(.64,.97,u))
		d.radius=3.34-1.32*zoom
		d.heading=road_yaw-.83+1.72*u
		d.elevation=.14+.21*zoom
		d.target=actor.to_global(Vector3(-.056,.81-.24*zoom,-.24-.19*zoom))
	if OS.get_environment("CITIZEN_ANGLE")=="husks":
		var pull=smoothstep(.54,1.,u)
		d.radius=1.87-.31*sin(u*PI)+1.43*pull
		d.heading=road_yaw+.63-.98*u
		d.elevation=.51-.25*u
		d.target=actor.to_global(Vector3(-.16,.229,-.45).lerp(Vector3(-.05,.80,-.26),pull))
	if OS.get_environment("CITIZEN_ANGLE")=="shutter":
		d.radius=2.27-.26*sin(u*PI)
		d.heading=road_yaw-2.06-.63*u
		d.elevation=.096+.11*sin(u*PI)
		d.target=actor.to_global(Vector3(.0,1.303,-.353))
	if OS.get_environment("CITIZEN_ANGLE")=="linen":
		var raise=smoothstep(.061,.31,u)*(1.-smoothstep(.55,.81,u))
		d.radius=2.58-.68*sin(u*PI)
		d.heading=road_yaw-1.27+.99*u
		d.elevation=.25-.16*raise+.13*u
		d.target=actor.to_global(Vector3(.0,.78+.327*raise,-.43))
	if OS.get_environment("CITIZEN_ANGLE")=="inventory":
		var task=record.inventory
		var zoom=smoothstep(.10,.44,u)*(1.-smoothstep(.64,.97,u))
		d.radius=2.48-.94*zoom
		d.heading=road_yaw-1.13+.93*u
		d.elevation=.27+.043*zoom+.17*u
		var target=Vector3(.0,.744,-.47)
		if task.current!=-1:target=target.lerp(task.eye+Vector3(.0,.216,.077),.83)
		d.target=actor.to_global(target)
	if OS.get_environment("CITIZEN_ANGLE")=="crossing":
		d.radius=5.45-1.13*u
		d.heading=road_yaw+1.09+.89*u
		d.elevation=.36-.22*u
		d.target=actor.position+Vector3.UP*.94
		if d.townsfolk.local_people.has(partner):
			var other=d.townsfolk.local_people[partner].figure[0]
			closest=minf(closest,actor.position.distance_to(other.position))
			d.target+=(other.position-actor.position).limit_length(1.8)*.5
	if OS.get_environment("CITIZEN_ANGLE")=="layers":
		d.radius=3.38-.95*sin(u*PI)
		d.heading=road_yaw+.41+.81*u
		d.elevation=.15
		d.target=actor.position+Vector3.UP*(.89-.22*sin(u*PI))
	if OS.get_environment("CITIZEN_ANGLE") in ["collar","seams"]:
		d.radius=1.81-.42*sin(u*PI)
		d.heading=road_yaw+1.56-1.31*u
		d.elevation=.073
		d.target=actor.get_meta("head").global_position-Vector3.UP*.103
		if OS.get_environment("CITIZEN_ANGLE")=="seams":
			d.heading+=1.39*smoothstep(.47,.94,u)
			d.target.y-=.127*smoothstep(.17,.76,u)
			d.radius+=.38*smoothstep(.2,.85,u)
	if OS.get_environment("CITIZEN_ANGLE") in ["millet","spoon"]:
		d.radius=1.98-.45*sin(PI*u)
		d.heading=road_yaw+.98-.78*u
		if OS.get_environment("CITIZEN_ANGLE")=="spoon":
			d.heading=road_yaw+1.18-.72*u
			d.radius=1.58-.30*sin(PI*u)
		d.elevation=.11+.12*sin(PI*u)
		d.target=actor.to_global(Vector3(0.,1.29,-.13))
		if OS.get_environment("CITIZEN_ANGLE")=="spoon":d.target.y+=.090*actor.scale.y
	if OS.get_environment("CITIZEN_ANGLE")=="hair":
		d.heading=road_yaw+3.39-3.48*u
		d.target=actor.get_meta("head").global_position+Vector3.UP*(.048-.108*u)
		d.elevation=.38-.286*u
		d.radius=1.37+.27*u
		d.camera.fov=19.+7.*u
		d.refresh_camera()
		return
	d.camera.fov=36.
	d.refresh_camera()

func frame(tick:int):
	view(smoothstep(.06,.98,tick/144.))
	var mark=d.townsfolk.resident_state(resident)
	var drift=actor.position.distance_to(mark.position)
	var focused:bool=d.on_foot if close_talk or shutter_ask else d.watched==resident
	if not (d.camera.current and focused and actor.is_visible_in_tree()):
		push_error("Lost capture at frame %d, camera %s, on foot %s, watched %s, actor %s"%[tick,d.camera.current,d.on_foot,d.watched,actor.is_visible_in_tree()])
		return true
	if shutter_ask:
		if tick==15:
			var key=InputEventKey.new()
			key.pressed=true
			key.physical_keycode=KEY_F
			d._unhandled_input(key)
			print("F ",d.dialogue," ",record.shutter.target)
			assert("这就关" in d.dialogue and mark.name in d.dialogue)
		if tick==50:d.set_clean_view(true)
		if actor.has_meta("reply_motion") and actor.get_meta("reply_motion").opening>.09:words+=1
		var job=actor.get_meta("housekeeping")
		if job.window.held:held_samples+=1
		worst=maxf(worst,job.miss)
		if tick==142:
			print("After request ",record.shutter.fractions," speaking ",words," held ",held_samples," drift ",worst)
			assert(record.shutter.fractions==Vector2.ZERO and words>9 and held_samples>31 and worst<.001)
	if close_talk:
		if tick==14:
			d.speak_to_neighbor()
			print("Player ",d.walker.position," in-person dialogue ",d.dialogue)
			assert(d.nearby_resident==resident and mark.name in d.dialogue)
		if actor.has_meta("reply_motion") and actor.get_meta("reply_motion").opening>.09:words+=1
		if tick>129 and not actor.has_meta("reply_motion"):returned+=1
		if linen_talk and actor.has_meta("housekeeping"):
			var chore=actor.get_meta("housekeeping")
			if chore.folding.held:held_samples+=1
			worst=maxf(worst,chore.miss)
		if eye_work and actor.has_meta("housekeeping"):
			var work=actor.get_meta("housekeeping")
			if work.counting.held:held_samples+=1
			worst=maxf(worst,work.miss)
		if tick==142:
			print("Speech frames ",words," released ",returned)
			assert(words>25 and returned>6)
			if linen_talk or eye_work:
				print("Speaking at work, held ",held_samples," worst drift ",worst)
				assert(held_samples>112 and worst<.0015)
			else:assert(bites>3)
	assert(mark.name==record.profile.name and drift<.005)
	if OS.get_environment("CITIZEN_ANGLE")=="shutter" and tick>2:
		var job=actor.get_meta("housekeeping")
		assert(job.active and job.airing and mark.action=="开窗通风")
		if tick==8:
			print("Window work lead ",job.window.leading," tempo ",job.window.tempo," delay ",job.window.delay)
		if job.window.held:held_samples+=1
		if record.shutter.fractions.x>.01 and record.shutter.fractions.x<.99:presses+=1
		worst=maxf(worst,job.miss)
		if tick==142:
			print("Sashes ",record.shutter.fractions," held ",held_samples," sliding ",presses," grip ",worst)
			assert(held_samples>37 and presses>20 and worst<.001 and record.shutter.fractions==Vector2.ONE)
	if OS.get_environment("CITIZEN_ANGLE")=="linen" and tick>2:
		var job=actor.get_meta("housekeeping")
		var linen=job.folding.linen
		assert(job.active and linen.is_visible_in_tree() and mark.action=="收换布巾")
		worst=maxf(worst,job.miss)
		if job.folding.held and linen.contact==0:presses+=1
		if not job.folding.held and linen.contact>25:returned+=1
		up=maxf(up,linen.sag)
		if tick==142:
			print("Linen lift ",presses," rest ",returned," sag ",up," grip ",worst)
			assert(presses>21 and returned>6 and up>.048 and worst<.0015)
	if OS.get_environment("CITIZEN_ANGLE")=="inventory" and tick>2:
		var task=record.inventory
		var job=actor.get_meta("housekeeping")
		assert(task.current>=0 and job.active and mark.action=="清点用具")
		worst=maxf(worst,job.miss)
		var above=task.cups[1].global_position.y-record.table_y
		if task.held:held_samples+=1
		up=maxf(up,above)
		if up>.36 and absf(above)<.0002 and not task.held:returned+=1
		if tick==142:
			print("Hall inventory ",task.cups.size()," held ",held_samples," peak height ",up," returned ",returned," wrist ",worst)
			assert(task.cups.size()==3 and up>.36 and returned>4 and worst<.0015 and held_samples>55)
	if OS.get_environment("CITIZEN_ANGLE")=="wipe" and tick>2:
		var job=actor.get_meta("housekeeping")
		assert(job.active and job.cloth.is_visible_in_tree() and mark.action=="擦拭几案")
		worst=maxf(worst,job.miss)
		if tick==142:
			print("Linen stationary contact peak ",worst," gap to top ",job.cloth.global_position.y-record.table_y)
			assert(job.finish!=null and worst<.0015)
	if OS.get_environment("CITIZEN_ANGLE") in ["sweep","husks"] and tick>2:
		var job=actor.get_meta("housekeeping")
		assert(job.active and job.broom.is_visible_in_tree() and mark.action=="洒扫门厅")
		worst=maxf(worst,job.miss)
		up=maxf(up,job.broom.tip.y)
		if job.broom.pressure>.99:presses+=1
		if tick==142:
			print("While sweeping: grip drift ",worst," lift ",up," pressure frames ",presses)
			assert(worst<.0015 and up>.04 and presses>43)
			if OS.get_environment("CITIZEN_ANGLE")=="husks":
				var debris=job.broom.litter
				print("Reached leaves ",debris.total," of ",debris.COUNT," total displacement ",debris.sweep_distance)
				assert(debris.total>8 and debris.peak>.21)
	top=maxf(top,actor.position.y)
	bottom=minf(bottom,actor.position.y)
	if OS.get_environment("CITIZEN_ANGLE") in ["millet","spoon","address"] and tick>2:
		var dining=actor.get_meta("meal_motion")
		assert(dining.near and dining.spoon.is_visible_in_tree() and dining.bowl.is_visible_in_tree())
		if dining.bite>.999:
			bites+=1
			worst=maxf(worst,dining.spoon.to_global(dining.EDGE).distance_to(actor.to_global(dining.lip)))
		if dining.grains.is_visible_in_tree():food+=1
		up=maxf(up,dining.jaw)
	if tick==142:
		if bites:print("Bites ",bites," spoon gap ",worst," food ",food," jaw ",up)
		if actor.has_meta("stride_driver"):
			var gait=actor.get_meta("stride_driver")
			print("Foot support ",gait.contacts," resets ",gait.restarts," extension ",gait.max_reach)
		if partner>=0:
			var encounter=d.townsfolk.resident_state(partner)
			print("Met ",encounter.name," ",encounter.status," ",encounter.action," separation ",closest," hour ",d.townsfolk.current_hour)
			assert(closest<2. and closest>.87)
		if transit:
			var distance=actor.position.distance_to(start)
			var rate=(d.townsfolk.current_hour-hours)*24./tick
			print("Automatic hour rate ",rate," commute distance ",distance," speed ",distance*24./tick)
			assert(distance>3.7 and distance<8.8 and rate>0. and actor.get_meta("stride_driver").contacts>40)
		print("Activity ",mark.action," path ",actor.position.distance_to(start)," height ",bottom," .. ",top)
	return tick>=143
