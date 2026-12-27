extends RefCounted
## Hand-off between a carried pole, the paving and the normal porch routine.
## No inventory lives on the visual basket. Times are seconds after arrival.
const TURN=1.05
const TOUCH=2.49
const FREE=2.83
const END=3.48
const REST=Vector3(-.16,1.38,0.)
const DEPTH=.622
const HALFWIDTH=.59

static func spot(r:Dictionary,ground)->Transform3D:
	# Leave a strip between the adjacent stools. The front basket sits
	# beyond the table; the back one still clears the wall.
	var size:float=r.row[0].scale.y
	var frame:Basis=r.home.basis.orthonormalized()
	var at:Vector3=r.seat+frame*Vector3(.46,0.,.37)
	var front=at+frame.z*HALFWIDTH*size
	var back=at-frame.z*HALFWIDTH*size
	var high:float=ground.height_at(front.x,front.z)
	var low:float=ground.height_at(back.x,back.z)
	at.y=(high+low)*.5+DEPTH*size
	var tilt=-asin(clampf((high-low)/(2.*HALFWIDTH*size),-.15,.15))
	return Transform3D(frame*Basis(Vector3.RIGHT,tilt)*size,at)

static func pole_transform(frame:Transform3D)->Transform3D:
	var axes=frame.basis*Basis(Vector3.UP,PI)
	return Transform3D(axes,frame.origin-axes*REST)

static func prepare(r:Dictionary,ground,arrived:bool):
	var actor:Node3D=r.row[0]
	if r.stage!="porch":
		r.erase("rack")
		r.erase("last_heading")
		return
	if not r.has("rack"):
		r.rack=spot(r,ground)
	if arrived:r.last_heading=actor.rotation.y
	if not r.has("last_heading"):return
	var t:float=r.porch_time
	if t>=END:
		r.erase("last_heading")
		return
	var heading:float=r.home.basis.get_euler().y+PI
	var angle=angle_difference(r.last_heading,heading)
	var u=clampf(t/TURN,0.,1.)
	if u<1. and absf(angle)>.15:
		r.pivot=signf(angle)*u
		r.pivot_arc=absf(angle)
	actor.rotation.y=r.last_heading+angle*smoothstep(.08,.92,u)
	var turn=angle_difference(heading,r.stand.rotation.y+PI)
	actor.rotation.y+=turn*smoothstep(FREE+.16,END,t)
	r.walking=false
	r.sitting=false
	r.eating=false
	r.folding=false
	r.action="转身卸担" if t<TURN else ("屈膝把竹筐放稳" if t<FREE else "松开扁担，起身歇肩")

static func configure(r:Dictionary,body,world:Transform3D)->void:
	body.unload_time=r.porch_time if r.has("last_heading") else -1.
	if body.unload_time>=0.:
		body.rack=world*r.rack
		var t:float=body.unload_time
		body.kneel=.51*smoothstep(1.47,TOUCH,t)*(1.-smoothstep(FREE+.02,END,t))

static func parked(r:Dictionary)->bool:
	return r.has("rack") and (not r.has("last_heading") or r.porch_time>=TOUCH)

static func coarse(r:Dictionary):
	var prop:Node3D=r.load_prop
	if not r.has("rack"):
		prop.transform=Transform3D.IDENTITY
		return
	var goal=r.row[0].transform.affine_inverse()*pole_transform(r.rack)
	var ease=smoothstep(TURN+.18,TOUCH,r.porch_time) if r.has("last_heading") else 1.
	prop.transform=Transform3D.IDENTITY.interpolate_with(goal,ease)
