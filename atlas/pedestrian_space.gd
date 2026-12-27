extends RefCounted
## Clip only the player's proposed displacement. Never move registered people
## away from their stands, saved destinations or time-based routes.
static func gather(folk)->Array:
	var rows=[]
	if folk.village_world!=null:
		for actor in folk.residents.values():
			if actor.is_visible_in_tree():rows.append(actor)
	else:
		for task in folk.street_evening.routines:
			var actor=task.row[0]
			if actor.is_visible_in_tree():rows.append(actor)
	return rows

# Small overlapping discs follow the registered vehicle and the guide.
# All positions use the same district coordinates as the street walkers.
static func traffic_space(origin:Vector3,travel:Vector3,parties:Dictionary)->Array:
	var near=[]
	var reach=travel.length()+4.
	for crew in parties.values():
		if not crew.is_visible_in_tree() or origin.distance_squared_to(crew.position)>reach*reach:continue
		var local:Vector3=crew.position-origin
		if absf(local.y)>1.5:continue
		var driver:Vector3=local+crew.basis*crew.driver.position
		near.append(Vector3(-driver.x,-driver.z,.56))
		if not crew.neck:continue
		var size:float=crew.DONKEY_SCALE if crew.donkey else 1.
		for point in [Vector2(1.04,.37),Vector2(.61,.44),Vector2(.11,.49),Vector2(-.48,.48),Vector2(-1.07,.59),Vector2(-1.53,.66),Vector2(-1.94,.73),Vector2(-2.37,.66)]:
			var delta:Vector3=local+crew.basis.z*size*point.x
			near.append(Vector3(-delta.x,-delta.z,.26+point.y*size))
	return near

static func clip(origin:Vector3,travel:Vector3,people:Array,traffic:Array=[])->Vector3:
	var step=Vector2(travel.x,travel.z)
	var near=traffic.duplicate()
	for actor in people:
		var gap:Vector3=origin-actor.position
		if absf(gap.y)>1.55:continue
		var offset=Vector2(gap.x,gap.z)
		if offset.length_squared()>pow(1.+step.length(),2):continue
		# Take the sleeves and work space into account in front.
		var forward=Vector2(-actor.basis.z.x,-actor.basis.z.z).normalized()
		var radius=.555+.158*smoothstep(.34,.98,forward.dot(offset.normalized()))
		near.append(Vector3(offset.x,offset.y,radius))
	# A sweep catches fast steps. Remove the inward component, retaining
	# sideways input at contact. An overlapping player can always back out.
	for iteration in 3:
		var hit=false
		var limit=1.
		var normal=Vector2.ZERO
		var length2=step.length_squared()
		if length2<.00000001:break
		for item in near:
			var offset=Vector2(item.x,item.y)
			var approach=step.dot(offset)
			if approach>=0.:continue
			var distance=offset.length_squared()-item.z*item.z
			var disc=approach*approach-length2*distance
			if disc<=0.:continue
			var t=maxf(0.,(-approach-sqrt(disc))/length2)
			if t>=limit:continue
			normal=(offset+step*t).normalized()
			limit=t
			hit=true
		if not hit:break
		step=step*limit+step.slide(normal)*(1.-limit)
	return Vector3(step.x,travel.y,step.y)

# Main market lanes have known axes. Offset the displayed trajectory only,
# so appointments, route lengths and the direction of travel stay unchanged.
static func pass_walker(routes:Array,eye:Vector3,t:float,ground):
	# Reserve a single response for a group approaching the same visitor.
	# Keep it with the first speaker until the nod is finished.
	var speaking=false
	for r in routes:
		if r.has("bypass") and r.bypass.get("respond",false) and t-r.bypass.start<2.19:
			speaking=true
			break
	for i in routes.size():
		var r=routes[i]
		if r.row[5] not in ["行商","乡人","脚夫"]:continue
		var actor:Node3D=r.row[0]
		if not actor.visible or r.stage!="duty" or not r.walking or not eye.is_finite():
			r.erase("bypass")
			continue
		var forward=-actor.basis.z.normalized()
		var side=Vector3(forward.z,0.,-forward.x)
		var relative=eye-actor.position
		var along=relative.dot(forward)
		var across=relative.dot(side)
		var close=along<2.83 and along>-2.3 and absf(across)<.88 and absf(relative.y-1.68)<1.
		if not r.has("bypass"):
			if not close:continue
			var edge=-signf(across) if absf(across)>.065 else (1. if i%2 else -1.)
			var respond=not speaking and along>.55 and r.row[5]!="脚夫" and r.salute==""
			speaking=speaking or respond
			r.bypass={"edge":edge,"shift":0.,"time":t-.04,"start":t,"respond":respond}
		var passby:Dictionary=r.bypass
		var dt=clampf(t-passby.time,0.,.12)
		passby.time=t
		var space=0.
		if close:
			var ease=1.-smoothstep(.62,2.8 if along>=0. else 2.25,absf(along))
			space=passby.edge*clampf(.88+across*passby.edge,0.,1.05)*ease
		var change=move_toward(passby.shift,space,1.24*dt)-passby.shift
		passby.shift+=change
		if not close and absf(passby.shift)<.0001:
			r.erase("bypass")
			continue
		var dest=actor.position+side*passby.shift
		dest.y=ground.height_at(dest.x,dest.z)
		actor.position=dest
		if dt>.0001:
			var turn=clampf(atan2(change,.84*dt),-.51,.51)
			actor.rotation.y+=turn*.68
		if passby.respond and r.salute=="" and along>.0 and t-passby.start<2.19:
			var local=actor.basis.inverse()*(eye-dest)
			r.salute="nod"
			r.angle=clampf(atan2(-local.x,-local.z),-.67,.67)
			r.beat=t-passby.start

# The job roster and street households are separate populations. A market
# worker has the same physical presence as a household member on the road.
static func citizens(folk,origin:Vector3,travel:Vector3)->Array:
	var near=[]
	var radius=pow(1.+travel.length(),2.)
	for row in folk.people:
		if row[0].visible and origin.distance_squared_to(row[0].position)<radius:near.append(row[0])
	for visit in folk.local_people.values():
		var actor=visit.figure[0]
		if actor.visible and origin.distance_squared_to(actor.position)<radius:near.append(actor)
	return near
