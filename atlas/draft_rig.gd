extends "res://atlas/woodland_rig.gd"
## The cart advances along +Z. Build in the same +X sagittal frame as the
## woodland animals so the four coupled leg chains can share the contact solver.
const Equid = preload("res://atlas/draft_skin.gd")
static var shapes := {}
var donkey := false
var time := 0.
var walking := 0.
var dip := 0.
var sleep := 0.
var last_metres := INF

func fit(is_donkey:bool, phase:float) -> void:
	name = "DraftRig"
	donkey = is_donkey
	offset = phase
	rotation.y = -PI*.5
	_bone("Pelvis",-1,Vector3(-.51,1.27,0))
	_bone("Ribs",PELVIS,Vector3(.05,1.22,0))
	_bone("Neck",RIBS,Vector3(.32,1.24,0))
	_bone("Nape",NECK,Vector3(.575,1.61,0) if donkey else Vector3(.608,1.685,0))
	_bone("Head",NAPE,Vector3(.764,1.90,0) if donkey else Vector3(.815,2.035,0))
	_bone("Jaw",HEAD,points[HEAD]+Vector3(.099,-.134,0))
	for s in [-1.,1.]:
		_bone("EarLeft" if s<0. else "EarRight",HEAD,points[HEAD]+Vector3(.048,.117,.084*s))
	_bone("Dock",PELVIS,Vector3(-.751,1.435,0))
	_bone("Switch",TAIL,Vector3(-.963,.87,0))
	for i in 4:
		var hind := i>=2
		var z := -.187 if i%2==0 else .187
		if donkey: z *= .94
		var base := get_bone_count()
		var label := ("Hind" if hind else "Fore")+("Left" if z<0. else "Right")
		var leg := [Vector2(.472,1.255),Vector2(.328,.879),Vector2(.51,.52),Vector2(.47,.156)]
		if hind: leg = [Vector2(-.536,1.326),Vector2(-.31,.942),Vector2(-.626,.55),Vector2(-.547,.156)]
		for k in 4:
			_bone(label+["Upper","Middle","Lower","Foot"][k],base+k-1 if k else PELVIS,
				Vector3(leg[k].x,leg[k].y,z))
	coat.shader = preload("res://atlas/draft_coat.gdshader")
	coat.set_shader_parameter("variation",sin(phase*3.4))
	coat.set_shader_parameter("donkey",donkey)
	animal.name = "Equid"
	animal.skeleton = NodePath("..")
	animal.material_override = coat
	animal.skin = skin
	animal.custom_aabb = AABB(Vector3(-1.45,-.2,-.68),Vector3(3.6,2.95,1.36))
	if not shapes.has(donkey):
		shapes[donkey] = Equid.new().equid(points,donkey)
	animal.mesh = shapes[donkey]
	add_child(animal)
	attach_hair("驴" if donkey else "马")

# The tack is scaled and the skeleton faces across its local frame. Sample
# each moving hoof after both transforms, including the direction of travel.
func sole_offset(height_at:Callable,x:float,z:float,_rest:float) -> float:
	var at:=to_global(Vector3(x+.074,0.,z))
	var y:float=height_at.call(at.x,at.z)
	var delta:=(y-at.y)/maxf(.001,global_basis.y.length())
	return clampf(delta,-.074,.14) if is_finite(delta) else 0.

func pull(dt:float, metres:float, moving:bool, activity:String,road:Callable=Callable()) -> void:
	var drink := activity=="饮水"
	var eating := drink or activity in ["吃草料","嚼草歇脚","卸轭吃草"]
	var rest := activity=="宿歇"
	var snap := dt<=0. or not is_finite(last_metres) or absf(metres-last_metres)>4.
	last_metres = metres
	time += dt
	var t := time+offset
	var weight := 1. if snap else 1.-exp(-dt*8.)
	walking = lerpf(walking,float(moving),weight)
	dip = move_toward(dip,float(eating and not moving),1. if snap else dt*.86)
	sleep = lerpf(sleep,float(rest),weight)
	var down := smoothstep(0.,1.,dip)
	var stride := 1.34 if donkey else 1.46
	step = fposmod(metres/(stride*(.83 if donkey else 1.))+offset/TAU,1.)
	var beat := TAU*step
	var breath := sin(t*1.63+.21*sin(t))
	var lift := walking*(-.038+.023*cos(2.*beat))
	set_bone_pose_position(PELVIS,points[PELVIS]+Vector3.UP*lift)
	set_bone_pose_scale(RIBS,Vector3(1.,1.+.009*breath,1.+.018*breath))
	_pitch(RIBS,(.004*breath+.019*walking*sin(2.*beat))*(1.-down))
	var pan := (.075*sin(t*.9)+.025*sin(t*1.76))*(1.-.75*walking)
	var nod := .061*sin(2.*beat+.4)*walking+.021*breath
	var bite := sin(t*(3.2 if drink else 7.4)+sin(t*.8))
	var browse := -.006*float(drink)+.015*bite+(.006 if not drink else 0.)
	var angle := lerpf(nod-.32*sleep,(-1.77 if donkey else -1.565)+browse,down)
	_rotate(NECK,Vector3(0.,pan*.37,angle))
	_rotate(NAPE,Vector3(0.,pan*.34,lerpf(nod*.26,-.08,down)))
	_rotate(HEAD,Vector3(.028*breath,pan*.29,lerpf(-.075*sleep-nod*.5,.725+.025*bite,down)))
	_pitch(JAW,-down*(.5+.5*bite)*(.021 if drink else .073))
	for i in 2:
		var twitch := pow(maxf(0.,cos(1.15*t+i*2.8)),15.)
		var s := 1. if i==1 else -1.
		_rotate(EAR+i,Vector3(s*(twitch*.23+.13*sleep),s*(.12*breath+.51*twitch),.19*twitch+.22*sleep))
	var fly := pow(maxf(0.,sin(t*1.39)),5.)*sin(t*7.)
	_rotate(TAIL,Vector3(.39*fly+.097*sin(beat)*walking,.14*fly,.072*breath))
	_rotate(TAIL+1,Vector3(.29*fly+.19*sin(beat-.8)*walking,0.,.046*cos(t*2.2)))
	var blend:=0.
	if road.is_valid():
		var here:=Vector2(global_position.x,global_position.z)
		var reset:=snap or not last_ground.is_finite() or here.distance_squared_to(last_ground)>2.25
		blend=1. if reset else 1.-exp(-dt*34.)
		last_ground=here
	for i in 4:
		_leg(i,walking,0.,lift,0.,stride,false,road,blend)
	coat.set_shader_parameter("blink",maxf(.65*sleep,pow(maxf(0.,cos(t*1.35)),105.)))
