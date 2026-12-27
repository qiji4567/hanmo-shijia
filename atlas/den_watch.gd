extends RefCounted
## A visitor disturbs the den only on foot. The last bearing persists just
## long enough for the litter to keep watching after the visitor leaves.
var remaining:=0.
var age:=0.
var bearing:=Vector3.FORWARD
var shelter:=Vector3.FORWARD
var lead:=0

func update(dt:float,observer:Vector3,center:Vector3,pups:Array)->void:
	if pups.is_empty():
		remaining=0.
		return
	if dt<=0.:return
	var ray:=observer-center
	ray.y=0.
	if not ray.is_finite() or ray.length_squared()>pow(10. if remaining>0. else 8.5,2.):
		remaining=maxf(0.,remaining-dt)
		return
	if remaining<=0.:
		age=0.
		lead=0
		var best:=INF
		for i in pups.size():
			var gap:float=pups[i].body.position.distance_squared_to(observer)
			if gap<best:
				best=gap
				lead=i
		if ray.length_squared()>.01:bearing=ray.normalized()
		shelter=bearing
	elif ray.length_squared()>.09:
		bearing=bearing.rotated(Vector3.UP,clampf(bearing.signed_angle_to(ray,Vector3.UP),-dt*2.4,dt*2.4))
	# A family already hiding on the far side must not stay there if the
	# walker circles the den. Let the shelter trail the adult's orientation.
	var turn:=shelter.signed_angle_to(bearing,Vector3.UP)
	if absf(turn)>.10:
		shelter=shelter.rotated(Vector3.UP,clampf(turn,-dt*1.48,dt*1.48))
	remaining=1.45

func post(center:Vector3)->Vector3:
	return center+bearing*1.74+bearing.cross(Vector3.UP)*.62

func refuge(center:Vector3,index:int,count:int,size:float)->Vector3:
	var row:=(index-.5*(count-1))*maxf(.72,1.18*size)
	return center-shelter*(1.15+.18*absf(row))+shelter.cross(Vector3.UP)*row

func delay(index:int,count:int)->float:
	return .115*posmod(index-lead,count)

# The turning adult and returning litter share a narrow path. Steer pups
# past a shoulder rather than through the trunk of a standing animal.
static func avoid(foot:Vector3,goal:Vector3,adults:Array,index:int,count:int,size:float)->Vector3:
	var direction:=foot.direction_to(goal)
	if direction.is_zero_approx():return goal
	var side:=direction.cross(Vector3.UP)
	var space:=.29+.28*size
	var limit:=minf(foot.distance_to(goal),1.14)
	var best:=INF
	var result:=goal
	for member in adults:
		var animal:Node3D=member.body
		if foot.distance_squared_to(animal.position)>5.:continue
		var forward:=animal.basis.x.normalized()
		for along:float in [-.43,0.,.35]:
			var offset:=animal.position+forward*along-foot
			offset.y=0.
			var depth:=offset.dot(direction)
			var width:=offset.dot(side)
			if depth<-.04 or depth>=limit or absf(width)>space or depth>=best:continue
			var sign_side:=-1. if width>0. else 1.
			if absf(width)<.05:sign_side=1. if index*2<count else -1.
			result=foot+direction*maxf(.04,depth*.77)+side*(width+sign_side*(space+.15))
			best=depth
	return result

static func separate(foot:Vector3,candidate:Vector3,adults:Array,size:float)->Vector3:
	var step:=candidate-foot
	var span:=step.length()
	var space:=.23+.22*size
	for member in adults:
		var animal:Node3D=member.body
		if foot.distance_squared_to(animal.position)>2.25:continue
		var from:=animal.position
		from.y=0.
		var forward:=animal.basis.x.normalized()
		var nearest:=Geometry3D.get_closest_point_to_segment(foot,from-forward*.43,from+forward*.35)
		var out:=foot-nearest
		var axis:=out.normalized()
		var slip:=maxf(0.,space-out.length()-axis.dot(step))
		step+=axis*slip
	return foot+step.limit_length(span)
