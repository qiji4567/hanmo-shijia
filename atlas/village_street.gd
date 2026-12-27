extends RefCounted
## Outdoor presentation of the live household register. Travel on screen never
## performs a second household action or changes its settlement time.
const Resident := preload("res://atlas/village_resident.gd")
const Clothes := preload("res://life/clothing.gd")
const HOUSE_ROOMS := {"he":"entertainment", "lin":"tavern", "du":"clinic", "song":"inn", "gao":"gaming"}

var journeys := {}
var indoors := {}
var last_time := -1.0
var walk_on_refresh := false
const ROW_SECONDS:=50.
const TURN_SECONDS:=1.56

# Keep the same nine metres, household lane and 100-second round trip.
# Reserve the end of each leg for a planted turn, easing to a stop first.
static func row_motion(t:float,slot:int)->Vector3:
	var at=fposmod(t+slot*1.5/.18,ROW_SECONDS*2.)
	var outward=at<ROW_SECONDS
	var u=fposmod(at,ROW_SECONDS)
	var travel=ROW_SECONDS-TURN_SECONDS
	var ramp=.43
	var elapsed=clampf(u,0.,travel)
	var lead=maxf(0.,ramp-elapsed)
	var tail=maxf(0.,elapsed-travel+ramp)
	var distance=9.*(elapsed-ramp*.5+(lead*lead-tail*tail)/(2.*ramp))/(travel-ramp)
	var turn=clampf((u-travel)/TURN_SECONDS,0.,1.)
	var yaw=lerpf(PI,0.,smoothstep(.08,.92,turn))
	return Vector3(distance if outward else 9.-distance,yaw if outward else PI-yaw,-turn if outward else turn)


static func on_porch(person: Dictionary, world_hour: int) -> bool:
	var hour := posmod(world_hour,24)
	var last_light := 20 if person.age_years < 12 else (21 if person.age_years >= 65 else 21+posmod(str(person.id).hash(),3))
	return person.alive and person.place == "home_" + str(person.home) and person.age_years >= 3 \
		and hour >= 17 and hour < last_light and person.get("private_until",-1) <= world_hour \
		and person.get("daily_action","rest") in ["eat","drink","rest","home_play","chat","work"] \
		and person.illness == "" and (person.dressed.has("inner") or person.dressed.has("coat"))

