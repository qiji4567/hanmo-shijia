extends SceneTree
## WORLD_STUDY=step|cloth|vendor|grip|turn|greet|pass|hem|road|shoulder|sift|portrait|hoe|return_home|ridge|edge|cuff|ledger|meal|lunch|chew|rim|porch|rise|swap|haft|basket|pickup|turn_field|detour|awning|produce|reap|lift_sickle|hook|village_cut|row_turn|cutting|sheaf|customer|portrait_trade|sample_grip|trail|bundle|market_entry|tray_grip|wrist|lining|thread|porch_watch|jade|tail|plaque|approach|moving_cart|gate_cart|porter|panniers|paved_porter|citizen|walker|country_walk|country_donkey|unload|seat|dish|chat|crossroads|yield_lane|lids|smile|lin_nod|driver|donkey|axle|ruts|deck|long_lens|tiles. Run the actual atlas district at 24 fps.
var atlas
var d
var traveler
var start:=Vector3.ZERO
var incline:=0.
var tick:=0
var turn_frames:=0
var contacts:=0
var together:=0
var clearance:=INF
var peak_height:=0.
var stock:=0
var porter_study
var study:=OS.get_environment("WORLD_STUDY")

func _initialize():
	call_deferred("open")

func open():
	# Silent captures have no audio track. In this process only, leave
	# the ambient loops stopped so the movie writer can finish cleanly.
	preload("res://atlas/ground_weather.gd").sound_enabled=false
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	if study in ["country_walk","country_donkey"]:
		porter_study=preload("res://tools/country_study.gd").new()
		porter_study.open(atlas,study)
		d=atlas.country
		return
	if study in ["road","trail","bundle","driver","donkey","axle","ruts","deck","long_lens"]:
		atlas.automatic=false
		atlas.set_process(false)
		atlas.road_button.pressed.emit()
		var skip=OS.get_environment("TRAVELER_SKIP").to_int()
		for route in atlas.road_atlas.layout.routes:
			if "洛阳" not in [route.a,route.b]:continue
			for crew in atlas.roads.traffic_on(route.a,route.b,atlas.atmosphere_time+10.):
				var kind="马车" if study in ["driver","long_lens","axle","ruts","deck"] else "驴车" if study=="donkey" else "行人"
				if crew.kind!=kind or not crew.moving:continue
				if skip>0:
					skip-=1
					continue
				atlas.inspect_party(route,crew)
				d=atlas.country
				traveler=d.transport.actors[crew.id]
				d.controls.hide()
				atlas.automatic=true
				start=traveler.global_position
				print("tracking ",route.a," to ",route.b," ",crew.id," ",start)
				return
		assert(false,"No traveler found")
		return
	if study=="citizen" and OS.has_environment("CITIZEN_ADVANCE"):
		atlas.automatic=false
		atlas.advance_time(OS.get_environment("CITIZEN_ADVANCE").to_float())
	if study=="moving_cart":atlas.advance_time(.48)
	if study in ["porch","detour"]:
		atlas.automatic=false
		atlas.advance_time(7.45)
	if study in ["meal","thread","porch_watch","jade","tail","plaque","approach"]:
		atlas.automatic=false
		atlas.advance_time(7.)
		atlas.village_world.setup(190,17)
	if study in ["lunch","chew","rim","rise","swap","haft","basket","pickup","turn_field","lift_sickle"]:
		atlas.automatic=false
		atlas.advance_time(2.9)
	if study in ["reap","hook","lift_sickle"]:
		atlas.automatic=false
		# Set the in-memory crop to maturity, leaving the production
		# scheduler, worker assignment, terrain and camera intact.
		for field in atlas.farms.ledgers["桑田乡"].plots:
			field.stage="ripe"
			field.ripe=120
	if study in ["village_cut","row_turn","cutting","sheaf"]:
		atlas.automatic=false
		stock=preload("res://tests/village_reap.gd").autumn(atlas.village_world)
	atlas.visit(OS.get_environment("CITY_INDEX").to_int() if study in ["citizen","walker"] else 25 if study in ["reap","hook"] else 29 if study in ["awning","produce"] else 25 if study in ["lunch","chew","rim","rise","swap","haft","basket","pickup","turn_field","lift_sickle"] else 24 if study in ["meal","thread","porch_watch","jade","tail","plaque","approach","sift","portrait","lids","smile","lin_nod","tray_grip","wrist","lining","market_entry","return_home","ridge","edge","village_cut","row_turn","cutting","sheaf"] else 0)
	d=atlas.district
	d.select_view(1)
	if study=="tiles":d.select_view(0)
	else:d.street()
	d.set_clean_view(true)
	if study=="walker" and OS.get_environment("WALKER_VIEW").begins_with("ward"):
		porter_study=preload("res://tools/ward_study.gd").new()
		porter_study.open(atlas,OS.get_environment("WALKER_VIEW"))
		return
	if study=="walker" and OS.get_environment("WALKER_VIEW") in ["window_first","window_third"]:
		porter_study=preload("res://tools/player_window_study.gd").new()
		porter_study.open(atlas,OS.get_environment("WALKER_VIEW"))
		return
	if study=="walker":
		porter_study=preload("res://tools/walker_study.gd").new()
		porter_study.open(atlas,study)
		return
	if study=="citizen":
		porter_study=preload("res://tools/citizen_study.gd").new()
		porter_study.open(atlas,study)
		return
	if study in ["unload","seat","dish","chat"]:
		porter_study=preload("res://tools/porter_study.gd").new()
		porter_study.open(atlas,study)
		return
	if study=="moving_cart":
		traveler=d.traffic.parties["road-2-67"]
		assert(traveler.walking and atlas.automatic)
		d.start_walk(traveler.position+Vector3.BACK*4.38)
		start=d.walker.position
		d.heading=0.
		d.refresh_camera()
		print("Outward ",traveler.get_meta("who")," from ",traveler.position," past ",start)
	if study=="gate_cart":
		atlas.automatic=false
		for crew in d.traffic.parties.values():
			if crew.neck and crew.position.z<50. and (traveler==null or crew.position.z<traveler.position.z):traveler=crew
		assert(traveler!=null)
		start=traveler.position
		d.start_walk(start+traveler.basis*Vector3(-3.38,0.,-1.92))
		d.heading=traveler.rotation.y-PI*.5
		d.elevation=-.41
		d.refresh_camera()
		print("Gate ",traveler.get_meta("who")," at ",start)
	if study in ["porter","panniers","paved_porter"]:
		traveler=d.households.street_evening.routines[0]
		traveler.duty_time=47.85 if study=="panniers" else 31.
		if study=="paved_porter":
			atlas.automatic=false
			traveler.duty_time=45.0
		d.start_walk(Vector3(-.24,0.,17.93))
		d.heading=-1.76
		d.refresh_camera()
		for k in 16:
			d.elapsed+=1./24.
			d.households.animate(d.elapsed,10.)
	if study=="crossroads":
		var rows=d.households.street_evening.routines
		var east=rows[10]
		var south=rows[8]
		assert(east.row[5]=="行商" and south.row[5]=="乡人")
		start=Vector3(south.row[1].x,0.,east.row[1].z)
		d.start_walk(start+Vector3(-3.15,0.,3.68))
		for route in [east,south]:
			route.erase("met")
			route.duty_time=start.distance_to(route.row[1])/(.81 if route==east else .92)-3.
		print("Crossing at ",start)
	if study=="yield_lane":
		traveler=d.households.street_evening.routines[3]
		d.start_walk(Vector3(15.98,0.,4.5))
		start=d.walker.position
	if study=="row_turn":
		d.elapsed=46.13
		d.households.village_street.last_time=-1.
		d.households.animate(d.elapsed)
		start=d.households.residents.he_zhao.position
	if study in ["reap","hook"]:
		var f=d.households
		for worker in f.street_evening.routines:
			if worker.has("worker_id") and worker.stage=="duty":
				traveler=worker
				break
		assert(traveler!=null and traveler.field_state.stage=="ripe")
		d.walker.position=traveler.row[0].position+Vector3(1.8,0.,1.3)
		d.refresh_camera()
		for j in 12:
			d.elapsed+=.05
			f.animate(d.elapsed,d.local_hour)
		start=traveler.position
	if study in ["swap","haft","basket"]:
		var f=d.households
		for r in f.street_evening.routines:
			if r.eating and r.has("worker_id") and atlas.farms.worker_plot(d.town_name,r.worker_id,13.15)!=r.assigned_plot:
				traveler=r
				break
		assert(traveler!=null)
		var worker=traveler.row[0]
		stock=traveler.assigned_plot
		start=traveler.position
		d.walker.position=worker.position+Vector3(-2.,0.,-1.)
		d.refresh_camera()
		for i in 10:
			d.elapsed+=.1
			f.animate(d.elapsed,d.local_hour)
		atlas.advance_time(.25)
		d.farmsteads.refresh(d,atlas.atmosphere_time+10.,atlas.season)
		for i in 65:
			d.elapsed+=.1
			f.animate(d.elapsed,13.175)
			if traveler.position.distance_to(start)>.34:break
		print("Assigned ",traveler.worker_id," from ",stock," to ",traveler.assigned_plot," at ",traveler.position," origin ",start)
	if study=="detour":
		var rows=d.households.street_evening.routines
		traveler=rows[28]
		var stand=rows[41].stand
		assert(traveler.row[5]=="农人" and rows[41].eating)
		d.walker.position=stand.position+stand.basis.z*2.8
		d.refresh_camera()
	if study=="porch":
		var skip=OS.get_environment("PORCH_SKIP").to_int()
		for r in d.households.street_evening.routines:
			if r.has("stand") and r.eating:
				if skip>0:
					skip-=1
					continue
				traveler=r
				break
		assert(traveler!=null)
		var stand=traveler.stand
		d.walker.position=stand.position+stand.basis.z*1.3
		d.refresh_camera()
		for i in 96:
			if traveler.porch_time>=6.38:break
			d.elapsed+=.1
			d.households.animate(d.elapsed,d.local_hour)
		print("Meal on porch ",traveler.row[0].name," ",traveler.porch_time," ",d.local_hour)
	if study in ["thread","porch_watch","jade","tail","plaque","approach"]:
		var world=atlas.village_world
		stock=world.state.households.he.cloth
		var result=world.act("lin_xiu","daily_work")
		assert(result=="" and world.state.households.he.cloth==stock+1)
		var f=d.households
		f.animate(d.elapsed,17.)
		traveler=f.residents.lin_xiu
		d.walker.position=traveler.position+traveler.basis*Vector3(0,0,-1.95)
		d.refresh_camera()
		for k in 24:
			d.elapsed+=1./24.
			f.animate(d.elapsed,17.)
		if study=="approach":
			d.start_walk(traveler.position+traveler.basis.orthonormalized()*Vector3(.0,0.,-2.98))
			start=d.walker.position
		print("Weaver ",traveler.position," action ",traveler.near_body.activity)
	if study=="meal":
		var world=atlas.village_world
		stock=world.state.households.lin.grain
		var result=world.act("lin_po","daily_eat")
		assert(result=="")
		var f=d.households
		for i in 350:
			d.elapsed+=.1
			f.animate(d.elapsed,17.)
			var pos=f.residents.lin_po.position
			start=f.village_street.journeys.lin_po.point
			if Vector2(pos.x-start.x,pos.z-start.z).length()<1.32:break
		print("Supper ",f.residents.lin_po.position," goal ",start," doorway ",f.public_sites.tavern)

