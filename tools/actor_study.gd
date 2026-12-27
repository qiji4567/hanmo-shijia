extends SceneTree
## WORLD_STUDY=step|cloth|vendor|grip|turn|greet|pass|hem|road|shoulder|sift|portrait|hoe|return_home|ridge|edge|cuff|ledger|meal|lunch|chew|rim|porch|rise|swap|haft|basket|pickup|turn_field|detour|awning|produce|reap|lift_sickle|hook. Run the actual atlas district at 24 fps.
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
var stock:=0
var study:=OS.get_environment("WORLD_STUDY")

func _initialize():
	call_deferred("open")

func open():
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	if study=="road":
		atlas.automatic=false
		atlas.set_process(false)
		atlas.road_button.pressed.emit()
		var skip=OS.get_environment("TRAVELER_SKIP").to_int()
		for route in atlas.road_atlas.layout.routes:
			if "洛阳" not in [route.a,route.b]:continue
			for crew in atlas.roads.traffic_on(route.a,route.b,atlas.atmosphere_time+10.):
				if crew.kind!="行人" or not crew.moving:continue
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
	if study in ["porch","detour"]:
		atlas.automatic=false
		atlas.advance_time(7.45)
	if study=="meal":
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
	atlas.visit(25 if study in ["reap","hook"] else 29 if study in ["awning","produce"] else 25 if study in ["lunch","chew","rim","rise","swap","haft","basket","pickup","turn_field","lift_sickle"] else 24 if study in ["meal","sift","portrait","return_home","ridge","edge"] else 0)
	d=atlas.district
	d.select_view(1)
	d.street()
	d.controls.hide()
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

func _process(_dt):
	if d==null:return false
	if study=="road":
		atlas._process(1./24.)
		var aim=traveler.global_position+Vector3.UP*.94
		var basis=traveler.global_basis.orthonormalized()
		d.camera.global_position=aim+basis*Vector3(3.05,.45,.36+tick*.012)
		d.camera.look_at(aim)
		d.camera.fov=39.
		if traveler.detailed!=null:incline=maxf(incline,traveler.detailed.grade.length())
		if tick==141:
			print("travel m ",traveler.global_position.distance_to(start)," peak grade ",incline)
			assert(traveler.detailed.visible and traveler.global_position.distance_to(start)>2. and d.camera.current)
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
	if study in ["sift","portrait"]:
		var worker=d.households.residents.lin_po
		var aim=worker.global_position+Vector3.UP*1.245
		var off=worker.global_basis.orthonormalized()*Vector3(.98-tick*.008,.55,-1.58)
		if study=="portrait":
			aim=worker.global_position+Vector3.UP*1.365
			off=worker.global_basis.orthonormalized()*Vector3(-.55+tick*.006,.27,-1.27)
		d.walker.position=aim+off-Vector3.UP*1.68
		d.heading=atan2(off.x,off.z)
		d.elevation=-atan2(off.y,Vector2(off.x,off.z).length())
		d.camera.fov=33. if study=="portrait" else 39.
		d.refresh_camera()
		if tick>8 and worker.grain_tray!=null and worker.grain_tray.is_visible_in_tree():
			together+=1
			incline=maxf(incline,worker.grain_tray.drift.length())
		if tick==141:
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