func present(folk, t: float) -> void:
	var state: Dictionary = folk.village_world.state
	var dt := maxf(0.,t-last_time)
	var skip := last_time < 0 or t < last_time
	# The dusk button refreshes the visible street before the next frame.
	# A paused register refresh still opens at the completed action.
	var settle_changes := dt == 0. and not walk_on_refresh
	walk_on_refresh = false
	var camera: Camera3D = folk.get_viewport().get_camera_3d() if folk.is_inside_tree() else null
	var slots := {}
	var home_slots := {}
	for id in folk.village_world.resident_ids():
		var p: Dictionary = state.people[id]
		var site: String = p.place
		var porch := on_porch(p,state.hour)
		var action: String = p.get("daily_action","work" if site == p.work_place else "rest")
		var private_room: bool = p.get("private_until",-1) > state.hour or action in ["private","lodge"]
		var inside: bool = not porch and (not folk.public_sites.has(site) or private_room)
		var door_site: String = site if folk.public_sites.has(site) else HOUSE_ROOMS[p.home]
		var door: Transform3D = folk.public_sites[door_site]
		var key := site + ("/inside" if inside else "/outside")
		var slot: int = slots.get(key,0)
		slots[key] = slot+1
		var home_slot: int = home_slots.get(p.home,0)
		home_slots[p.home] = home_slot+1
		if porch: slot = home_slot
		var facing := door.basis.get_euler().y + PI + (.18 if slot%2 else -.18)
		var walking := false
		var in_row:=false
		var turning:=0.
		var pose_action := action
		var point := door.origin
		if inside:
			point = _threshold(door)
		elif porch:
			# Leave the steps clear for people crossing into the shared public room.
			var side := 1. if slot % 2 == 0 else -1.
			# The same frontage also serves customers in lanes at -.84, 0
			# and +.84. Place families outside those lanes, facing inwards.
			point = door * Vector3(side*(1.78+.94*floori(slot/2.)),0.,1.03+.19*(slot%2))
			facing -= side*.75
			if action == "work" and p.job == "织工": pose_action = "weave"
			elif action in ["rest","eat","drink","chat"]: pose_action = "porch_"+action
		elif site == "field":
			var plot: Vector2 = preload("res://atlas/disaster_scenery.gd").MILLET_PLOT
			var row := posmod(int(p.get("field_bed",slot)),8)
			var pace=row_motion(t,slot)
			point = Vector3(plot.x-8.+row*2.3,0,plot.y-5.+pace.x)
			facing=pace.y
			turning=pace.z
			in_row=true
			pose_action = str(p.get("field_job","")) if action == "work" else action
			if pose_action.is_empty(): pose_action = "inspect_field"
		else:
			var stance := Vector3((slot%3-1)*.84,0.,floori(slot/3.)*.91)
			walking = action == "work" and p.job in ["车夫","更夫"]
			if walking:
				var rhythm := fposmod(t*.75 + posmod(id.hash(),11)*.56,14.)
				stance.z += 1. + (7.-absf(rhythm-7.))
				facing = PI if rhythm < 7. else 0.
			point = door * stance
		point.y = 0.
		var previous: Dictionary = journeys.get(id,{})
		var changed: bool = previous.get("key","") != key
		var actor: Resident = folk.residents.get(id)
		# A fresh load or an action completed behind the paused register
		# opens at its settled result. Visible fast-forward keeps people walking.
		var settle := skip or (settle_changes and changed)
		if changed or settle:
			var path := PackedVector3Array()
			var blocked := false
			var exit_door := Vector3.INF
			if not settle and not previous.is_empty() and not (actor == null and inside):
				var start: Vector3 = actor.position if actor != null else previous.point
				start.y = 0.
				var old_door: Vector3 = previous.door if actor == null else start
				if actor == null: exit_door = old_door
				elif actor.get_meta("doorway",false): exit_door = previous.door
				path = _walk_to(folk,old_door,point,inside,door)
				blocked = path.is_empty()
				if actor == null:
					actor = _actor(folk,p)
					actor.position = Vector3(start.x,folk.village_height(start.x,start.z),start.z)
			journeys[id] = {"key":key, "path":path, "step":0, "point":point, "blocked":blocked, "exit":exit_door, "door":door * Vector3(.42,0,.1)}
		var trip: Dictionary = journeys[id]
		var was_present := actor != null
		if inside and not trip.blocked and trip.step >= trip.path.size():
			_retire(folk,id)
			continue
		if actor == null: actor = _actor(folk,p)
		var crossing: bool = trip.step < trip.path.size()
		var description := str(p.activity)
		if trip.blocked:
			point = actor.position
			walking = false
			pose_action = "rest"
			description = "在路边等候"
		elif crossing:
			var last := Vector3(actor.position.x,0.,actor.position.z)
			var eye_distance=INF if camera==null else actor.global_position.distance_to(camera.global_position)
			point = _advance(trip,last,dt,eye_distance)
			var motion := point-last
			walking = motion.length_squared() > .000001
			if walking: facing = atan2(-motion.x,-motion.z)
			pose_action = "work" if p.job == "更夫" and action == "work" else "walk"
			if site.begins_with("home_"): description = "沿路回%s" % state.households[p.home].name
			elif private_room or site == "latrine": description = "走向屋门"
			else: description = "往%s去" % state.places[site]
		else:
			if was_present and not settle:
				# Small changes of work stance and a moving patrol target are walked too.
				var before := Vector3(actor.position.x,0.,actor.position.z)
				if before.distance_to(point) > maxf(.08,dt*1.9):
					point = before.move_toward(point,dt*1.9)
					var motion := point-before
					if motion.length_squared() > .000001:
						walking = true
						facing = atan2(-motion.x,-motion.z)
			if porch:
				var verb := {"eat":"端着饭碗", "drink":"捧碗饮水", "rest":"歇脚", "chat":"闲谈", "work":"理织梭", "home_play":"玩耍"}
				description = "在%s门前%s" % [state.households[p.home].name,verb.get(action,"歇脚")]
		# A schedule change can happen with zero elapsed time. Use the
		# actual footprint, including the walk back across the field edge.
		actor.position = Vector3(point.x,actor.ground_height.call(point.x,point.z),point.z)
		actor.rotation.y = facing
		actor.set_meta("activity",description)
		actor.set_meta("doorway",crossing and ((inside and point.distance_squared_to(trip.door)<25.) or point.distance_squared_to(trip.exit)<25.))
		actor.update_age(p.age_years)
		actor.dress(Clothes.outfit(state,id),folk)
		actor.visible = camera == null or camera.position.distance_squared_to(actor.position) < 220.*220.
		actor.pick_area.collision_layer = 8 if actor.visible and not private_room and site != "latrine" else 0
		if actor.visible:
			actor.in_row=in_row and not walking and not crossing and not trip.blocked
			actor.row_pivot=turning if actor.in_row else 0.
			actor.pose(t,pose_action,walking)
			if actor.near_body!=null:
				var breeze:Vector2=folk.street_evening.field_weather.get("wind",Vector2.ZERO)
				actor.near_body.fabric.wind=Vector3(breeze.x,0.,breeze.y).limit_length(6.)
			actor.update_detail(t,walking,preload("res://luoyang/actor_view.gd").detailed(camera,actor.global_position,actor.high_detail),pose_action,p.job,folk.visitor_eye)
	# Resolve sight lines after every resident is placed so order in the
	# register does not determine who sees an active neighbour.
	var spindles=[]
	for resident in folk.residents.values():
		if resident.visible and resident.spindle!=null and resident.spindle.is_visible_in_tree():
			spindles.append(resident.spindle.to_global(resident.spindle.tip))
	for resident in folk.residents.values():
		if not resident.high_detail or not resident.visible:continue
		var body=resident.near_body
		body.neighbour=Vector3.INF
		if body.activity!="" or body.motion>.04:continue
		var eye=body.to_global(Vector3(0.,1.57-.647*body.kneel,0.))
		var closest=2.6*2.6
		for source in spindles:
			var distance=eye.distance_squared_to(source)
			if distance<closest and body.global_basis.z.dot(source-eye)>.39:
				closest=distance
				body.neighbour=source
	for id in journeys.keys():
		if not state.people.get(id,{}).get("alive",false):
			_retire(folk,id)
			var departed: Resident = indoors.get(id)
			if departed != null:
				indoors.erase(id)
				departed.queue_free()
			journeys.erase(id)
	last_time = t

