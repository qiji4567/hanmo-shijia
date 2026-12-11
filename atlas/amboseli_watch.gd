extends Control

signal closed

const Land = preload("res://atlas/amboseli_land.gd")
const Population = preload("res://atlas/herbivore_population.gd")
const Zebra = preload("res://atlas/plains_zebra.gd")
const Hunt = preload("res://atlas/savanna_hunt.gd")
const Lioness = preload("res://atlas/lioness.gd")
const Wetland = preload("res://atlas/amboseli_wetland.gd")
const Preferences = preload("res://atlas/map_preferences.gd")
const GRAZE := "低头吃草"
const SCAN := "抬头张望"
const FLEE := "随群避开"
const WATCH_LION := "竖耳盯着母狮"
const EVADE := "避狮奔逃"
const TO_WATER := "走向水边"
const DRINK := "在岸边饮水"
const FOLLOW := "随母走动"
const WALK := "换一片草地"

const FAMILY_PASTURES := [Vector2.ZERO,Vector2(-5.,-31.),Vector2(-28.,-44.),Vector2(-43.,-18.),Vector2(-38.,13.)]
const FIRST_PATCHES := [Vector2(-2.,0.), Vector2(1.1,-.9), Vector2(-4.8,-3.9), Vector2(4.2,-4.6), Vector2(-.25,-3.8)]
const REMAINS_DAYS := 2

var population := {}
var encounter := {}
var members := {} # Stable population ID to currently rendered animal.
var scene_day := -1
var families := {}
var camera := Camera3D.new()
var habitat := Node3D.new()
var herd: Array[Dictionary] = []
var reading := Label.new()
var follow_lion := Button.new()
var follow_eagle := Button.new()
var wetland := Wetland.new()
var follow_zoom := 1.
var hunt: Hunt
var rng := RandomNumberGenerator.new()
var alarm_left := 0.
var last_disturbance := Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var screen := SubViewportContainer.new()
	screen.stretch = true
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_2X
	screen.add_child(view)
	view.add_child(habitat)
	habitat.add_child(Land.new())
	habitat.add_child(wetland)
	habitat.add_child(camera)
	camera.fov = 46.
	camera.position = Vector3(-14.,Land.ground_height(-14.,17.)+1.8,17.)
	camera.look_at(Vector3(-9.,1.3,-5.))
	screen.gui_input.connect(look_around)
	rng.seed = 3521
	var lioness := Lioness.new()
	habitat.add_child(lioness)
	hunt = Hunt.new(lioness)
	make_hud()
	if population.is_empty(): population = Population.create("zebra",3521,0)
	sync_population(population)
	advance_herd(0.)

func member_home(id: int, family: int) -> Vector2:
	var center: Vector2 = FAMILY_PASTURES[family]
	if id < FIRST_PATCHES.size(): return FIRST_PATCHES[id]
	var angle := id*2.39996
	return center+Vector2.from_angle(angle)*(2.6+float(id%4)*1.3)

func add_member(record: Dictionary) -> Dictionary:
	var id: int = record.id
	var founder := record
	while founder.mother>=0:
		founder = population.animals[founder.mother]
	var family := floori(float(founder.id)/5.) % FAMILY_PASTURES.size()
	var dam: Dictionary = members.get(record.mother,{})
	var p := member_home(id,family)
	if record.mother >= 0 and not dam.is_empty() and record.born >= population.day-7 and dam.alive:
		p = Hunt.point(dam.body)+Vector2.from_angle(id*2.39996)*1.5
	p.x = minf(p.x,Land.bank(p.y)-1.5)
	var animal := Zebra.new()
	animal.pattern_variant = id
	habitat.add_child(animal)
	animal.position = Vector3(p.x,Land.ground_height(p.x,p.y),p.y)
	animal.rotation.y = rng.randf_range(-.5,.55)+(PI if id%5==2 else 0.)
	var shore_z := p.y-float(id%5)*1.3
	var member := {"id":id, "family":family, "body":animal, "patch":p, "goal":p, "shore":Land.drinking_spot(shore_z),
		"alive":true, "meat":0., "fall":0., "notice":0., "wary":false, "bolting":false,
		"state":SCAN if id%5==2 else GRAZE, "remaining":rng.randf_range(2.,9.), "drank":false,
		"phase":rng.randf()*TAU, "head":0. if id%5==2 else 1., "stride":0.}
	members[id] = member
	herd.append(member)
	if not families.has(family): families[family] = {"until_water":22.+family*3., "drinking":false}
	return member

