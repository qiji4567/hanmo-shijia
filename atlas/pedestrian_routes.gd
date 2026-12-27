extends RefCounted
## Route-local right of way. Both the household stream and the main roster
## submit their intended positions before anyone's feet or baskets are posed.
const Jobs=preload("res://atlas/city_jobs.gd")
var plans={}
var sides={}
var previous:=-INF

static func sample(path:Dictionary,metres:float)->Vector2:
	var pts:PackedVector2Array=path.points
	if pts.size()<2:return pts[0]
	var lengths:PackedFloat32Array=path.lengths
	var d=clampf(metres,0.,path.length)
	var j=clampi(lengths.bsearch(d),1,pts.size()-1)
	var point=pts[j-1].lerp(pts[j],clampf((d-lengths[j-1])/maxf(.001,lengths[j]-lengths[j-1]),0.,1.))
	# Round the corner within the width of the existing road. Preserve the
	# original route distances and arrival times at the two doors.
	var c=j if lengths[j]-d<d-lengths[j-1] else j-1
	if c==0 or c==pts.size()-1:return point
	var radius=minf(.91,.45*minf(lengths[c]-lengths[c-1],lengths[c+1]-lengths[c]))
	if radius<.05 or absf(lengths[c]-d)>=radius:return point
	var corner=pts[c]
	var a=corner+corner.direction_to(pts[c-1])*radius
	var b=corner+corner.direction_to(pts[c+1])*radius
	var u=.5+.5*(d-lengths[c])/radius
	return a.lerp(corner,u).lerp(corner.lerp(b,u),u)

static func duty(record:Dictionary,t:float):
	var job:Dictionary=record.job
	var path:Dictionary=record.duty_path
	var length:float=path.length
	var speed=.98+.075*job.duty_index
	var progress=fposmod((t+record.phase)*speed,(length+3.)*2.)
	var step=fposmod(progress,length+3.)
	var returning=progress>=length+3.
	var distance=length-minf(step,length) if returning else minf(step,length)
	var sign_move=-1. if returning else 1.
	var direction=(sample(path,distance+.16)-sample(path,distance-.16)).normalized()*sign_move
	var walking=step<length and length>.01
	var pace=speed*sign_move
	var room=smoothstep(.0,1.05,minf(distance,length-distance))
	return {"position":sample(path,distance),"direction":direction,"walking":walking,
		"ahead":sample(path,distance+1.38*pace),"behind":sample(path,distance-1.38*pace),
		"forward":(sample(path,distance+1.48*pace)-sample(path,distance+1.18*pace)).normalized(),
		"exit":(sample(path,distance+3.92*pace)-sample(path,distance+3.55*pace)).normalized(),
		"room":room,"loaded":job.role=="脚夫","shift":Vector2.ZERO}

func submit(index:int,record:Dictionary,t:float,hour:float):
	if record.job.motion not in ["carry","patrol"]:return
	if Jobs.shift_phase(record.job,hour).status!="当值":return
	plans[index]=duty(record,t)

func build(core:Array,local:Dictionary,t:float,hour:float):
	plans.clear()
	for i in core.size():submit(i,core[i],t,hour)
	for i in local:submit(i,local[i].record,t,hour)
	var dt=t-previous
	previous=t
	if dt<0. or dt>.32:sides.clear()
	var ids=plans.keys()
	ids.sort()
	var nearby={}
	for i in ids.size():
		var a=plans[ids[i]]
		for j in range(i+1,ids.size()):
			var b=plans[ids[j]]
			var delta=a.position-b.position
			if delta.length_squared()>4.9*4.9:continue
			var key=Vector2i(ids[i],ids[j])
			var future=a.ahead-b.ahead
			var gap=minf(delta.length(),future.length()+.34)
			if gap>3.1:continue
			var mass=a.room+b.room
			if mass<.02:continue
			var width=1.08 if a.loaded or b.loaded else .84
			var n:Vector2=sides.get(key,Vector2.ZERO)
			if n.is_zero_approx():
				var da=a.forward if not a.forward.is_zero_approx() else a.direction
				var db=b.forward if not b.forward.is_zero_approx() else b.direction
				# When merging, judge clearance across the outgoing street.
				if a.exit.dot(b.exit)>.82:
					da=a.exit
					db=b.exit
				var track=(da+db).normalized() if da.dot(db)>.45 else (da-db).normalized()
				if track.is_zero_approx():track=da
				n=Vector2(track.y,-track.x)
				var now=n.dot(delta)
				if absf(now)<.10:now=n.dot(a.behind-b.behind)
				if now<-.05:n=-n
			nearby[key]=n
			var pressure=(1.-smoothstep(1.23,3.1,gap))*maxf(.0,width-maxf(.0,delta.dot(n)))
			var movement=n*pressure/maxf(1.,mass)
			a.shift+=movement*a.room
			b.shift-=movement*b.room
	sides=nearby
	for i in ids:
		var route=plans[i]
		route.position+=route.shift.limit_length(.78)

var player:=Vector3.INF
var camera:=Vector3.INF
var detours={}

func watch_walker(foot:Vector3,eye:Vector3):
	player=foot
	camera=eye
	if not player.is_finite():detours.clear()

func pass_player(t:float,ground):
	if not player.is_finite():return
	var here=Vector2(player.x,player.z)
	var lens=Vector2(camera.x,camera.z) if camera.is_finite() else here
	for id in detours.keys():
		if not plans.has(id):detours.erase(id)
	for id in plans:
		var p=plans[id]
		var origin:Vector2=p.position
		var d:Vector2=p.direction
		if not p.walking or d.is_zero_approx() or origin.distance_squared_to(here)>100.:
			detours.erase(id)
			continue
		if absf(ground.height_at(origin.x,origin.y)-player.y)>1.32:continue
		var normal=Vector2(d.y,-d.x)
		# Once a walker has passed the player, keep clear of the actual
		# line of sight until the trailing camera has also gone by.
		var closest=here if here.distance_squared_to(lens)<.0001 else Geometry2D.get_closest_point_to_segment(origin,here,lens)
		var rel=closest-origin
		var along=rel.dot(d)
		var across=rel.dot(normal)
		var span=1.23 if p.loaded else .985
		var nearby=absf(across)<span and along<5.65 and along>-2.05
		if not detours.has(id):
			if not nearby:continue
			var side=-signf(across) if absf(across)>.035 else (1. if id%2 else -1.)
			detours[id]={"side":side,"change":Vector2.ZERO,"time":t-.033}
		var r=detours[id]
		var dt=clampf(t-r.time,0.,.10)
		var previous_shift:Vector2=r.change
		var desired=Vector2.ZERO
		if nearby:
			var weight=1.-smoothstep(.68,5.65 if along>0. else 2.05,absf(along))
			desired=normal*r.side*clampf(span+across*r.side,0.,1.18)*weight
		if t-r.time>.24 or t<r.time:r.change=desired
		else:r.change=previous_shift.move_toward(desired,dt*1.69)
		r.time=t
		p.position+=r.change
		if not nearby and r.change.is_zero_approx():detours.erase(id)
