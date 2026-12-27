extends RefCounted
## The hour decides when a job ends. Feet, handwork and the walk home run
## on elapsed scene seconds, including when the player stops the atlas clock.
const Porter=preload("res://atlas/porter_rest.gd")
const Crop := preload("res://atlas/field_crop.gd")
var field_state := Crop.DEFAULT.duplicate()
var plot_count:=1
var field_season := 0
var field_weather := {}
var routes
var porches: Array[Transform3D] = []
var households := {}
var routines: Array[Dictionary] = []
var last_time := -1.
const PACKING := {"摊主":"收起货摊的包布","脚夫":"放稳担子，拢紧担绳","农人":"掸净鞋上的田泥","渡工":"收缆，盘好绳圈","书吏":"收拾案上的木牍","行商":"清点行囊"}

func setup(paths, thresholds: Array[Transform3D]) -> void:
	routes = paths
	porches = thresholds

func add_person(row: Array, meal: Node3D, bundle: Node3D, load_prop: Node3D, threshold: Variant = null) -> void:
	var midpoint: Vector3 = (row[1] + row[2]) * .5
	var home := Transform3D(Basis.IDENTITY,row[1])
	var best := INF
	var slot := 0
	for entrance: Transform3D in ([threshold] if threshold != null else porches):
		var assigned := int(households.get(entrance.origin,0))
		var score := midpoint.distance_to(entrance.origin) + assigned*5.
		if score < best:
			home = entrance
			slot = assigned
			best = score
	households[home.origin] = slot+1
	var spot := home * Vector3((slot%3-1)*.92,0,.65+floori(slot/3.)*.86)
	routines.append({"row":row,"meal":meal,"bundle":bundle,"load_prop":load_prop,"home":home,
		"door":home*Vector3(.48,0,.1),"inside":home*Vector3(.48,0,-3.5),"seat":spot, "porch_time":0., "sitting":false, "bend":0., "eating":false, "folding":false,
		"stage":"","duty_time":0.,"wait":0.,"points":PackedVector3Array(),"leg":0,
		"position":Vector3.ZERO,"action":"","walking":false,"watch":false})

func set_family_day(r: Dictionary, member: Dictionary) -> void:
	r.family_role = member.role
	r.row[1] = r.seat
	r.row[2] = r.seat
	r.yard_path = Curve3D.new()
	if member.role!="孩童": return
	# Only use a play space reached on the walkable grid by the family's own door.
	var start: Vector3 = r.seat
	start.y = 0.
	for side: float in [-1.6,1.6]:
		var end: Vector3 = r.home*Vector3(side,0.,1.95)
		end.y = 0.
		var points: PackedVector3Array = routes.path(start,end)
		if points.is_empty() or points[-1].distance_to(end)>.01: continue
		var curve := Curve3D.new()
		curve.add_point(start)
		for point in points:
			if point.distance_squared_to(curve.get_point_position(curve.point_count-1))>.001: curve.add_point(point)
		if curve.get_baked_length()>4.5: continue
		r.yard_path = curve
		r.row[2] = end
		break

func _bedtime(hour: float, i: int) -> bool:
	# Some households still have a lit doorstep after others retire.
	if routines[i].get("family_role","")=="孩童": return hour<7. or hour>=19.75
	if routines[i].get("family_role","")=="长者": return hour<6. or hour>=20.25
	if routines[i].row[5] == "更夫": return hour >= 6. and hour < 14.
	return hour >= 21.+(i%4)*.35 or hour < 5.+(i%3)*.25

func _travel(r: Dictionary, destination: Vector3, stage: String) -> void:
	r.stage = stage
	r.leg = 0
	r.points = routes.path(r.position,destination)
	r.erase("checked_stands")
	r.erase("avoided_stand")