func _actor(folk, person: Dictionary) -> Resident:
	var actor: Resident = indoors.get(person.id)
	if actor == null:
		actor = Resident.new()
		actor.ground_height=folk.village_height
		folk.add_child(actor)
		actor.build(folk,person.id,person)
	else:
		indoors.erase(person.id)
	folk.residents[person.id] = actor
	return actor

func _retire(folk, id: String) -> void:
	var actor: Resident = folk.residents.get(id)
	if actor == null: return
	folk.residents.erase(id)
	actor.hide()
	actor.set_meta("doorway",false)
	actor.pick_area.collision_layer = 0
	indoors[id] = actor

func _threshold(door: Transform3D) -> Vector3:
	# The registered front step sits just over two metres in front of the door.
	# End the last step inside the recessed, dark entry before dropping the exterior mesh.
	return door * Vector3(.25,0,-3.55)

func _walk_to(folk, start: Vector3, end: Vector3, inside: bool, door: Transform3D) -> PackedVector3Array:
	var approach := door * Vector3(.42,0,.10) if inside else end
	approach.y = 0.
	var path: PackedVector3Array = folk.porch_paths.path(start,approach)
	if inside and not path.is_empty():
		path.append(end)
	return path

func _advance(trip: Dictionary, position: Vector3, dt: float, eye_distance:=INF) -> Vector3:
	var path: PackedVector3Array = trip.path
	var remaining := dt
	while trip.step < path.size():
		var to := Vector3(path[trip.step].x,0.,path[trip.step].z)
		var distance := position.distance_to(to)
		# The outlying field is almost 400 m from the village. Compress the distant
		# open-country leg, then ease into a foot pace at the first houses.
		var distant := lerpf(1.7,6.,smoothstep(55.,145.,position.z))
		var speed := lerpf(1.34,distant,smoothstep(14.,38.,eye_distance))
		if distance > remaining*speed:
			return position.move_toward(to,remaining*speed)
		remaining -= distance/speed
		position = to
		trip.step += 1
	return position
