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
			if r.get("walking",false) and routes[j].get("walking",false) and r.get("lane_velocity",Vector3.ZERO).dot(routes[j].get("lane_velocity",Vector3.ZERO))<0.:continue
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
	crossing(routes,ground)

# An eastbound trader and a northbound villager meet at a moving point.
# Measure the miss distance perpendicular to their relative velocity.
# Both can step sideways while keeping their scheduled forward progress.
static func crossing(routes:Array,ground):
	var walkers=[]
	for r in routes:
		if r.stage!="duty" or not r.get("walking",false) or not r.row[0].visible:continue
		if r.row[5] not in ["行商","乡人","脚夫"]:continue
		var speed:Vector3=r.get("lane_velocity",Vector3.ZERO)
		if speed.length_squared()<.1:continue
		var side=Vector3(speed.z,0.,-speed.x).normalized()
		walkers.append({"r":r,"v":speed,"side":side,"shift":0.,"rate":0.})
	for i in walkers.size():
		var a=walkers[i]
		for j in range(i+1,walkers.size()):
			var b=walkers[j]
			if a.v.dot(b.v)>.01:continue
			var delta:Vector3=a.r.position-b.r.position
			if delta.length_squared()>12.25:continue
			var rel:Vector3=a.v-b.v
			var axis=rel.normalized()
			var along=delta.dot(axis)
			if absf(along)>=3.4:continue
			var normal=Vector3(axis.z,0.,-axis.x)
			var miss=normal.dot(delta)
			var width=1.03 if "脚夫" in [a.r.row[5],b.r.row[5]] else .86
			if absf(miss)>=width:continue
			var ax:float=a.side.dot(normal)
			var bx:float=b.side.dot(normal)
			# In a head-on tie both bear right. A small tolerance absorbs
			# rounding when the schedule is sampled at different frame rates.
			var span=(width*(signf(miss) if absf(miss)>.002 else -1.)-miss)/(ax*ax+bx*bx)
			var u=clampf((absf(along)-.64)/2.76,0.,1.)
			var step=span*(1.-smoothstep(0.,1.,u))
			var rate=-span*6.*u*(1.-u)*signf(along)*rel.length()/2.76
			a.shift+=ax*step
			b.shift-=bx*step
			a.rate+=ax*rate
			b.rate-=bx*rate
	for w in walkers:
		if absf(w.shift)<.00001:continue
		var actor:Node3D=w.r.row[0]
		var pos:Vector3=actor.position+w.side*clampf(w.shift,-.87,.87)
		pos.y=ground.height_at(pos.x,pos.z)
		actor.position=pos
		actor.rotation.y+=clampf(atan2(w.rate,w.v.length()),-.6,.6)*.74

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