func _clear_supper(r:Dictionary):
	if r.has("checked_stands") or r.leg>=r.points.size():return
	var target:Vector3=r.seat
	target.y=0.
	if r.position.distance_squared_to(target)>3.4*3.4:return
	r.checked_stands=true
	if r.points[-1].distance_to(target)>.03:return
	if r.has("stand"):
		var route=preload("res://atlas/porch_arrival.gd").new().plan(r,routines,routes)
		if not route.is_empty():
			r.points=route
			r.leg=0
		return
	for other in routines:
		if not other.has("stand") or not other.stand.visible or other.row[0]==r.row[0]:continue
		var at:Vector3=other.stand.position
		at.y=0.
		if target.distance_squared_to(at)>10.24:continue
		var prev:Vector3=r.position
		for k in range(r.leg,r.points.size()):
			var p:Vector3=r.points[k]
			p.y=0.
			if Geometry3D.get_closest_point_to_segment(at,prev,p).distance_to(at)<.756:
				var next=routes.around_stand(r.position,target,at)
				if not next.is_empty():
					r.points=next
					r.leg=0
					r.avoided_stand=other.row[0].name
					return
				break
			prev=p

func _advance(r: Dictionary, dt: float) -> bool:
	if r.stage=="homeward":_clear_supper(r)
	var remaining := (1.3+int(r.row[0].get_index())%3*.07)*dt
	while r.leg < r.points.size():
		var goal: Vector3 = r.points[r.leg]
		goal.y = 0.
		var delta: Vector3 = goal - r.position
		var distance := delta.length()
		if distance > .005:
			if remaining <= 0.: return false
			var step := minf(remaining,distance)
			r.position += delta * (step / distance)
			r.walking = true
			r.row[0].rotation.y = atan2(-delta.x,-delta.z)
			if step < distance: return false
			remaining -= step
		r.leg += 1
	# A blocked path leaves the person at their last safe position.
	return not r.points.is_empty()

# Use the last part of the existing wait. Preserve the route and its clock.
const TURN_SECONDS := 1.56

func _duty(r: Dictionary, i: int, dt: float, watch: bool) -> void:
	var row: Array = r.row
	if r.has("family_role"):
		r.duty_time += dt
		r.position = r.seat
		r.position.y = 0.
		if r.family_role=="长者":
			r.sitting = true
			r.action = "坐在自家院里拣豆"
			row[0].rotation.y = r.home.basis.get_euler().y+PI
		else:
			var path: Curve3D = r.yard_path
			var length := path.get_baked_length()
			r.action = "蹲在门前数石子"
			if length>.2:
				var cycle := length+2.5
				var phase := fposmod(r.duty_time,cycle*2.)
				var at := minf(length,fmod(phase,cycle))
				var here := at if phase<cycle else length-at
				r.position = path.sample_baked(here)
				r.walking = at<length
				var facing := path.sample_baked(minf(here+.1,length))-path.sample_baked(maxf(here-.1,0.))
				if phase>=cycle: facing = -facing
				row[0].rotation.y = atan2(-facing.x,-facing.z)
				if r.walking: r.action = "在自家院中走动玩耍"
			r.sitting = not r.walking
		return
	var start: Vector3 = row[1]
	var end: Vector3 = row[2]
	var distance := start.distance_to(end)
	var speed := .70+.11*(i%3)
	var leg_time := distance/speed
	var half_cycle := leg_time+2.4+(i%4)
	r.duty_time += dt
	var phase := fposmod(r.duty_time,half_cycle*2.)
	var progress := fposmod(phase,half_cycle)
	var forward := phase < half_cycle
	r.walking = distance > .01 and progress < leg_time
	var fraction := minf(1.,progress*speed/maxf(.001,distance))
	r.position = start.lerp(end,fraction if forward else 1.-fraction)
	if distance > .01:
		var direction := (end-start) * (1. if forward else -1.)
		r.lane_velocity=direction.normalized()*speed if r.walking else Vector3.ZERO
		var turn := clampf(1.-(half_cycle-progress)/TURN_SECONDS,0.,1.)
		var side := -1. if i%2 else 1.
		r.pivot = side*turn
		row[0].rotation.y = atan2(-direction.x,-direction.z)+side*PI*smoothstep(.08,.92,turn)
	else: row[0].rotation.y = PI
	r.action = "走在街上" if r.walking else "在路旁停步"
	match row[5]:
		"摊主": r.action = "照看货摊"
		"脚夫": r.action = "挑担往返街市" if r.walking else "在路边歇肩"
		"行商": r.action = "沿街叫卖" if r.walking else "驻足招呼客人"
		"书吏": r.action = "携牍往来县署" if r.walking else "停步校阅木牍"
		"渡工": r.action = "沿岸查看泊位" if r.walking else "在渡口等客"
	if watch: r.action = "提灯巡夜"