func _physics_process(dt):
	if study=="walker" and porter_study!=null:porter_study.move(dt,tick)
	if study=="gate_cart" and traveler!=null:
		var dir=traveler.basis.x if tick<52 else traveler.basis.z if tick<91 else -traveler.basis.x
		d.move_walker(dir,dt,false)
		d.refresh_camera()
	if study=="approach" and d!=null and traveler!=null:
		var basis=traveler.basis.orthonormalized()
		var dir=basis.z if tick<56 else basis.x if tick<79 else -basis.z if tick<112 else -basis.x
		d.move_walker(dir,dt,false)
		d.refresh_camera()
	return false

func _process(_dt):
	if d==null:return false
	if porter_study!=null:
		var finished=porter_study.frame(tick)
		tick+=1
		return finished
	if study=="moving_cart":
		var dir=d.walker.position-traveler.position
		var u=smoothstep(54.,119.,tick)
		var focus=traveler.position+traveler.basis*Vector3(0.,1.44-.58*u,.54-2.48*u)
		var off=d.walker.position+Vector3.UP*1.68-focus
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=74.
		d.refresh_camera()
		var obstacles=preload("res://atlas/pedestrian_space.gd").traffic_space(start,Vector3.ZERO,{"cart":traveler})
		for item in obstacles:
			clearance=minf(clearance,Vector2(item.x,item.y).length()-item.z)
		incline=maxf(incline,absf(dir.x))
		if tick==141:
			print("Stationary walker margin ",clearance," detour ",incline," end ",traveler.position)
			assert(d.walker.position==start and clearance>.036 and clearance<.8 and incline>1.1 and dir.z< -3.3)
		tick+=1
		return tick>=144
	if study=="gate_cart":
		var local=traveler.to_local(d.walker.position)
		clearance=minf(clearance,absf(local.x))
		if tick==48:print("Axle stop ",local)
		d.heading=traveler.rotation.y-PI*.5
		d.elevation=lerpf(-.494,-.12,smoothstep(43.,97.,tick))
		d.camera.fov=68.
		d.refresh_camera()
		if tick==141:
			print("Cart side ",clearance," end ",local)
			assert(clearance>.55 and clearance<1.1 and local.x< -2. and traveler.position==start)
		tick+=1
		return tick>=144
	if study in ["porter","panniers","paved_porter"]:
		var model=traveler.visual.model
		var hand=model.rig.get_bone_global_pose(model.limbs[1]+3)
		var grip=model.global_transform*(hand*model.POLE_CENTER)
		var pole=traveler.load_prop.to_local(grip)-model.POLE_REST
		var u=smoothstep(.07,.93,tick/144.)
		var aim=grip+model.global_basis*Vector3(0.,-.04-.076*u,-.17*u)
		var off=model.global_basis*Vector3(.87+1.47*u,.13-.05*u,.55-.96*u)
		if study=="panniers":
			aim=model.global_position+Vector3.UP*1.04
			off=model.global_basis*Vector3(2.15+.67*u,.15,1.92-2.66*u)
			assert(traveler.baskets.is_visible_in_tree())
		if study=="paved_porter":
			var person=traveler.row[0]
			var ground=d.land.street_height_at(person.position.x,person.position.z)
			var extra=person.position.y-d.land.height_at(person.position.x,person.position.z)
			clearance=minf(clearance,extra)
			assert(absf(ground-person.position.y)<.0003)
			aim=model.global_position+Vector3.UP*(.88-.41*sin(PI*u))
			off=model.global_basis*Vector3(2.55-.67*sin(PI*u),0.,-.37-1.06*u)
			off.y=d.walk_height(aim.x+off.x,aim.z+off.z)+d.EYE_HEIGHT-aim.y
			if tick==141:print("Household paving lift ",clearance," latest surface ",ground)
		d.walker.position=aim+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=33. if study=="porter" else 46.
		if study=="paved_porter":d.camera.fov=40.-13.*sin(PI*u)
		d.refresh_camera()
		if tick>1:
			peak_height=maxf(peak_height,Vector2(pole.x,pole.y).length())
			if model.activity=="carry" and absf(pole.z)<.38:contacts+=1
		if tick==141:
			print("Shoulder pole frames ",contacts," worst grip offset ",peak_height)
			assert(contacts>137 and peak_height<.004)
		tick+=1
		return tick>=144
	if study=="crossroads":
		var rows=d.households.street_evening.routines
		var east=rows[10]
		var south=rows[8]
		var other=rows[17].row[0]
		var midpoint=east.row[0].position.lerp(south.row[0].position,.5)
		if tick>1:
			for pair in [[east.row[0],south.row[0]],[east.row[0],other],[south.row[0],other]]:
				clearance=minf(clearance,pair[0].position.distance_to(pair[1].position))
			incline=maxf(incline,absf(east.row[0].position.z-start.z))
			if east.salute=="greet" and south.salute=="nod":together+=1
		var aim=start.lerp(midpoint,.65) if tick>0 else start
		var off=d.walker.position-aim
		d.heading=atan2(off.x,off.z)
		d.elevation=-.159
		d.camera.fov=41.
		d.refresh_camera()
		if tick==142:
			print("Crossing minimum ",clearance," detour ",incline," paired ",together," back ",east.row[0].position," ",south.row[0].position)
			assert(clearance>.83 and incline>.44 and together>28 and absf(east.row[0].position.z-start.z)<.3*incline)
		tick+=1
		return tick>=144
	if study=="plaque":
		var board=d.get_node("RoomPlaque_entertainment")
		var u=smoothstep(.0,.98,tick/144.)
		var aim=board.position-Vector3.UP*(.04+.93*u)
		var off=Vector3(-.94+2.13*u,1.68-aim.y,2.21+3.87*u)
		d.walker.position=aim+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=36.+6.*u
		d.refresh_camera()
		if tick==141:
			print("Room ",board.text," at ",board.position)
			assert(d.camera.current and d.on_foot and board.is_visible_in_tree())
		tick+=1
		return tick>=144
	if study=="yield_lane":
		var actor=traveler.row[0]
		var dir=d.walker.position-actor.position
		var gap=Vector2(dir.x,dir.z).length()
		clearance=minf(clearance,gap)
		incline=maxf(incline,absf(actor.position.z-4.5))
		if traveler.salute=="nod":contacts+=1
		d.heading=atan2(dir.x,dir.z)
		d.elevation=-atan2(.46,gap)
		d.camera.fov=61.
		d.refresh_camera()
		if tick==141:
			print("Footprint ",start," minimum ",clearance," detour ",incline," nod ",contacts," ended ",actor.position)
			assert(d.walker.position==start and clearance>.78 and incline>.8 and contacts>14 and absf(actor.position.z-4.5)<.19)
		tick+=1
		return tick>=144
	if study=="approach":
		var distance=d.walker.position.distance_to(traveler.position)
		clearance=minf(clearance,distance)
		var off=d.walker.position+Vector3.UP*1.68-traveler.position-Vector3.UP*1.225
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.refresh_camera()
		if tick==55:print("Arrived ",distance," after ",d.walker.position.distance_to(start))
		if tick==141:
			print("Minimum clearance ",clearance," final ",distance)
			assert(d.on_foot and d.camera.current and clearance>.53 and clearance<.77 and distance>1.56)
		tick+=1
		return tick>=144
	if study in ["thread","porch_watch","jade","tail"]:
		var pan=smoothstep(.03,.95,tick/144.)
		var aim=traveler.global_position+Vector3.UP*1.22+traveler.global_basis.orthonormalized()*Vector3(.015,0.,-.267)
		var off=traveler.global_basis.orthonormalized()*Vector3(.46-.98*pan,.32,-1.52+.25*pan)
		if study=="tail":
			var phi=.91+1.257*pan
			aim=traveler.global_position+Vector3.UP*1.398
			off=traveler.global_basis.orthonormalized()*Vector3(sin(phi)*1.04,.21,-cos(phi)*1.04)
			var tail=traveler.near_body.hair_tail
			if tail!=null and tail.offsets[-1].length()>.022:contacts+=1
			if tick==141:
				print("Tail deflection ",contacts," frames, contacts ",tail.contacts)
				assert(contacts>25)
		if study=="jade":
			aim=traveler.global_position+Vector3.UP*1.424+traveler.global_basis.orthonormalized()*Vector3(.0,0.,-.123)
			off=traveler.global_basis.orthonormalized()*Vector3(.64-.97*pan,.095,-.68-.14*pan)
			var drops=traveler.near_body.pendants
			if drops!=null and drops.turns[0].get_rotation_quaternion().get_angle()>.09:contacts+=1
			if tick==141:
				print("Pendant response ",contacts)
				assert(contacts>40)
		if study=="porch_watch":
			var guest=d.households.residents.song_qin
			aim=traveler.global_position.lerp(guest.global_position,.41)+Vector3.UP*1.13
			off=traveler.global_basis.orthonormalized()*Vector3(.25-1.04*pan,.42,-3.08+.39*pan)
			if guest.near_body.neighbour.is_finite() and absf(guest.near_body.gaze.y)>.18:contacts+=1
			if tick==141:
				print("Attended ",contacts," frames, gap ",guest.position.distance_to(traveler.position))
				assert(contacts>36)
		d.walker.position=aim+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=27. if study=="jade" else 32. if study=="tail" else 35.
		d.refresh_camera()
		var spindle=traveler.spindle
		if spindle!=null and spindle.is_visible_in_tree():
			together+=1
			clearance=minf(clearance,spindle.tip.distance_to(spindle.end))
			incline=maxf(incline,spindle.tip.distance_to(spindle.end))
		if tick==141:
			print("Shuttle ",together," length ",clearance," .. ",incline," cloth ",atlas.village_world.state.households.he.cloth-stock)
			assert(together>132 and incline-clearance>.16 and d.on_foot and d.camera.current)
			assert(atlas.village_world.state.households.he.cloth-stock==1)
		tick+=1
		return tick>=144
	if study=="tiles":
		var pan=smoothstep(.0,1.,tick/144.)
		d.target=Vector3(-3.6+3.6*pan,6.6-.38*pan,49.-2.3*pan)
		d.heading=-.48+.67*pan
		d.radius=2.42+11.47*pan
		d.elevation=.137+.093*pan
		d.camera.fov=29.+13.*pan
		d.refresh_camera()
		if tick==141:
			var groups=d.get_node("RoofEnds")
			print("Eaves ",groups.get_meta("tile_count")," groups ",groups.get_child_count())
			assert(not d.on_foot and d.camera.current and groups.get_meta("tile_count")>100)
		tick+=1
		return tick>=144
	if study in ["customer","portrait_trade","sample_grip"]:
		var seller=d.merchant
		var cam=seller.global_position+Vector3(-1.14+2.28*smoothstep(0.,1.,tick/144.),1.65,1.98)
		var aim=seller.global_position+Vector3(0.,1.396,.093)
		if study=="portrait_trade":
			cam=seller.global_position+Vector3(-.73+1.46*smoothstep(0.,1.,tick/144.),1.637,1.72)
			aim=seller.global_position+Vector3(0.,1.483,.109)
		if study=="sample_grip":
			var piece=d.households.sample
			cam=seller.global_position+Vector3(-1.02+2.04*smoothstep(0.,1.,tick/144.),1.905,1.374)
			aim=piece.global_position+Vector3(0.,.053,-.037)
			if tick==0:start=aim
			start=start.lerp(aim,.32)
			aim=start
		var off=cam-aim
		d.walker.position=cam-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=24. if study=="sample_grip" else 20. if study=="portrait_trade" else 29.
		d.refresh_camera()
		if tick>3:
			var model=d.households.street_evening.routines[1].visual.model
			if model.watching>.7:
				clearance=minf(clearance,model.gaze.y)
				incline=maxf(incline,model.gaze.y)
				together+=1
			if model.jaw>.18:contacts+=1
		if tick==141:
			print("Attention frames ",together," yaw ",clearance," .. ",incline," speaking ",contacts," lifts ",d.households.sample.lifts)
			assert(d.camera.current and d.on_foot and together>45 and contacts>12 and clearance<-.12 and incline>.12 and d.households.sample.lifts>0)
		tick+=1
		return tick>=144
	if study in ["road","trail","bundle","driver","donkey","axle","ruts","deck","long_lens"]:
		atlas._process(1./24.)
		var aim=traveler.global_position+Vector3.UP*.94
		var basis=traveler.global_basis.orthonormalized()
		d.camera.global_position=aim+basis*Vector3(3.05,.45,.36+tick*.012)
		if study in ["axle","ruts","deck"]:
			var u=smoothstep(.03,.98,tick/144.)
			aim=traveler.wheels[1].global_position+basis*Vector3(-.14,.082+.38*u,.84*u)
			d.camera.global_position=aim+basis*Vector3(1.82+2.7*u,.18+.83*u,-.76+1.69*u)
			if study=="deck":
				aim=traveler.global_position+basis*Vector3(.06,.679,-1.93+.95*u)
				d.camera.global_position=aim+basis*Vector3(.79+2.15*u,1.02+.65*u,-1.86-.72*u)
			if study=="ruts":
				aim=traveler.global_position+basis*Vector3(.21,.18+.45*u,-1.24)
				d.camera.global_position=aim+basis*Vector3(1.12+1.4*u,.86+1.75*u,-3.-1.15*u)
			if tick>2:
				for wheel in traveler.wheels:
					var c=wheel.global_position
					var gap=absf(c.y-traveler.road_height(c.x,c.z)-.39*wheel.global_basis.x.length())
					clearance=minf(clearance,gap)
					peak_height=maxf(peak_height,gap)
					contacts+=1
			if tick==141:
				print("Axle contacts ",contacts," peak centre height error ",peak_height)
				assert(contacts>260 and peak_height<.006)
		if study in ["driver","donkey"]:
			var az=.95*smoothstep(.0,1.,tick/144.)-.34
			aim+=basis*Vector3(.363,.26,.418)
			d.camera.global_position=aim+basis*Vector3(4.13*sin(az),.39,4.13*cos(az))
			if traveler.lead!=null and traveler.lead.visible:contacts+=1
			if tick==141:
				print("Lead frames ",contacts)
				assert(contacts>130)
		if study=="long_lens":
			var far=smoothstep(.02,.48,tick/144.)*(1.-smoothstep(.57,.98,tick/144.))
			var radius=4.86+32.*far
			var az=.23-.56*tick/144.
			aim+=basis*Vector3(.34,.23,.31)
			d.camera.global_position=aim+basis*Vector3(radius*sin(az),.07*radius,radius*cos(az))
			if traveler.lead!=null and traveler.lead.visible and traveler.detailed.visible:
				contacts+=1
				incline=maxf(incline,traveler.global_position.distance_to(d.camera.global_position))
				if traveler.detailed.clock==traveler.clock:together+=1
			if tick==141:
				print("Lead tracked ",contacts," frames at up to ",incline," metres, full rate frames ",together)
				assert(contacts>136 and incline>36. and together>135)
		if study=="trail":
			var az=lerpf(1.06,2.34,smoothstep(.0,1.,tick/144.))
			d.camera.global_position=aim+basis*Vector3(3.13*sin(az),.08+.39*tick/144.,3.13*cos(az))
		if study=="bundle":
			aim+=Vector3.UP*.248
			var az=lerpf(.43,2.89,smoothstep(.13,.92,tick/144.))
			d.camera.global_position=aim+basis*Vector3(2.08*sin(az),.362,2.08*cos(az))
			if traveler.pack!=null and traveler.detailed.hold.y>.9:contacts+=1
			if tick==141:
				print("Pack hand ",contacts," frames")
				assert(contacts>19)
		d.camera.look_at(aim)
		d.camera.fov=36. if study=="bundle" else 39.
		if study=="long_lens":
			d.camera.fov=rad_to_deg(2.*atan(1.67/aim.distance_to(d.camera.global_position)))
		if traveler.detailed!=null and study!="long_lens":incline=maxf(incline,traveler.detailed.grade.length())
		if tick==141:
			print("travel m ",traveler.global_position.distance_to(start)," range m " if study=="long_lens" else " peak grade ",incline)
			assert(traveler.detailed.visible and traveler.global_position.distance_to(start)>2. and d.camera.current)
		tick+=1
		return tick>=144
	if study in ["village_cut","row_turn","cutting","sheaf"]:
		var worker=d.households.residents.he_zhao
		var axes=worker.global_basis.orthonormalized()
		var aim=worker.global_position+axes*Vector3(.11,.867,-.301)
		var off=axes*Vector3(1.55+.45*tick/144.,.72,-1.61)
		if study=="cutting":
			aim=worker.global_position+axes*Vector3(.071,.653,-.512)
			off=axes*Vector3(1.26,.682,-.85)
		if study=="sheaf":
			aim=worker.global_position+axes*Vector3(-.196,.797,-.386)
			off=axes*Vector3(-1.93,.595,-1.52+.39*tick/144.)
			if d.grain_rows.has_meta("stubble"):
				for stem in d.grain_rows.get_meta("stubble").pieces:
					if stem.worker!=null and stem.age>.23:
						contacts+=1
						incline=maxf(incline,stem.to_global(Vector3.UP*.54).distance_to(worker.near_body.palm(1)))
					if stem.resting:together+=1
		if study=="row_turn":
			aim=worker.global_position+Vector3(0,.784,0)
			off=Vector3(-2.22,.49,1.03-.85*tick/144.)
			if worker.row_pivot!=0.:turn_frames+=1
		d.walker.position=aim+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=42.
		d.refresh_camera()
		if tick>2:
			var body=worker.near_body
			assert(worker.high_detail and body.activity==("carry_sickle" if worker.row_pivot!=0. else "reap") and body.haft_active)
			assert(body.sickle_grip().distance_to(worker.field_tools.global_position)<.001)
			assert(atlas.village_world.farm_view().ripe==stock)
		if tick==141:
			if study=="row_turn":
				print("turn frames ",turn_frames," end yaw ",worker.rotation.y," start ",start," end ",worker.position)
				assert(turn_frames>=36 and absf(worker.rotation.y)<.001)
			if study in ["cutting","sheaf"]:
				var marked=d.grain_rows.get_meta("stubble")
				print("Cut stalks ",marked.count," latest ",marked.last_cut)
				assert(marked.count>0)
				if study=="sheaf":
					print("Gather contact ",contacts," peak offset ",incline," rest frames ",together)
					assert(contacts>8 and together>0)
			print("Village ",worker.person_id," grain left ",stock," contacts ",worker.near_body.sleeves[0].contacts)
			assert(d.camera.current and d.on_foot)
		tick+=1
		return tick>=144
	if study in ["reap","hook"]:
		var actor=traveler.row[0]
		var tool=actor.get_meta("field_tool")
		var body=traveler.visual.model
		var frame=actor.global_basis.orthonormalized()
		var aim=actor.global_position+frame*Vector3(.035,.878,-.31)
		var off=frame*Vector3(2.14,.29,-1.89+.72*tick/144.)
		if study=="hook":
			aim=actor.global_position+frame*Vector3(.221,.775,-.39)
			off=frame*Vector3(1.16,.274,-.564+.31*tick/144.)
		d.walker.position=aim+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=40.
		d.refresh_camera()
		assert(d.camera.current and tool.get_node("Sickle").is_visible_in_tree() and body.activity=="reap")
		incline=maxf(incline,tool.global_position.distance_to(body.sickle_grip()))
		var tip=tool.to_global(preload("res://atlas/harvest_sickle.gd").TIP)
		clearance=minf(clearance,tip.y-d.households.field_height(tip.x,tip.z))
		if tick==141:
			print("Sickle ",traveler.worker_id," grip ",incline," tip height ",clearance," moved ",traveler.position.distance_to(start))
			assert(incline<.001 and clearance>0. and traveler.position.distance_to(start)>3.)
		tick+=1
		return tick>=144
	if study=="basket":
		var box=traveler.lunch_case
		var cup=box.cup
		var at=box.position+Vector3.UP*.293
		var off=Vector3(.69-.32*tick/144.,.348,.94)
		d.walker.position=at+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=35.
		d.refresh_camera()
		if tick==0:start=cup.global_position
		assert(cup.is_visible_in_tree() and cup.global_position.distance_to(start)<.001 and not traveler.meal.visible)
		if tick==141:
			var distance=cup.global_position.distance_to(traveler.row[0].global_position)
			print("Stationary bowl, farmer distance ",distance)
			assert(distance>6.)
		tick+=1
		return tick>=144
	if study in ["swap","haft"]:
		var worker=traveler.row[0]
		var body=traveler.visual.model
		var off=Vector3(-.86,.21,-2.62)
		var aim=worker.position+Vector3.UP*.786
		if study=="haft":
			aim.y-=.134
			off=Vector3(-.54,.27,-2.56)
			aim.y+=.164
			if body.activity=="carry_hoe":
				var tool=worker.get_meta("field_tool")
				assert(tool.to_global(Vector3(0,0,-.2)).distance_to(body.palm(0))<.001)
				turn_frames+=1
				if body.carry_adjust>.001:contacts+=1
				if tick>1:assert(body.carry_gap>.144)
		d.walker.position=aim+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=42.
		d.refresh_camera()
		var soil=worker.position.y-d.land.height_at(worker.position.x,worker.position.z)
		incline=maxf(incline,soil)
		clearance=minf(clearance,soil)
		if body.uneven_ground:together+=1
		assert(absf(worker.position.y-d.households.field_height(worker.position.x,worker.position.z))<.0002)
		if tick==141:
			if study=="haft":
				print("Tool carried frames ",turn_frames," lifted ",contacts)
				assert(turn_frames>132)
			print("Crossing ",together," probe ",body.probe_peak," soil ",clearance," .. ",incline," travel ",traveler.position.distance_to(start))
			assert(stock!=traveler.assigned_plot and together>14 and body.probe_peak>.03 and incline>.26 and clearance<.015)
		tick+=1
		return tick>=144
	if study in ["awning","produce"]:
		var awnings=d.street_details.awnings
		var cam=Vector3(8.79+3.25*smoothstep(0.,1.,tick/144.),1.65,5.47)
		var aim=Vector3(11.06,1.79,.68)
		if study=="produce":
			var pan=smoothstep(0.,1.,tick/144.)
			cam=Vector3(9.92+2.2*pan,1.61,1.96+.54*pan)
			aim=Vector3(10.17+1.36*pan,1.195+.114*pan,.59)
		var off=cam-aim
		d.walker.position=cam-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=40.
		d.refresh_camera()
		if tick==141:
			var wind=awnings.cloth.values()[0].get_shader_parameter("wind")
			print("Market ",d.town_name," roofs ",awnings.count," style ",awnings.style," wind ",wind)
			assert(d.on_foot and d.camera.current and awnings.count==10 and awnings.style==3 and wind.length()>.01)
		tick+=1
		return tick>=144
	if study=="detour":
		var seat=d.households.street_evening.routines[41]
		var stand=seat.stand
		var axes=stand.global_basis.orthonormalized()
		var aim=stand.global_position+axes*Vector3(-.52,.87,.15)
		var off=axes*Vector3(1.73-.84*tick/144.,1.54,2.97)
		d.walker.position=aim+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=39.
		d.refresh_camera()
		var p=stand.to_local(traveler.row[0].global_position)
		clearance=minf(clearance,Vector2(maxf(absf(p.x)-.216,0.),maxf(absf(p.z)-.151,0.)).length())
		if tick==141:
			print("Porch route ",traveler.row[0].name," around ",traveler.get("avoided_stand","")," edge distance ",clearance," stage ",traveler.stage)
			assert(stand.is_visible_in_tree() and traveler.stage=="porch" and clearance>.56)
			assert(traveler.position.distance_to(Vector3(traveler.seat.x,0.,traveler.seat.z))<.01)
		tick+=1
		return tick>=144
	if study=="porch":
		var stand=traveler.stand
		var axes=stand.global_basis.orthonormalized()
		var aim=stand.global_position+axes*Vector3(0.,.974,-.26)
		var off=axes*Vector3(1.33+.25*tick/144.,.34,.99-.62*tick/144.)
		d.walker.position=aim+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=40.
		d.refresh_camera()
		var bowl=traveler.meal
		if traveler.porch_time>10.34:
			assert(bowl.global_position.distance_to(d.households.to_global(traveler.dish_spot))<.001)
			contacts+=1
		if tick==141:
			print("Bowl at rest ",contacts," frames")
			assert(contacts>32 and stand.is_visible_in_tree() and traveler.visual.active)
		tick+=1
		return tick>=144
	if study=="meal":
		var worker=d.households.residents.lin_po
		var door=d.households.public_sites.tavern
		var sign_x=signf((door.affine_inverse()*start).x)
		var close=smoothstep(.09,.75,tick/144.)
		var aim=worker.position+Vector3.UP*(.88-.37*smoothstep(0.,1.,worker.kneeling))
		var off=door.basis.orthonormalized()*Vector3(-sign_x*(1.19-.39*close),.59-.19*close,2.65-1.21*close)
		d.walker.position=aim+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=40.
		d.refresh_camera()
		if worker.high_detail and worker.bowl.visible:
			together+=1
			incline=maxf(incline,worker.near_body.sip)
		if tick==141:
			print("Seated meal ",together," peak ",incline," grain spent ",stock-atlas.village_world.state.households.lin.grain)
			assert(together>74 and incline>.96 and worker.high_detail and worker.kneeling>.99 and worker.near_body.activity=="eat")
			assert(stock-atlas.village_world.state.households.lin.grain==1)
		tick+=1
		return tick>=144
	if study in ["sift","portrait","lids","smile","lin_nod","tray_grip","wrist","lining","market_entry"]:
		var worker=d.households.residents.lin_po
		var aim=worker.global_position+Vector3.UP*1.245
		var off=worker.global_basis.orthonormalized()*Vector3(.98-tick*.008,.55,-1.58)
		if study=="market_entry":
			var walk=smoothstep(0.,.86,tick/144.)
			aim=worker.global_position+Vector3.UP*lerpf(1.11,1.32,walk)
			off=worker.global_basis.orthonormalized()*Vector3(.92-1.31*walk,1.71-aim.y+worker.global_position.y,-4.6+3.16*walk)
		if study=="smile":
			var arc=smoothstep(.02,.97,tick/144.)
			aim=worker.global_position+Vector3.UP*1.434
			off=worker.global_basis.orthonormalized()*Vector3(.37-.71*arc,.217,-1.34-.28*arc)
			if worker.near_body!=null and worker.near_body.smile>.65:contacts+=1
			if tick==141:
				print("Response ",contacts," frames")
				assert(contacts>18 and worker.near_body.smile<.01)
		if study=="lids":
			var arc=smoothstep(.02,.99,tick/144.)
			aim=worker.global_position+Vector3.UP*1.465
			off=worker.global_basis.orthonormalized()*Vector3(-.29+.63*arc,.22,-1.26)
			if worker.near_body!=null:
				var focus=worker.near_body.face.to_global(Vector3(0.,.11,.097))
				if tick<3:start=focus
				start=start.lerp(focus,.34)
				aim=start
				var blink=worker.near_body.expression.z
				if blink>.9:contacts+=1
				if blink>.07:print("Blink ",tick," ",blink)
			if tick==141:assert(contacts>0)
		if study=="lin_nod":
			aim=worker.global_position+Vector3.UP*1.417
			off=worker.global_basis.orthonormalized()*Vector3(-.56+.98*smoothstep(0.,.67,tick/144.),.21,-1.78)
			if worker.near_body!=null and worker.near_body.watching>.68:contacts+=1
			if tick==141:
				print("Lin age ",worker.years_seen," acknowledgement ",contacts)
				assert(worker.years_seen==56 and contacts>18 and worker.near_body.watching<.02)
		if study=="tray_grip":
			var pan=smoothstep(.0,.98,tick/144.)
			aim=worker.grain_tray.global_position if worker.grain_tray!=null else worker.global_position+Vector3.UP
			off=worker.global_basis.orthonormalized()*Vector3(.73-1.38*pan,.29-.27*pan,-.84)
		if study=="lining":
			var pan=smoothstep(.03,.97,tick/144.)
			aim=worker.grain_tray.global_position if worker.grain_tray!=null else worker.global_position+Vector3.UP
			aim+=worker.global_basis.orthonormalized()*Vector3(-.063+.26*pan,.036,0.)
			off=worker.global_basis.orthonormalized()*Vector3(-.28+.79*pan,.03+.06*pan,-.91+.24*pan)
		if study=="wrist":
			var pan=smoothstep(.04,.94,tick/144.)
			aim=worker.grain_tray.global_position if worker.grain_tray!=null else worker.global_position+Vector3.UP
			off=worker.global_basis.orthonormalized()*Vector3(.9-.93*pan,.08+.24*pan,-.76-.27*pan)
		if study=="portrait":
			aim=worker.global_position+Vector3.UP*1.365
			off=worker.global_basis.orthonormalized()*Vector3(-.55+tick*.006,.27,-1.27)
		d.walker.position=aim+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=17. if study=="smile" else 12. if study=="lids" else 23. if study=="lin_nod" else 31. if study=="lining" else 33. if study=="wrist" else 27. if study=="tray_grip" else 33. if study=="portrait" else 39.
		d.refresh_camera()
		if tick>8 and worker.grain_tray!=null and worker.grain_tray.is_visible_in_tree():
			together+=1
			incline=maxf(incline,worker.grain_tray.drift.length())
		if tick==141:
			if study=="market_entry":
				var face=worker.near_body.skin_layer.get_shader_parameter("tex")
				print("Skin ",face.resource_path)
				assert(face is Texture2D and worker.near_body.requested.is_empty())
			print("Village market ",worker.person_id," tray frames ",together," grain drift ",incline)
			assert(together>125 and incline>.002 and worker.high_detail and d.on_foot and d.camera.current)
		tick+=1
		return tick>=144
	if study in ["return_home","ridge","edge"]:
		var worker=d.households.residents.he_zhao
		if tick==0:start=worker.position
		var off=Vector3(3.03-tick*.005,0.,-1.52)
		if study in ["ridge","edge"]:
			off=Vector3(2.62,0.,-.69)
			if worker.high_detail:incline=maxf(incline,worker.near_body.probe_peak)
		if study=="edge":off=Vector3(-2.20,-.83,-.72)
		d.walker.position=worker.position+off
		d.heading=atan2(off.x,off.z)
		d.elevation=-.368 if study=="ridge" else -.206
		if study=="edge":d.elevation=-.162
		d.camera.fov=42.
		d.refresh_camera()
		if tick==19:
			var before=worker.position
			d.dusk_button.pressed.emit()
			assert(before.is_equal_approx(worker.position))
		if tick>23 and "沿路回何家" in worker.get_meta("activity"):together+=1
		if tick==141:
			var walked=worker.position.distance_to(start)
			if study=="edge":
				print("hem contacts ",worker.near_body.fabric.ground_hits)
				assert(worker.near_body.fabric.ground_hits>0)
			if study=="ridge":
				print("extra lift ",incline)
				assert(incline>.025)
			print("homeward frames ",together," metres ",walked," worker ",worker.person_id)
			assert(together>100 and walked>4.5 and walked<7.4 and worker.high_detail)
		tick+=1
		return tick>=144
	if study in ["lunch","chew","rim","rise","swap","haft","basket","pickup","turn_field","lift_sickle"]:
		if traveler==null:
			print("Lunch ",d.town_name," local hour ",d.local_hour)
			for r in d.households.street_evening.routines:
				if r.row[5]=="农人" and r.eating:
					if study in ["pickup","turn_field","lift_sickle"] and atlas.farms.worker_plot(d.town_name,r.worker_id,13.15)==r.assigned_plot:continue
					traveler=r
					break
			assert(traveler!=null)
			if traveler==null:return true
		var farmer=traveler.row[0]
		if study in ["rise","pickup","turn_field","lift_sickle"]:
			if tick==0:start=traveler.position
			if tick==(4 if study=="turn_field" else 17):atlas.advance_time(.25)
			var body=traveler.visual.get("model")
			var rise=1.-traveler.bend
			var aim=farmer.global_position+Vector3.UP*(.84+.08*rise)
			var off=Vector3(1.52+.31*rise,.64,-1.66-1.02*rise)
			if study=="turn_field":
				off=Vector3(-1.67,.13,-2.20)
				aim.y-=.057
				if traveler.pivot!=0.:
					turn_frames+=1
					assert(traveler.position.distance_to(start)<.001)
					incline=maxf(incline,traveler.pivot_arc)
			if study in ["pickup","lift_sickle"]:
				aim+=Vector3(.162,-.051,-.107)
				off=Vector3(1.08+1.04*rise,.28,-1.32-.51*rise)
				if traveler.has("finish_time"):
					var tool=farmer.get_meta("field_tool")
					assert(tool.is_visible_in_tree())
					if study=="lift_sickle":assert(tool.get_node("Sickle").visible)
					if traveler.finish_time>=(3.041 if study=="lift_sickle" else 3.18):
						turn_frames+=1
						incline=maxf(incline,tool.to_global(Vector3.ZERO if study=="lift_sickle" else Vector3(0,0,-.20)).distance_to(body.sickle_grip() if study=="lift_sickle" else body.palm(0)))
			d.walker.position=aim+off-Vector3.UP*1.68
			d.heading=atan2(off.x,off.z)
			d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
			d.camera.fov=40.
			d.refresh_camera()
			if traveler.has("finish_time"):
				assert(traveler.position.distance_to(start)<.001 and not traveler.walking)
				together+=1
			if traveler.get("left_bowl",false):
				assert(traveler.lunch_case.cup.global_position.distance_to(d.households.to_global(traveler.dish_spot))<.001)
				contacts+=1
			if tick==141:
				if study=="turn_field":
					print("Field pivot frames ",turn_frames," angle ",rad_to_deg(incline))
					assert(turn_frames>=12 and incline>1.26 and incline<1.84)
				if study in ["pickup","lift_sickle"]:
					print("Pickup ",turn_frames," maximum grip error ",incline)
					assert(turn_frames>=12 and incline<.025)
				print("Exit frames ",together," bowl stationary ",contacts," walking metres ",traveler.position.distance_to(start)," stage ",traveler.stage," hour ",d.local_hour)
				assert(together>76 and contacts>48 and traveler.position.distance_to(start)>.55 and body.kneel<.001)
			tick+=1
			return tick>=144
		var aim=farmer.global_position+Vector3.UP*.83
		var off=farmer.global_basis.orthonormalized()*Vector3(1.43-.81*tick/144.,.66,-1.31)
		if study=="rim":
			aim+=Vector3.UP*.149-farmer.global_basis.z*.20
			off=farmer.global_basis.orthonormalized()*Vector3(-1.01,.041,-.34-.42*tick/144.)
		if study=="chew":
			aim+=Vector3.UP*.137
			off=farmer.global_basis.orthonormalized()*Vector3(.88-.51*tick/144.,.033,-.98)
		d.walker.position=aim+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=37.
		d.refresh_camera()
		if traveler.visual.get("active",false) and traveler.meal.is_visible_in_tree():
			together+=1
			var body=traveler.visual.model
			incline=maxf(incline,body.sip)
			if body.jaw>.48:contacts+=1
			if study=="rim" and body.sip>.99999:
				var gap=traveler.meal.to_global(Vector3(0.,.033,-.093)).distance_to(body.to_global(body.lip_local()))
				turn_frames+=1
				assert(gap<.003)
			clearance=minf(clearance,traveler.meal.global_position.y)
		if tick==141:
			if study=="rim":
				print("Rim contact frames ",turn_frames)
				assert(turn_frames>=12)
			if study=="chew":
				print("Jaw frames ",contacts)
				assert(contacts>=9)
			print("Noon meal ",together," peak ",incline," id ",traveler.get("worker_id","")," low ",clearance)
			assert(together>120 and incline>.97 and traveler.visual.model.kneel>.98 and traveler.meal.has_meta("simple_bowl"))
		tick+=1
		return tick>=144
	if study=="hoe":
		var f=d.households
		if traveler==null:
			for r in f.street_evening.routines:
				if r.row[5]=="农人" and r.stage=="duty" and r.row[0].get_meta("field_tool").get_node("Hoe").visible:
					traveler=r
					print("farm worker ",r.get("worker_id","")," ",r.position," ",r.action)
					break
			if traveler==null:return false
		var worker=traveler.row[0]
		var off=worker.global_basis.orthonormalized()*Vector3(3.21-tick*.004,0.,-1.13-tick*.006)
		d.walker.position=worker.global_position+off-worker.global_basis.z*.36
		d.heading=atan2(off.x,off.z)
		d.elevation=-.259
		d.camera.fov=40.
		d.refresh_camera()
		if traveler.visual.get("active",false) and traveler.visual.model.activity=="hoe":
			var tool=worker.get_meta("field_tool")
			var edge=tool.to_global(Vector3(0.,-.176,-.87))
			var height=edge.y-f.field_height(edge.x,edge.z)
			if tick>12:
				clearance=minf(clearance,height)
				incline=maxf(incline,height)
				together+=1
		if tick==141:
			print("hoe frames ",together," blade height ",clearance," to ",incline)
			assert(together>100 and clearance<.05 and incline>.2)
		tick+=1
		return tick>=144
	if study in ["cuff","ledger"]:
		var route=d.households.street_evening.routines[7]
		var clerk=route.row[0]
		var off=clerk.global_basis.orthonormalized()*Vector3(1.38-.6*tick/144.,0.,-.81-.46*tick/144.)
		if study=="ledger":
			var camera_path=smoothstep(.14,.9,tick/144.)
			var angle=lerpf(-.72,.78,camera_path)
			off=clerk.global_basis.orthonormalized()*Vector3(1.05*cos(angle),.21,1.12*sin(angle))
		d.walker.position=clerk.position+off
		d.heading=atan2(off.x,off.z)
		d.elevation=-.30
		d.camera.fov=35.
		if study=="ledger":
			d.camera.fov=40.
			var at=clerk.global_position+Vector3.UP*1.254-clerk.global_basis.z*.23
			var delta=at-(d.walker.position+Vector3.UP*1.68)
			d.heading=atan2(-delta.x,-delta.z)
			d.elevation=atan2(delta.y,Vector2(delta.x,delta.z).length())
		d.refresh_camera()
		if tick==141:
			var model=route.visual.model
			print("Clerk cuff contacts ",model.sleeves[0].contacts+model.sleeves[1].contacts)
			assert(route.visual.active and model.activity=="read")
			if study=="ledger":assert(route.slips.is_visible_in_tree() and not clerk.get_meta("tablet").visible)
		tick+=1
		return tick>=144
	var slot=1 if study in ["vendor","grip","shoulder"] else 3
	var actor=d.households.street_evening.routines[slot].row[0]
	var u=tick/144.
	var offset=Vector3(2.88-.54*u,0,-.31-1.4*u)
	var pitch=-.269
	if study=="hem":
		d.camera.fov=45.
		offset=Vector3(1.96-.36*u,0,-.29-1.15*u)
		pitch=-.45
		var route=d.households.street_evening.routines[slot]
		if route.visual.has("model"):
			contacts+=route.visual.model.fabric.contacts
		if tick==142:print("Lattice contacts ",contacts)
	if study=="cloth":
		offset=Vector3(2.04+.27*u,0,.52-1.18*u)
		pitch=-.40
	if study in ["vendor","grip","shoulder"]:
		offset=Vector3(1.04-.44*u,0,-1.54-.22*u)
		pitch=-.24
	if study=="shoulder":
		d.camera.fov=37.
		offset=Vector3(-1.48+.53*u,0,-1.04-.77*u)
		pitch=-.21
	if study=="grip":
		d.camera.fov=31.
		offset=Vector3(1.24-.33*u,0,-1.22-.24*u)
		pitch=-.266
	if study=="turn":
		var route=d.households.street_evening.routines[slot]
		if tick==1:
			route.duty_time=route.row[1].distance_to(route.row[2])/.70+2.48
		if absf(route.get("pivot",0.))>0.:turn_frames+=1
		var towards=Vector3(.76,0.,3.23)
		offset=actor.basis.inverse()*towards
		pitch=-.224
		if tick==142:
			print("turn frames ",turn_frames," resumed ",route.walking)
			assert(turn_frames>=32 and route.walking)
	if study in ["greet","pass"]:
		var routes=d.households.street_evening.routines
		var a=routes[10]
		var b=routes[19]
		if study=="pass":
			a=routes[3]
			b=routes[10]
			if tick==1:b.duty_time=(48.+3.32)/.81+4.4
			if tick>4:clearance=minf(clearance,a.row[0].position.distance_to(b.row[0].position))
		actor=a.row[0]
		if a.get("salute","")=="greet" and b.get("salute","")=="nod":together+=1
		var center=actor.position.lerp(b.row[0].position,.5)
		var toward=center+Vector3(.28,0.,3.72+1.1*pow(2.*u-1.,2.))
		offset=actor.basis.inverse()*(toward-actor.position)
		pitch=-.174
		if study=="pass":
			offset=actor.basis.inverse()*(center+Vector3(.26,0.,2.77)-actor.position)
			pitch=-.83
		if tick==142 and study=="pass":
			print("closest passing ",clearance)
			assert(clearance>.82 and clearance<.93)
		if tick==142 and study=="greet":
			print("paired greeting frames ",together)
			assert(together>30)
	d.walker.position=actor.position+actor.basis*offset
	d.heading=actor.rotation.y+atan2(offset.x,offset.z)
	if study in ["greet","pass"]:d.heading=.068
	if study=="pass":d.walker.position.y+=2.35
	d.elevation=pitch
	d.refresh_camera()
	assert(not paused and d.on_foot and d.camera.current)
	tick+=1
	if tick==142 and study in ["vendor","grip","shoulder"]:
		var sample=d.households.sample
		print("main game lifts ",sample.lifts," height ",sample.highest," contact ",sample.contact)
		assert(sample.lifts>0 and sample.highest>.18)
	return tick>=144