func sync_population(pop: Dictionary) -> void:
	population = pop
	if hunt == null: return
	var first := scene_day < 0
	var last_day := int(encounter.get("day",pop.day)) if first else scene_day
	var days := maxi(0,int(pop.day)-last_day)
	scene_day = pop.day
	wetland.set_day(encounter.get("wetland",{}),days)
	for record: Dictionary in pop.animals:
		var member: Dictionary = members.get(record.id,{})
		if not record.alive and scene_day-record.died>REMAINS_DAYS:
			if not member.is_empty():
				if hunt.target==member: hunt.rest(1.)
				member.body.queue_free()
				herd.erase(member)
				members.erase(record.id)
			continue
		if member.is_empty(): member = add_member(record)
		member.sick = record.sick
		member.stage = Population.stage(pop,record)
		member.mother = record.mother
		member.body.scale = Vector3.ONE*Population.size_factor(pop,record)
		member.mobility = .56 if record.sick else (.84 if member.stage=="老年" else 1.)
		if not record.alive:
			if member.alive:
				if hunt.target==member: hunt.rest(1.)
				member.alive = false
				member.state = "倒地"
				member.meat = maxf(0.,member.body.scale.x*1.28-(scene_day-int(record.died))*.37)
				fall_to_ground(member,1.)
			elif days>0:
				member.meat = maxf(0.,member.meat-days*.37)
	if first and not encounter.is_empty(): restore_encounter(days)
	encounter.wetland = wetland.state
	if days > 0:
		hunt.hunger = minf(1.,hunt.hunger+days*.15)
		hunt.recovery = 0.
		if not hunt.target.is_empty() and not hunt.target.alive and hunt.target.meat<=.001:
			hunt.rest(0.)
	remember_encounter()

func restore_encounter(days: int) -> void:
	# Living groups may change pasture between visits on different days.
	for id: int in encounter.poses:
		var member: Dictionary = members.get(id,{})
		if member.is_empty() or (days>0 and member.alive): continue
		var pose: Vector3 = encounter.poses[id]
		member.body.position = Vector3(pose.x,Land.ground_height(pose.x,pose.y),pose.y)
		member.body.rotation.y = pose.z
		if member.alive:
			member.patch = Vector2(pose.x,pose.y)
			member.goal = member.patch
		else:
			member.body.position.y += .25*member.body.scale.x
			if encounter.meals.has(id):
				member.meat = maxf(0.,float(encounter.meals[id])-days*.37)
	var pose: Vector3 = encounter.lion
	hunt.body.position = Vector3(pose.x,Land.ground_height(pose.x,pose.y),pose.y)
	hunt.body.rotation.y = pose.z
	hunt.hunger = encounter.hunger
	hunt.recovery = encounter.recovery
	hunt.chase_time = encounter.chase
	hunt.state = encounter.state
	hunt.target = members.get(encounter.target,{})
	if hunt.state in [Hunt.FEED,Hunt.RETURN]:
		if hunt.target.is_empty() or hunt.target.alive or hunt.target.meat<=.001: hunt.rest(0.)
	elif hunt.state in [Hunt.STALK,Hunt.CHASE]:
		if days>0 or hunt.target.is_empty() or not hunt.target.alive: hunt.rest(0.)

func remember_encounter() -> void:
	if scene_day<0: return
	remember_lion()
	var poses := {}
	var meals := {}
	for member in herd:
		var pos := Hunt.point(member.body)
		poses[member.id] = Vector3(pos.x,pos.y,member.body.rotation.y)
		if not member.alive: meals[member.id] = member.meat
	encounter.poses = poses
	encounter.meals = meals