# On arrival, place the farmer where the regional workday has reached.
# Once the town is on screen, all changes of workplace have a walk between them.
func _field_arrival(r: Dictionary, hour: float, phase: String) -> void:
	var row: Array = r.row
	r.field_forward = true
	match phase:
		"outward","homeward":
			var path := Curve3D.new()
			for point in routes.path(r.door,row[1]): path.add_point(point)
			if path.point_count == 0:
				r.position = r.door
			else:
				var fraction := (hour-6.)*2. if phase == "outward" else (17.5-hour)*2.
				r.position = path.sample_baked(path.get_baked_length()*fraction)
			_travel(r,row[1] if phase == "outward" else r.seat,phase)
		"field":
			r.stage = "duty"
			var progress := fposmod((hour-6.5)*4.,2.)
			r.field_forward = progress < 1.
			r.position = row[1].lerp(row[2],progress if r.field_forward else 2.-progress)
		"meal":
			r.stage = "meal"
			r.position = row[1]
		"sleep":
			r.stage = "inside"
			r.position = r.inside
		_:
			r.stage = "porch"
			r.position = r.seat
	r.position.y = 0.

# At 13:00 the ledger may already have assigned another plot and queued
# an outward path. Finish the last visible gesture without replacing that path.
func _finish_lunch(r:Dictionary,hour:float,dt:float,first:bool) -> bool:
	if first or hour<13. or hour>=17. or _shelter() or r.get("field_off",false):
		r.erase("finish_time")
		r.erase("left_bowl")
		return false
	if not r.has("finish_time"):
		if not r.eating or not r.has("lunch_case") or not r.lunch_case.visible or not r.get("visual",{}).get("active",false):return false
		r.finish_time=0.
		r.depart_angle=0.
		r.depart_delay=0.
		if r.stage=="outward" and r.points.size()>0:
			var from:Vector3=r.position
			var first_point:Vector3=r.points[0]
			if r.points.size()>1 and first_point.distance_to(from)<.59 and routes.clear_walk(from,r.points[1]):
				r.leg=1
			var direction:Vector3=r.points[r.leg]-from
			if direction.length_squared()>.0025:
				r.depart_angle=atan2(-direction.x,-direction.z)
				r.depart_delay=clampf(absf(r.depart_angle)*.46,.48,1.36)
	r.finish_time+=dt
	if r.finish_time>=3.79+r.depart_delay:
		if r.depart_delay>0.:r.row[0].rotation.y=r.depart_angle
		r.erase("finish_time")
		return false
	r.walking=false
	r.eating=r.finish_time<2.84
	r.sitting=r.finish_time<2.87
	r.porch_time=8.16+r.finish_time
	r.left_bowl=r.porch_time>=10.33
	r.action="把碗放回食盒" if not r.left_bowl else ("收手准备起身" if r.sitting else "起身准备下田")
	if r.finish_time>3.79 and r.depart_delay>0.:
		var turn:float=(r.finish_time-3.79)/r.depart_delay
		r.pivot=signf(r.depart_angle)*turn
		r.pivot_arc=absf(r.depart_angle)
		r.row[0].rotation.y=r.depart_angle*smoothstep(.08,.92,turn)
		r.action="提锄转身去下一块田" if r.row[0].get_meta("field_tool").get_node("Hoe").visible else "提镰转身去下一块田"
	return true

