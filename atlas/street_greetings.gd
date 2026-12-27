extends RefCounted
## Match passers once. Store only route indices so visits can be released.
const DISTANCE_SQ := 4.2*4.2
const DURATION := 2.2

# Lateral clearance on the east-west market lanes only. Resolve from the
# schedule's centre lines, not last frame's offsets, so the result never
# oscillates. Route time, destinations and household navigation stay intact.
static func give_way(routes:Array,ground):
	var traders:Array[int]=[]
	for i in routes.size():
		var r:Dictionary=routes[i]
		if r.stage=="duty" and r.row[5]=="行商" and r.row[0].visible:
			traders.append(i)
	for i in traders:
		var r:Dictionary=routes[i]
		var a:Node3D=r.row[0]
		var offset:=0.
		for j in traders:
			if j==i:continue
			var gap:Vector3=r.position-routes[j].position
			if absf(gap.x)>3. or absf(gap.z)>=.86:continue
			var side:=signf(gap.z) if absf(gap.z)>.001 else (1. if i<j else -1.)
			var space:=(.86-absf(gap.z))*.5
			var fade:=1.-smoothstep(.55,3.,absf(gap.x))
			offset+=side*space*fade
		if absf(offset)>.00001:
			var pos:Vector3=r.position
			pos.z+=clampf(offset,-.44,.44)
			pos.y=ground.height_at(pos.x,pos.z)
			a.position=pos

static func update(routes:Array,t:float,eye:Vector3):
	var eligible:Array[int]=[]
	for i in routes.size():
		var r:Dictionary=routes[i]
		r.salute=""
		if r.get("met",-100.)>t:r.erase("met")
		if r.stage!="duty" or not r.walking or r.row[5] not in ["行商","乡人"]:continue
		var actor:Node3D=r.row[0]
		if not actor.visible or actor.position.distance_squared_to(eye)>31.*31.:continue
		eligible.append(i)
	for i in eligible:
		var r:Dictionary=routes[i]
		var a:Node3D=r.row[0]
		if r.row[5]!="行商" or t-r.get("met",-100.)<9.:continue
		var best:=-1
		var near:=DISTANCE_SQ
		for j in eligible:
			if i==j or t-routes[j].get("met",-100.)<9.:continue
			var b:Node3D=routes[j].row[0]
			var delta:=b.position-a.position
			if delta.length_squared()>=near or delta.length_squared()<1.44:continue
			if a.basis.z.dot(delta)>-.9 or b.basis.z.dot(delta)<.9:continue
			near=delta.length_squared()
			best=j
		if best<0:continue
		r.partner=best
		r.met=t
		r.initiates=true
		routes[best].partner=i
		routes[best].met=t
		routes[best].initiates=false
	for i in eligible:
		var r:Dictionary=routes[i]
		var elapsed:float=t-r.get("met",-100.)
		if elapsed>=DURATION or r.partner not in eligible:continue
		var a:Node3D=r.row[0]
		var b:Node3D=routes[r.partner].row[0]
		var relative:=a.basis.inverse()*(b.position-a.position)
		if relative.z>.24:continue
		r.salute="greet" if r.initiates else "nod"
		r.angle=clampf(atan2(-relative.x,-relative.z),-.76,.76)
		r.beat=elapsed