func remember_lion() -> void:
	encounter.day = scene_day
	encounter.hunger = hunt.hunger
	encounter.recovery = hunt.recovery
	encounter.chase = hunt.chase_time
	encounter.state = hunt.state
	encounter.target = hunt.target.get("id",-1)
	var pos := Hunt.point(hunt.body)
	encounter.lion = Vector3(pos.x,pos.y,hunt.body.rotation.y)

func _exit_tree() -> void:
	remember_encounter()

static func valid_encounter(data: Variant, pop: Dictionary) -> bool:
	if not data is Dictionary: return false
	if data.is_empty(): return true
	if not data.has_all(["day","state","hunger","recovery","chase","target","lion","poses","meals"]): return false
	if not data.day is int or data.day<0 or data.day>pop.day: return false
	if data.state not in [Hunt.REST,Hunt.RETURN,Hunt.FEED,Hunt.CHASE,Hunt.STALK]: return false
	for field in ["hunger","recovery","chase"]:
		if not data[field] is float or not is_finite(data[field]) or data[field]<0.: return false
	if data.hunger>1. or not data.target is int or data.target < -1 or data.target>=pop.animals.size(): return false
	if not data.lion is Vector3 or not data.lion.is_finite(): return false
	if not data.poses is Dictionary or not data.meals is Dictionary: return false
	if data.has("wetland") and not Wetland.valid(data.wetland): return false
	for id in data.poses:
		if not id is int or id<0 or id>=pop.animals.size(): return false
		if not data.poses[id] is Vector3 or not data.poses[id].is_finite(): return false
	for id in data.meals:
		if not data.poses.has(id) or pop.animals[id].alive: return false
		if not data.meals[id] is float or not is_finite(data.meals[id]) or data.meals[id]<0. or data.meals[id]>2.: return false
	return true

func make_hud() -> void:
	var header := PanelContainer.new()
	add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var row := HBoxContainer.new()
	header.add_child(row)
	var nameplate := Label.new()
	nameplate.text = "肯尼亚 · 安博塞利"
	nameplate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(nameplate)
	follow_lion.text = "跟看母狮"
	follow_lion.toggle_mode = true
	follow_lion.button_pressed = true
	row.add_child(follow_lion)
	follow_eagle.text = "跟看海雕"
	follow_eagle.toggle_mode = true
	follow_eagle.tooltip_text = "观察湿地上空的非洲海雕与浅水鱼群"
	row.add_child(follow_eagle)
	follow_lion.toggled.connect(func(on: bool):
		if on: follow_eagle.button_pressed = false)
	follow_eagle.toggled.connect(func(on: bool):
		if on: follow_lion.set_pressed_no_signal(false)
		camera.position.y = observation_height(camera.position.x,camera.position.z))
	var back := Button.new()
	back.text = "返回手记"
	back.pressed.connect(closed.emit)
	row.add_child(back)
	back.grab_focus()
	var footer := PanelContainer.new()
	add_child(footer)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var notes := VBoxContainer.new()
	footer.add_child(notes)
	notes.add_child(reading)
	var keys := Label.new()
	keys.text = "%s 移动　·　右键拖动环视　·　滚轮调焦" % Preferences.movement_hint()
	keys.add_theme_font_size_override("font_size",14)
	notes.add_child(keys)
	for panel in [header,footer]:
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color("#172723eb")
		for side in [SIDE_LEFT,SIDE_RIGHT]: bg.set_content_margin(side,16.)
		for side in [SIDE_TOP,SIDE_BOTTOM]: bg.set_content_margin(side,7.)
		panel.add_theme_stylebox_override("panel",bg)