func _field_day(r: Dictionary, hour: float, dt: float, first: bool) -> void:
	if _finish_lunch(r,hour,dt,first):return
	var row: Array = r.row
	var plot: Dictionary = r.get("field_state",field_state)
	var phase := Crop.field_phase(hour,field_season,plot.stage,field_weather)
	if r.get("field_off",false) and phase not in ["sleep","yard"]: phase = "yard"
	var at_field := phase in ["outward","field","meal"]
	if first: _field_arrival(r,hour,phase)
	r.walking = false
	r.sitting = false
	r.eating = false
	r.folding = false
	r.action = Crop.shift_note(phase,Crop.work(plot))

	if r.stage in ["inside","entering"] and phase != "sleep":
		_inside_path(r,false)
	elif r.stage == "leaving" and phase == "sleep":
		_inside_path(r,true)
	match r.stage:
		"inside": return
		"entering":
			r.action = "把农具带进屋里"
			if _advance(r,dt): r.stage = "inside"
			return
		"leaving":
			r.action = "从家门里出来"
			if _advance(r,dt):
				_travel(r,row[1] if at_field else r.seat,"outward" if at_field else "homeward")
			return

	if at_field:
		if r.stage not in ["outward","duty","meal","field_wait"] or (phase == "meal" and r.stage == "duty"):
			_travel(r,row[1],"outward")
		if r.stage == "outward":
			r.action = "往田埂走去歇晌" if phase == "meal" else Crop.shift_note("outward","")
			if not _advance(r,dt): return
			r.stage = "field_wait"
			r.field_forward = true
			return
		if phase == "meal":
			r.stage = "meal"
			row[0].rotation.y=0.
			r.sitting = true
			r.eating = true
			r.porch_time = 1.
		elif phase == "field":
			r.stage = "duty"
			var end: Vector3 = row[2] if r.field_forward else row[1]
			row[0].rotation.y = -PI*.5 if r.field_forward else PI*.5
			r.position = r.position.move_toward(end,.65*dt)
			if r.position.is_equal_approx(end): r.field_forward = not r.field_forward
		else:
			r.stage = "field_wait"
			r.action = "在田埂放下农具，准备下田"
		return

	if r.stage not in ["porch","homeward"]: _travel(r,r.seat,"homeward")
	if r.stage == "homeward":
		r.action = Crop.shift_note("homeward","")
		if _advance(r,dt): r.stage = "porch"
	elif phase == "sleep":
		_inside_path(r,true)
		r.action = "把农具带进屋里"
	else:
		r.action = Crop.shift_note("shelter" if phase == "shelter" else "yard","")
		r.sitting = phase == "shelter"
		row[0].rotation.y = r.home.basis.get_euler().y+PI

func _inside_path(r: Dictionary, entering: bool) -> void:
	r.stage = "entering" if entering else "leaving"
	r.leg = 0
	var door: Vector3 = r.door
	var inside: Vector3 = r.inside
	r.points = PackedVector3Array([door,inside]) if entering else PackedVector3Array([door])

