extends RefCounted
## Freeze positions and previous stride velocities before any animal moves.
## Neighbours share the space still open between them, including through a
## turn in place. World XZ, in metres. Nothing here belongs in a save.
var points:=PackedVector2Array()
var speeds:=PackedVector2Array()
var radii:=PackedFloat32Array()
var nearby:Array[Array]=[]

func sample(animals:Array)->void:
	var count:=animals.size()
	points.resize(count)
	speeds.resize(count)
	radii.resize(count)
	while nearby.size()<count:nearby.append([])
	for i in count:
		nearby[i].clear()
		var a:Dictionary=animals[i]
		radii[i]=0.
		if not a.get("alive",false) or not a.has("body"):continue
		var body:Node3D=a.body
		var v:Vector3=a.get("velocity",Vector3.ZERO)
		points[i]=Vector2(body.position.x,body.position.z)
		speeds[i]=Vector2(v.x,v.z)
		# Enclose the rump and shoulders through any angle of yaw.
		radii[i]=.65*body.scale.y
		for j in i:
			if radii[j]<=0. or points[i].distance_squared_to(points[j])>49.:continue
			nearby[i].append(j)
			nearby[j].append(i)

func steer(i:int,ray:Vector3,speed:float,urgent:bool,mother:int,partner:=-1)->Vector3:
	var wish:=Vector2(ray.x,ray.z)
	var distance:=wish.length()
	if distance<.001:return ray
	var axis:=wish/distance
	# Turn towards the dam's track without ever reversing into danger.
	if urgent and mother>=0 and mother<points.size() and radii[mother]>0.:
		var trail:=points[mother]-points[i]
		var gap:=trail.length()
		if gap>1.8 and gap<14.:
			var pull:=trail/gap
			var lateral:=pull-axis*axis.dot(pull)
			axis=(axis+lateral*.72*smoothstep(1.8,4.5,gap)).normalized()
	var side:=axis.orthogonal()
	var lead:=minf(.48 if urgent else 1.2,distance/maxf(.01,speed))
	var nearest:=INF
	var turn:=0.
	for j:int in nearby[i]:
		if j==partner:continue
		var offset:=points[j]-points[i]
		var closing:=axis*speed-speeds[j]
		var rate:=closing.length_squared()
		if rate<.001 or offset.dot(axis)<0.:continue
		var time:=clampf(offset.dot(closing)/rate,0.,lead)
		if time<=0. or time>=nearest:continue
		var miss:=offset-closing*time
		var width:=radii[i]+radii[j]+.16
		if miss.length_squared()>=width*width:continue
		var cross_track:=miss.dot(side)
		var sign_side:=-1. if cross_track>0. else 1.
		var depth:=maxf(.36,(offset+speeds[j]*time).dot(axis)-width*.47)
		turn=sign_side*minf(1.6,(width-absf(cross_track))/depth)
		nearest=time
	if turn==0. and (not urgent or mother<0):return ray
	var aim:=(axis+side*turn).normalized()*distance
	return Vector3(aim.x,ray.y,aim.y)

# Shorten only the final stride, along the actual post-tree/post-wall
# path. Half of each free gap per actor guarantees their swept discs
# cannot cross even if both simultaneously accelerate towards each other.
func limit_step(i:int,foot:Vector3,step:Vector3)->Vector3:
	var motion:=Vector2(step.x-foot.x,step.z-foot.z)
	var fraction:=1.
	for j:int in nearby[i]:
		var offset:=points[j]-points[i]
		var closing:=offset.dot(motion)
		if closing<=0.:continue
		var gap:=offset.length()
		fraction=minf(fraction,.5*gap*maxf(0.,gap-radii[i]-radii[j])/closing)
	return foot.lerp(step,fraction)