func look_around(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		follow_lion.button_pressed = false
		follow_eagle.button_pressed = false
		camera.rotation.y -= event.relative.x*.004*Preferences.response
		camera.rotation.x = clampf(camera.rotation.x-event.relative.y*.004*Preferences.response,-1.05,.86)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]: return
		var zoom := .85 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1./.85
		if follow_lion.button_pressed or follow_eagle.button_pressed:
			follow_zoom = clampf(follow_zoom*zoom,.55,2.)
		else:
			camera.fov = clampf(camera.fov*zoom,8.,68.)

func _process(delta: float) -> void:
	var dt := minf(delta,.15)
	var step := Preferences.movement().normalized().rotated(-camera.rotation.y) * dt * 2.9
	var pos := Vector2(camera.position.x,camera.position.z)+step
	pos.y = clampf(pos.y,-40.,34.)
	pos.x = clampf(pos.x,-48.,Land.bank(pos.y)-1.3)
	camera.position = Vector3(pos.x,observation_height(pos.x,pos.y),pos.y)
	advance_herd(dt)

func observation_height(x: float, z: float) -> float:
	return Land.ground_height(x,z)+(8.1 if follow_eagle.button_pressed else 1.65)

func advance_herd(dt: float) -> void:
	wetland.advance(dt)
	var observer := Hunt.point(camera)
	var quarry: Dictionary = hunt.target
	hunt.advance(dt,herd)
	if not quarry.is_empty() and not quarry.alive and population.animals[quarry.id].alive:
		Population.kill(population,quarry.id,scene_day,"母狮捕食")
		remember_encounter()
	else:
		remember_lion()
		if not quarry.is_empty() and not quarry.alive:
			encounter.meals[quarry.id] = quarry.meat
		if not hunt.target.is_empty():
			var target_body: Node3D = hunt.target.body
			encounter.poses[hunt.target.id] = Vector3(target_body.position.x,target_body.position.z,target_body.rotation.y)
	var nearest := INF
	var closest: Dictionary = {}
	var lion := Hunt.point(hunt.body)
	var witnesses: Array[Vector2] = []
	for member in herd:
		if not member.alive: continue
		var p := Hunt.point(member.body)
		var separation := p.distance_to(observer)
		if separation < nearest:
			nearest = separation
			closest = member
		if sees_lion(member,lion): witnesses.append(p)
	var startled := nearest < 6.5
	if startled:
		if alarm_left <= 0. or observer.distance_squared_to(last_disturbance)>4.:
			last_disturbance = observer
			for member in herd:
				if member.alive and not member.wary and member.family==closest.family:
					set_escape(member,observer,FLEE)
		alarm_left = 3.5
	else:
		alarm_left = maxf(0.,alarm_left-dt)
	var needs_water := {}
	var disturbed := {}
	var living := 0
	for member in herd:
		if not member.alive:
			fall_to_ground(member,dt)
			continue
		var p := Hunt.point(member.body)
		var warned := witnesses.any(func(witness: Vector2): return p.distance_squared_to(witness)<22.*22.)
		living += 1
		if warned or (startled and closest.family==member.family): disturbed[member.family] = true
		react_to_lion(member,lion,warned,dt)
		advance_member(member,dt,observer)
		if not member.drank: needs_water[member.family] = true
	for family_id: int in families:
		var family: Dictionary = families[family_id]
		if family.drinking:
			if not needs_water.has(family_id):
				family.drinking = false
				family.until_water = 95.
		elif not disturbed.has(family_id):
			family.until_water -= dt
			if family.until_water<=0.:
				family.drinking = true
				for member in herd:
					if member.family==family_id: member.drank = false
	var note := "平原斑马 %d 匹　｜　母狮 · %s" % [living,hunt.state]
	if not closest.is_empty():
		note += "　｜　最近 · %d 号%s%s　%d 米 · %s" % [int(closest.id)+1,closest.stage," · 患病" if closest.sick else "",roundi(nearest),closest.state]
	reading.text = note
	if follow_eagle.button_pressed:
		var subject := wetland.eagle.position+Vector3.UP*.26
		var span := 1.8 if wetland.state.phase in [Wetland.SWOOP,Wetland.CARRY,Wetland.RETURN] else 1.30
		var half_angle := atan2(span*follow_zoom,maxf(1.,camera.position.distance_to(subject)))
		camera.fov = lerpf(camera.fov,clampf(rad_to_deg(half_angle)*2.,2.,65.),1.-exp(-dt*4.5))
		var view := camera.transform.looking_at(subject,Vector3.UP)
		camera.quaternion = camera.quaternion.slerp(view.basis.get_rotation_quaternion(),1.-exp(-dt*10.))
		reading.text = "非洲海雕 · %s　｜　安博塞利湿地" % wetland.state.phase
		if wetland.state.phase == Wetland.REST:
			reading.text += "　已吃过鱼，次日可再来守候"
	elif follow_lion.button_pressed:
		var subject := hunt.body.position+Vector3.UP*.68
		if not hunt.target.is_empty():
			subject = subject.lerp(hunt.target.body.position+Vector3.UP*.65,.43)
		var span := 2.2
		if hunt.state in [Hunt.STALK,Hunt.CHASE] and not hunt.target.is_empty():
			span = 4.2 + hunt.body.position.distance_to(hunt.target.body.position)*.37
		var half_angle := atan2(span*follow_zoom,maxf(1.,camera.position.distance_to(subject)))
		var fov := clampf(rad_to_deg(half_angle)*2.,8.,68.)
		camera.fov = lerpf(camera.fov,fov,1.-exp(-dt*1.7))
		var view := camera.transform.looking_at(subject,Vector3.UP)
		camera.quaternion = camera.quaternion.slerp(view.basis.get_rotation_quaternion(),1.-exp(-dt*4.))