func _doorstep(r: Dictionary, i: int, hour: float) -> void:
	var actor: Node3D = r.row[0]
	var age: float = r.porch_time
	var evening := hour >= 16. or hour < 4.
	if r.has("family_role"):
		r.sitting = r.family_role=="长者"
		r.eating = r.sitting and evening and age<11.
		actor.rotation.y = r.home.basis.get_euler().y+PI
		r.action = ("在门边等家人回来" if r.family_role=="孩童" else "在自家檐下歇腿") if not r.eating else "在自家檐下捧碗吃饭"
		if _shelter(): r.action = "在自家檐下避雨雪"
		return
	r.sitting = i%3==0
	r.eating = r.sitting and evening and age < 11.
	r.folding = i%3==1 and age < 4.
	actor.rotation.y = r.stand.rotation.y+PI if r.has("stand") else r.home.basis.get_euler().y + PI + (.45 if i%2 else -.45)
	if r.eating:
		r.action = "坐在檐下捧碗吃饭" if age < 9. else "把空碗搁在食案上"
	elif r.folding: r.action = "在自家门前收叠包布"
	elif r.row[5] == "更夫": r.action = "在门边整理巡更用具"
	elif not evening: r.action = "在门边等天亮出工"
	else:
		r.action = "坐在门边听更" if r.sitting else "在檐下歇脚"
		if r.sitting:return
		for other in routines:
			if other.stage != "porch" or other.row[0] == actor or other.home.origin != r.home.origin: continue
			var toward: Vector3 = other.position - r.position
			if toward.length_squared() < .05: continue
			actor.rotation.y = atan2(-toward.x,-toward.z)
			r.action = "在自家门口同人说话"
			break

func _tick(r: Dictionary, i: int, t: float, dt: float, hour: float, duty: bool, watch: bool, first: bool) -> void:
	var row: Array = r.row
	r.walking = false
	r.sitting = false
	r.folding = false
	r.eating = false
	if first:
		r.watch = watch
		r.duty_time = t+i*4.1
		r.wait = 0.
		if duty:
			r.stage = "duty"
		elif _bedtime(hour,i):
			r.stage = "inside"
			r.position = r.inside
		else:
			r.stage = "porch"
			r.porch_time = 18. if hour >= 20. or hour < 5. else float(i%5)
			r.position = r.seat
		r.position.y = 0.
	if duty:
		if r.stage in ["inside","entering"]:
			_inside_path(r,false)
		elif r.stage == "leaving":
			r.action = "从自家门里出来"
			if _advance(r,dt): _travel(r,row[1],"outward")
			return
		elif r.stage != "duty" and r.stage != "outward":
			_travel(r,row[1],"outward")
		# A jump that switches the patrol and the daytime route must rejoin
		# the street from this actor's existing point.
		elif r.stage == "duty" and watch != r.watch: _travel(r,row[1],"outward")
		r.watch = watch
		if r.stage == "duty": _duty(r,i,dt,watch)
		elif r.stage == "outward":
			r.action = "提灯往街口交更" if watch else "出门去当值"
			if _advance(r,dt):
				r.stage = "duty"
				r.duty_time = 0.
		return

	if r.stage in ["duty","outward","leaving"]:
		r.stage = "packing"
		r.wait = 1.8+(i%3)*.6
	if r.stage == "inside" and not _bedtime(hour,i):
		r.stage = "waking"
		r.points = PackedVector3Array([r.door,r.seat])
		r.leg = 0
	match r.stage:
		"waking":
			r.action = "起身走到门前"
			if _advance(r,dt):
				r.stage = "porch"
				r.porch_time = 0.
		"packing":
			r.action = PACKING.get(row[5],"束好衣袖，准备回家")
			r.wait -= dt
			if r.wait <= 0.: _travel(r,r.seat,"homeward")
		"homeward":
			r.action = "裹着摊布回家" if row[5]=="摊主" else "沿街往家走"
			if _advance(r,dt):
				r.stage = "porch"
				r.wait = 4.+i%4
				r.porch_time = 0.
		"porch":
			r.wait -= dt
			r.porch_time += dt
			_doorstep(r,i,hour)
			if _bedtime(hour,i) and r.wait <= 0.: _inside_path(r,true)
		"entering":
			r.action = "走进自家门里"
			if _advance(r,dt): r.stage = "inside"
		"inside": r.action = "回屋歇息"

func _shelter() -> bool:
	return field_weather.get("kind",0)==4 or float(field_weather.get("precip",0.))>=.60

