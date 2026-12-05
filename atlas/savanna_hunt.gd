extends RefCounted
## A hungry lioness can approach a living animal or return to an unfinished meal.
const Land = preload("res://atlas/amboseli_land.gd")
const STALK := "伏低逼近"
const CHASE := "追赶斑马"
const FEED := "低头进食"
const REST := "原地歇息"
const RETURN := "走向猎物残骸"

var body: Node3D
var state := STALK
var target: Dictionary = {}
var hunger := .92
var recovery := 0.
var chase_time := 0.
var pace := 0.
var phase := 0.
var crouch := .82
var eating := 0.

func _init(actor: Node3D) -> void:
	body = actor
	var start := Vector2(-20.,-8.8)
	body.position = Vector3(start.x,Land.ground_height(start.x,start.y),start.y)
	body.rotation.y = -.24

static func point(actor: Node3D) -> Vector2:
	return Vector2(actor.position.x,actor.position.z)

func choose_food(herd: Array[Dictionary]) -> Dictionary:
	var best: Dictionary = {}
	var score := INF
	for member in herd:
		if not member.alive and member.meat <= .001: continue
		var distance := point(body).distance_to(point(member.body))
		# Favour nearby food that does not require another pursuit.
		var cost := distance if member.alive else distance*.20
		if cost < score:
			score = cost
			best = member
	return best

func move_toward_food(goal: Vector2, desired_pace: float, dt: float) -> void:
	var p := point(body)
	var offset := goal-p
	pace = move_toward(pace,desired_pace,dt*6.8)
	if offset.length() < .02: return
	var heading := -offset.angle()
	body.rotation.y = rotate_toward(body.rotation.y,heading,dt*4.7)
	var alignment := maxf(0.,cos(heading-body.rotation.y))
	p = p.move_toward(goal,pace*alignment*dt)
	if p.x > Land.bank(p.y)-1.: p.x = minf(p.x,Land.drinking_spot(p.y).x)
	body.position = Vector3(p.x,Land.ground_height(p.x,p.y),p.y)

func feeding_position() -> Vector2:
	# The ribcage moves sideways as the body rolls onto its flank.
	var ribcage: Vector3 = target.body.transform * Vector3(0.,1.04,0.)
	return Vector2(ribcage.x,ribcage.z)

func rest(delay: float) -> void:
	state = REST
	recovery = delay
	target = {}
	pace = 0.

func advance(dt: float, herd: Array[Dictionary]) -> void:
	if state == REST:
		recovery = maxf(0.,recovery-dt)
		if recovery <= 0. and hunger >= .66:
			state = STALK
	if state == STALK and target.is_empty():
		target = choose_food(herd)
		if target.is_empty(): rest(8.)
		elif not target.alive: state = RETURN
	match state:
		STALK:
			var prey := point(target.body)
			move_toward_food(prey,1.25,dt)
			var gap := point(body).distance_to(prey)
			if gap < 6.6 or (target.notice >= .8 and gap < 13.):
				state = CHASE
				chase_time = 0.
			elif target.bolting and gap > 18.:
				rest(12.)
		CHASE:
			chase_time += dt
			move_toward_food(point(target.body),8.6,dt)
			var gap := point(body).distance_to(point(target.body))
			# Contact is measured at the moving muzzle, not a timer or a kill roll.
			var muzzle := point(body)+Vector2.from_angle(-body.rotation.y)*.98
			if gap<1.55 and muzzle.distance_to(point(target.body))<.60:
				target.alive = false
				target.meat = target.body.scale.x * 1.28
				target.state = "倒地"
				target.bolting = false
				target.wary = false
				state = RETURN
				pace = 0.
			elif chase_time >= 6.8 or gap > 24.:
				rest(16.)
		RETURN, FEED:
			var meat := feeding_position()
			var p := point(body)
			var delta := meat-p
			if delta.length() > 1.15:
				move_toward_food(meat-delta.normalized()*.93,1.45,dt)
			elif delta.length() < .72:
				var outward := -delta.normalized() if delta.length()>.01 else Vector2.LEFT
				p += outward*minf(.8*dt,.93-delta.length())
				p.x = minf(p.x,Land.drinking_spot(p.y).x)
				body.position = Vector3(p.x,Land.ground_height(p.x,p.y),p.y)
			if delta.length() <= 1.2:
				body.rotation.y = rotate_toward(body.rotation.y,-delta.angle(),dt*4.)
			var nose := point(body)+Vector2.from_angle(-body.rotation.y)*.98
			if nose.distance_to(meat)<.32 and target.fall >= .98:
				state = FEED
				pace = 0.
				var bite := minf(target.meat,dt*.055)
				target.meat -= bite
				hunger = maxf(0.,hunger-bite)
				if hunger <= .14 or target.meat <= .001: rest(22.)
	crouch = move_toward(crouch,1. if state in [REST,STALK] else 0.,dt*2.5)
	eating = move_toward(eating,1. if state==FEED else 0.,dt*2.8)
	phase += dt*(3.8+pace*1.55)
	body.pose(phase,clampf(pace/8.6,0.,1.),crouch,eating)