func sees_lion(member: Dictionary, lion: Vector2) -> bool:
	var offset := lion-Hunt.point(member.body)
	var distance := offset.length()
	if hunt.state == Hunt.CHASE: return distance < 26.
	if hunt.state in [Hunt.REST,Hunt.FEED,Hunt.RETURN]: return distance < 8.
	# A raised head and an unobstructed view let a zebra notice a stalking lion sooner.
	var facing := Vector2.from_angle(-member.body.rotation.y)
	return distance < 5.5 or (distance < 13. and member.head < .5 and facing.dot(offset.normalized()) > -.15)

func react_to_lion(member: Dictionary, lion: Vector2, warned: bool, dt: float) -> void:
	if warned:
		member.notice = minf(2.,member.notice+dt)
		member.wary = true
		var close := Hunt.point(member.body).distance_to(lion) < 5.5
		if member.bolting or hunt.state == Hunt.CHASE or close or member.notice >= 1.2:
			var remaining: Vector2 = member.goal-Hunt.point(member.body)
			if not member.bolting or remaining.length()<3. or remaining.dot(Hunt.point(member.body)-lion)<0.:
				set_escape(member,lion,EVADE)
		else:
			member.state = WATCH_LION
	else:
		member.notice = maxf(0.,member.notice-dt*.6)
		member.wary = member.notice > 0.
		if member.state==WATCH_LION and not member.wary:
			member.state = SCAN
			member.remaining = 2.

func set_escape(member: Dictionary, threat: Vector2, action: String) -> void:
	var p := Hunt.point(member.body)
	var direction := (p-threat).normalized()
	if direction.is_zero_approx(): direction = Vector2.LEFT
	var run := rng.randf_range(12.,16.)
	var refuge := p+direction*run
	# Run along the marsh margin when the shortest way away leads into water.
	if refuge.x > Land.bank(refuge.y)-2.:
		var side := signf(direction.y)
		if side == 0.: side = -1.
		refuge.y = p.y+side*run
		refuge.x = minf(p.x,Land.bank(refuge.y)-2.)
	member.goal = refuge
	member.state = action
	member.bolting = action==EVADE