func present(t: float, hour: float, on_shift: Callable, ground, camera: Camera3D, lamp: MeshInstance3D) -> void:
	# Only a newly opened street starts at its scheduled positions. While the
	# player is here, advancing the clock can change a destination mid-walk.
	var first := last_time < 0. or t < last_time
	var dt := 0. if first else minf(t-last_time,.35)
	last_time = t
	lamp.visible = on_shift.call("更夫",hour)
	for i in routines.size():
		var r: Dictionary = routines[i]
		var row: Array = r.row
		r.pivot = 0.
		r.pivot_arc=PI
		var was_returning:bool=r.stage=="homeward" and not first
		var duty: bool = on_shift.call(row[5],hour)
		var watch: bool = row[5] == "更夫" and duty
		var farmer: bool = row[5] == "农人"
		if farmer:
			_field_day(r,hour,dt,first)
		elif r.has("family_role"):
			_tick(r,i,t,dt,hour,hour>=8. and hour<17. and not _shelter(),false,first)
			match r.stage:
				"inside": r.action = "在自家屋内安睡"
				"outward": r.action = "从自家门前走到院中"
				"packing": r.action = "收好石子准备回家" if r.family_role=="孩童" else "收好豆箕准备回家"
				"homeward": r.action = "从院中走回自家门前"
		else:
			_tick(r,i,t,dt,hour,duty,watch,first)
		if r.load_prop!=null:
			if first:r.erase("last_heading")
			Porter.prepare(r,ground,was_returning)
		var actor: Node3D = row[0]
		var point: Vector3 = r.position
		if farmer:
			var tool: Node3D = actor.get_meta("field_tool")
			tool.visible = not r.has("finish_time") and r.stage in ["duty","outward","homeward"]
			var sickle:bool=r.get("field_state",field_state).stage=="ripe"
			if r.stage=="meal" and not r.has("finish_time"):sickle=r.get("after_lunch_sickle",sickle)
			tool.get_node("Sickle").visible = sickle
			tool.get_node("Hoe").visible = not sickle
			actor.rotation.x = .13 + .08*sin(t*2.6+i) if r.stage == "duty" else 0.
		var on_porch: bool = r.stage == "porch"
		var eating: bool = r.eating
		var packing: bool = r.stage == "packing" or r.folding
		if farmer and ground.has_method("field_height"):
			point.y=ground.field_height(point.x,point.z)
		else:
			point.y=ground.height_at(point.x,point.z)
			if farmer:point.y+=preload("res://atlas/district_farmsteads.gd").lift(Vector2(point.x,point.z),plot_count)
		var bend_target := 1.0 if r.sitting else 0.0
		r.bend = bend_target if first else move_toward(r.bend,bend_target,dt*1.19)
		point.y -= .23*r.bend
		actor.position = point
		var near := camera == null or point.distance_squared_to(camera.position) < 220.*220.
		actor.visible = near and r.stage != "inside"
		actor.set_meta("activity",r.action)
		actor.set_meta("doorway",r.stage in ["entering","leaving","waking"])
		actor.set_meta("evening_stage",r.stage)
		if r.bundle != null: r.bundle.hide()
		if r.meal != null:
			r.meal.hide()
			if r.has("stand"):
				# The evening bowl is already waiting before the guest arrives.
				# The same top-level prop is then lifted and returned.
				r.taking=r.porch_time-(Porter.END if r.has("rack") else 0.) if r.eating and on_porch else -1.
				if (hour>=16. or hour<4.) and r.stage in ["packing","homeward","porch","entering"]:
					r.meal.global_transform=Transform3D(r.stand.global_basis.orthonormalized(),actor.get_parent().to_global(r.dish_spot))
					r.meal.show()
		if r.has("lunch_case"):
			r.lunch_case.cup.visible=r.get("left_bowl",false)
			if not r.eating and not r.lunch_case.cup.visible:r.lunch_case.hide()
		if not actor.visible: continue
		if r.load_prop != null:
			r.load_prop.visible = r.stage not in ["entering","waking","leaving"]
			if not r.get("visual",{}).get("active",false):Porter.coarse(r)
		for side in 2:
			var stride := sin(t*5.3+i+PI*side) if r.walking else 0.
			row[3][side].rotation.x = lerpf(stride*.31,.76,r.bend)
			var reach := 0.
			if farmer and r.stage == "duty": reach = .54+.46*sin(t*2.6+i+side*.6)
			elif packing: reach = .78+.3*sin(t*2.7+i+PI*side)
			elif eating:
				var lower := clampf((float(r.porch_time)-9.)/2.,0.,1.)
				reach = lerpf(.97+(.4*sin(t*1.6) if side==0 else 0.),.18,lower)
			elif r.stage=="duty" and row[5]=="摊主": reach = .52+.22*sin(t*1.6+side)
			elif on_porch: reach = .24+.15*sin(t*.8+i+side)
			elif watch and side==0: reach = .50
			row[4][side].rotation.x = reach-stride*.21
		if r.bundle != null: _place_bundle(r,i,actor)
		if r.meal != null:
			var bowl: Node3D = r.meal
			if r.get("left_bowl",false):continue
			if r.has("stand"):
				if r.taking>=0. and r.porch_time<10.17 and not r.get("visual",{}).get("active",false):
					var arm=row[4][0].to_global(Vector3(-.02,-.50,-.05))
					var take=smoothstep(1.56,2.39,r.taking)*(1.-smoothstep(9.,10.17,r.porch_time))
					bowl.global_position=bowl.global_position.lerp(arm,take)
				continue
			bowl.visible = r.sitting and (r.eating or hour >= 16. or hour < 4.)
			if bowl.visible:
				var hand: Vector3 = row[4][0].to_global(Vector3(-.02,-.50,-.05))
				var rest: Vector3 = r.seat + r.home.basis.x*.37
				rest.y = point.y+.23*r.bend+.05
				if r.has("lunch_case") and r.eating:
					var parcel=r.lunch_case
					if not r.has("finish_time"):
						parcel.transform=Transform3D(Basis(Vector3.UP,actor.rotation.y+PI),point+Vector3.UP*.23*r.bend)
						parcel.position+=parcel.basis*Vector3(.145,0.,.554)
						r.dish_spot=parcel.position+Vector3.UP*.328
					parcel.show()
					rest=r.dish_spot
					bowl.global_basis=parcel.global_basis.orthonormalized()
				bowl.global_position = hand.lerp(actor.get_parent().to_global(rest),smoothstep(9.,10.17,r.porch_time))

func _place_bundle(r: Dictionary, i: int, actor: Node3D) -> void:
	var carrying: bool = r.row[5]=="摊主" and r.stage in ["packing","homeward","entering","outward"]
	var at_home: bool = r.stage=="porch" and i%3==1
	if not carrying and not at_home: return
	var hand: Vector3 = r.row[4][1].to_global(Vector3(0,-.46,-.04))
	var position := hand
	var spread := 0.
	if r.stage == "packing":
		spread = clampf(float(r.wait)/(1.8+(i%3)*.6),0.,1.)
	elif at_home:
		var age: float = r.porch_time
		spread = smoothstep(0.,.9,age)*(1.-smoothstep(1.,2.8,age))
		var rest: Vector3 = r.seat + r.home.basis.x*.48
		rest.y = actor.position.y + .075
		position = hand.lerp(actor.get_parent().to_global(rest),smoothstep(2.6,4.,age))
	var size := Vector3(.32,.15,.20).lerp(Vector3(.64,.032,.39),spread)
	r.bundle.global_transform = Transform3D(actor.global_basis.orthonormalized().scaled_local(size),position)
	r.bundle.show()