func fall_to_ground(member: Dictionary, dt: float) -> void:
	if member.fall >= 1.: return
	member.fall = minf(1.,member.fall+dt*1.7)
	var roll := smoothstep(0.,1.,member.fall)
	var body: Node3D = member.body
	body.rotation.x = roll*PI*.49
	body.position.y = Land.ground_height(body.position.x,body.position.z)+roll*.25*body.scale.x
	body.fallen_pose(roll)

func advance_member(member: Dictionary, dt: float, observer: Vector2) -> void:
	var body: Node3D = member.body
	var p := Vector2(body.position.x,body.position.z)
	if member.state in [FLEE,EVADE]:
		if p.distance_to(member.goal)<.35 and not member.wary and alarm_left <= 0.:
			member.bolting = false
			member.patch = p
			member.state = SCAN
			member.remaining = 3.
	elif member.state == WATCH_LION:
		var toward := Hunt.point(hunt.body)-p
		body.rotation.y = rotate_toward(body.rotation.y,-toward.angle(),dt*2.7)
	elif families[member.family].drinking and not member.drank:
		member.goal = member.shore
		if p.distance_to(member.goal) > .12:
			member.state = TO_WATER
		elif member.state != DRINK:
			member.state = DRINK
			member.remaining = rng.randf_range(5.,8.)
	elif member.stage=="幼年" and members.has(member.mother):
		var dam: Dictionary = members[member.mother]
		if dam.alive:
			var mother := Hunt.point(dam.body)
			if p.distance_to(mother)>4.5 or member.state==FOLLOW:
				member.goal = mother + Vector2.from_angle(member.id*2.39996)*1.5
				member.goal.x = minf(member.goal.x,Land.bank(member.goal.y)-1.2)
				member.state = FOLLOW
	if member.state in [GRAZE,SCAN,DRINK]:
		member.remaining -= dt
		if member.remaining <= 0.:
			if member.state == DRINK:
				member.drank = true
			if member.state == GRAZE:
				member.state = SCAN
				member.remaining = rng.randf_range(1.,3.)
			else:
				member.state = WALK
				var patch: Vector2 = member.patch + Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.7,2.2)
				patch.x = minf(patch.x,Land.bank(patch.y)-2.)
				member.goal = patch
	var speed := 0.
	if member.state in [FLEE,EVADE,TO_WATER,WALK,FOLLOW]:
		var offset: Vector2 = member.goal - p
		if offset.length() > .09:
			var angle := -offset.angle()
			body.rotation.y = rotate_toward(body.rotation.y,angle,dt*(4.6 if member.state in [FLEE,EVADE] else 2.9))
			var alignment := maxf(0.,cos(angle-body.rotation.y))
			speed = 1.05
			if member.state == FLEE: speed = 3.9
			if member.state == EVADE: speed = 6.8 * sqrt(body.scale.x)
			if member.state == FOLLOW: speed = 1.65
			speed *= alignment*member.mobility
			p = p.move_toward(member.goal,speed*dt)
			if Land.ground_height(p.x,p.y) < .025:
				p.x = minf(p.x,Land.drinking_spot(p.y).x)
		elif member.state in [WALK,FOLLOW]:
			member.state = GRAZE
			member.remaining = rng.randf_range(5.,14.)
	elif member.state == DRINK:
		body.rotation.y = rotate_toward(body.rotation.y,0.,dt*2.9)
	elif member.state == SCAN and p.distance_to(observer)<10.:
		body.rotation.y = rotate_toward(body.rotation.y,-(observer-p).angle(),dt*1.25)
	body.position = Vector3(p.x,Land.ground_height(p.x,p.y),p.y)
	member.phase += dt*(3.6 + 3.*speed)
	member.stride = move_toward(member.stride,clampf(speed*.8,0.,1.),dt*3.)
	var reach := 0.
	if member.state == GRAZE:
		reach = .94 + .06*sin(member.phase*.74)
	elif member.state == DRINK:
		reach = 1.
	member.head = move_toward(member.head,reach,dt*2.)
	if member.bolting:
		body.running_pose(member.phase,member.stride)
	else:
		body.pose(member.phase, member.stride, member.head)
