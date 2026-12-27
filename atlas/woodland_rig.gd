extends Skeleton3D
## Local +X is forward, Y=0 is the hoof plane. Mesh and inverse bind transforms
## are shared in rest space. Each animal has its own pose, stride and markings.
const Model = preload("res://atlas/woodland_skin.gd")
const Coat = preload("res://atlas/woodland_coat.gdshader")
const PELVIS := 0
const RIBS := 1
const NECK := 2
const NAPE := 3
const HEAD := 4
const JAW := 5
const EAR := 6
const TAIL := 8
const LEGS := 10
const JOINTS := 4
const WITHERS := Model.WITHERS

static var meshes := {}
var points := PackedVector3Array()
var skin := Skin.new()
var coat := ShaderMaterial.new()
var animal := MeshInstance3D.new()
var guard:MeshInstance3D
var wolf := false
var offset := 0.
var step := 0.
var blink := 0.
var graze := 0.
var focus := 0.
var gaze := 0.
var yaw_rate := 0.
var pivot := 0.
var foot_yaw := 0.
var last_style := -1
var last_season := -1
var last_wet := -1
var last_ground := Vector2.INF
var hoof_delta := PackedFloat32Array([0.,0.,0.,0.])

func _bone(label:String, parent:int, at:Vector3) -> void:
	var id := add_bone(label)
	if parent >= 0: set_bone_parent(id,parent)
	var local := at - points[parent] if parent >= 0 else at
	set_bone_rest(id,Transform3D(Basis.IDENTITY,local))
	reset_bone_pose(id)
	skin.add_bind(id,Transform3D(Basis.IDENTITY,-at))
	points.append(at)

func build(is_wolf:bool, antlers:bool, phase:float, fawn:bool=false) -> void:
	name = "WoodlandRig"
	wolf = is_wolf
	offset = phase
	step = phase / TAU
	_bone("Pelvis",-1, Vector3(-.43,.73,0) if wolf else Vector3(-.43,.91,0))
	_bone("Ribs",PELVIS,Vector3(.08,.72,0) if wolf else Vector3(.08,.87,0))
	_bone("Neck",RIBS,Vector3(.31,.747,0) if wolf else Vector3(.29,.919,0))
	_bone("Nape",NECK,Vector3(.49,.85,0) if wolf else Vector3(.545,1.25,0))
	_bone("Head",NAPE,Vector3(.60,.985,0) if wolf else Vector3(.665,1.49,0))
	_bone("Mandible",HEAD,points[HEAD]+Vector3(.085,-.065,0))
	for s in [-1.,1.]:
		_bone("EarLeft" if s<0. else "EarRight",HEAD,points[HEAD]+Vector3(.018,.092,.068*s))
	_bone("Tail",PELVIS,Vector3(-.565,.821,0) if wolf else Vector3(-.59,1.017,0))
	_bone("Brush",TAIL,Vector3(-.848,.513,0) if wolf else Vector3(-.69,.96,0))
	for i in 4:
		var hind := i>=2
		var z := -.106 if i%2==0 else .106
		var start := get_bone_count()
		var name_tag := ("Hind" if hind else "Fore") + ("Left" if z<0 else "Right")
		var path := [Vector2(.28,.89),Vector2(.162,.596),Vector2(.30,.354),Vector2(.278,.09)]
		if hind: path = [Vector2(-.434,.938),Vector2(-.275,.641),Vector2(-.515,.37),Vector2(-.463,.09)]
		if wolf:
			path = [Vector2(.26,.75),Vector2(.139,.451),Vector2(.25,.223),Vector2(.248,.073)]
			if hind: path = [Vector2(-.435,.743),Vector2(-.279,.489),Vector2(-.497,.244),Vector2(-.422,.073)]
		for j in JOINTS:
			_bone(name_tag+["Upper","Middle","Lower","Foot"][j],
				start+j-1 if j>0 else PELVIS,Vector3(path[j].x,path[j].y,z))
	# Auxiliary skin joint. Keep the leg and head indices stable for IK and saves.
	_bone("Withers",RIBS,points[NECK])
	assert(get_bone_count()==WITHERS+1)
	coat.shader = Coat
	coat.set_shader_parameter("wolf",wolf)
	coat.set_shader_parameter("variation",sin(phase*7.13))
	animal.name = "Coat"
	animal.skeleton = NodePath("..")
	animal.material_override = coat
	animal.skin = skin
	animal.custom_aabb = AABB(Vector3(-1.5,-.22,-.78),Vector3(3.,2.61,1.56))
	set_appearance(antlers,fawn)
	add_child(animal)

func set_appearance(antlers:bool, fawn:bool=false) -> void:
	var style := (4 if fawn else 3) if wolf else (2 if fawn else int(antlers))
	if last_style==style: return
	last_style = style
	coat.set_shader_parameter("spots",1. if fawn else (.58 if antlers else .74))
	var key := style
	if not meshes.has(key):
		meshes[key] = Model.new().make(points,wolf,key==1,wolf and fawn,not wolf and fawn)
	animal.mesh = meshes[key]
	attach_hair("狼" if wolf else "鹿")

func attach_hair(kind:String) -> void:
	if not guard:
		guard=MeshInstance3D.new()
		guard.name="GuardHair"
		guard.skeleton=NodePath("..")
		guard.skin=skin
		guard.material_override=coat
		guard.custom_aabb=animal.custom_aabb
		guard.visibility_range_end=5.6
		guard.visibility_range_end_margin=.35
		guard.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(guard)
	guard.mesh=preload("res://atlas/guard_hair.gd").shared(animal.mesh,kind)

func muzzle_point() -> Vector3:
	var tip:=Vector3(.963,1.398,0.) if last_style==2 else Vector3(1.033,1.382,0.)
	if wolf:tip=Vector3(.898,.968,0.) if last_style==4 else Vector3(.977,.966,0.)
	return get_bone_global_pose(HEAD)*(tip-points[HEAD])

func weather_coat(season:int, wetness:float) -> void:
	if season!=last_season:
		last_season = season
		coat.set_shader_parameter("winter",[.08,0.,.39,1.][clampi(season,0,3)])
	var wet := roundi(10.*clampf(wetness,0.,1.))
	if wet!=last_wet:
		last_wet = wet
		coat.set_shader_parameter("soaked",wet*.1)

func _pitch(bone:int, angle:float) -> void:
	set_bone_pose_rotation(bone, Quaternion(Vector3.BACK,angle))

func _rotate(bone:int, angles:Vector3) -> void:
	set_bone_pose_rotation(bone, Quaternion.from_euler(angles))

# Lead with the neck, then load the outer pair of feet. The return value
# scales translation while turning so a grazing animal cannot walk sideways.
func steer(direction:Vector3,dt:float,urgent:bool=false,rest:float=0.) -> float:
	if dt<=0.:
		gaze=0.
		yaw_rate=0.
		foot_yaw=0.
		return 1.
	var actor:Node3D=get_parent()
	var valid:=direction.x*direction.x+direction.z*direction.z>.0005
	var delta:=angle_difference(actor.rotation.y,atan2(-direction.z,direction.x)) if valid else 0.
	var desired:=clampf(delta,-.67,.67)*(1.-rest)
	gaze=lerpf(gaze,desired,1.-exp(-dt*(17. if urgent else 9.)))
	var limit:=8.7 if urgent else 2.35
	var request:=clampf(delta*(11. if urgent else 4.6),-limit,limit)*(1.-rest)
	yaw_rate=move_toward(yaw_rate,request,(74. if urgent else 8.2)*dt)
	var arc:=clampf(yaw_rate*dt,-absf(delta),absf(delta))
	if arc*delta<=0.: arc=0.
	actor.rotation.y+=arc
	foot_yaw=arc/dt
	var alignment:=cos(delta-arc)
	# A startled animal can spring off the hind legs before fully aligned.
	return lerpf(.48 if urgent else 0.,1.,smoothstep(.12,.96,alignment))

func pose(elapsed:float, dt:float, speed:float, rest:float, feed:float, alert:float=0., fallen:bool=false,
		height_at:Callable=Callable()) -> void:
	var t := elapsed + offset
	var drift := sin(t*1.42+sin(t*.91))
	var breath := sin(t*(2.01+.11*sin(offset)))
	var scale_y := maxf(.45,get_parent().scale.y)
	var pace := clampf(speed/scale_y,0.,11.)*(1.-rest)
	var blend := 0.
	if height_at.is_valid() and not fallen and rest<1.:
		var position_in_tile:Vector3 = get_parent().position
		var here := Vector2(position_in_tile.x,position_in_tile.z)
		# A freshly streamed animal or a calendar jump has no stride linking
		# it to the previous terrain. Discard the filter's old samples.
		var jump := last_ground.is_finite() and here.distance_squared_to(last_ground)>1.5*1.5
		var reset := dt<=0. or jump or not last_ground.is_finite()
		if jump: pace = 0.
		blend = 1. if reset else 1.-exp(-28.*dt)
		last_ground = here
	else:
		last_ground = Vector2.INF
	var rotating:=absf(foot_yaw)*(1.-rest) if not fallen else 0.
	pivot=smoothstep(.08,.88,rotating)*(1.-smoothstep(.18,1.35,pace))
	var moving := maxf(pivot,smoothstep(0.,.19,pace))
	var run := smoothstep(1.8,4.,pace)
	if dt<=0.:
		graze = feed
		focus = alert
	else:
		graze = move_toward(graze,feed,dt*(3.2 if alert>.1 else 1.25))
		focus = move_toward(focus,alert,dt*5.)
	graze = minf(graze,1.-rest)
	if fallen:
		moving = 0.
		breath = 0.
		rest = 0.
		graze = 0.
		run = 0.
		t = 0.
		drift = 0.
		focus = 0.
	var closure := 1. if fallen else pow(maxf(0.,cos(1.48*t+offset)),88.)
	if absf(closure-blink)>.009:
		blink = closure
		coat.set_shader_parameter("blink",blink)
	var stride := lerpf(.62 + .46*smoothstep(0.,1.8,pace),2.58,run)
	var cadence:=maxf(pace/stride,minf(2.7,rotating*.83))
	step = fposmod(step+dt*minf(3.75,cadence),1.)
	stride=pace/cadence if cadence>.001 else 0.
	var pulse := sin(TAU*step)
	var lift := moving*lerpf(-.018+.015*cos(2.*TAU*step),.004+.066*pulse,run)-.026*rest
	set_bone_pose_position(PELVIS,points[PELVIS]+Vector3.UP*lift)
	set_bone_pose_scale(RIBS,Vector3(1.,1.+.012*breath,1.+.028*breath))
	_pitch(RIBS,.008*breath+.051*run*cos(TAU*step))
	var chew := .5+.5*sin(t*9.+sin(t*1.3))
	var lead:=0. if fallen else gaze*(1.-.62*graze)
	var turn := lead+(.12+.11*focus)*drift*(1.-.73*run)
	if pivot>.01: graze=minf(graze,1.-pivot*.45)
	var head_pitch := .048*drift+.085*focus-.19*run-.16*rest
	var nod := pulse*.051*moving+breath*.019
	if fallen:
		head_pitch = -.49
		nod = 0.
	_rotate(NECK, Vector3(0.,turn*.38,lerpf(head_pitch+nod,-1.15 if wolf else -1.61,graze)-(.28*rest if wolf else 0.)))
	# Half rotation avoids the loss of neck volume from interpolating two
	# opposing matrices when grazing. The mandible still follows the skull.
	set_bone_pose_rotation(WITHERS,Quaternion.IDENTITY.slerp(get_bone_pose_rotation(NECK),.5))
	_rotate(NAPE,Vector3(0.,turn*.37,lerpf(.04*focus,-.27 if wolf else -.55,graze)-.1*rest))
	_rotate(HEAD,Vector3(.027*drift,turn*.25,lerpf(-.09*rest+.4*nod-.039*focus,
		(.23 if wolf else 1.20)+.047*chew+.045*drift,graze)))
	_pitch(JAW,-(.036+.065*chew)*maxf(graze,.7*rest)-run*.143)
	for k in 2:
		var flick := pow(maxf(0.,cos(t*(1.37+.19*k)+3.*k)),18.) if not fallen else 0.
		var side := 1. if k==1 else -1.
		_rotate(EAR+k,Vector3(side*(.19*flick-.16*focus),side*(.52*flick-.14*drift)+lead*.56,.25*flick+.16*run))
	var switch := 0. if fallen else sin(t*9.3)*pow(maxf(0.,cos(t*1.16)),4.)
	_rotate(TAIL,Vector3(0.,.27*switch+.10*drift,-.57*run-.13*focus+.12*switch-(.267 if wolf else .14)*rest))
	_rotate(TAIL+1,Vector3(0.,-.25*switch+.19*drift,-.15*run+.16*switch))
	for i in 4:
		_leg(i,moving,run,lift,rest,stride,fallen,height_at,blend)

func _xy(index:int) -> Vector2:
	return Vector2(points[index].x,points[index].y)

func sole_offset(height_at:Callable,x:float,z:float,rest:float) -> float:
	# Remove the bedding shift before converting from tile to skeleton metres.
	var actor:Node3D=get_parent()
	var at:=actor.transform*Vector3(x+(.026 if wolf else .043),0.,z)
	var ground:float=height_at.call(Vector2(at.x,at.z))
	var dy:float=(ground-actor.position.y)/maxf(.001,actor.scale.y)-(.39 if wolf else .51)*rest
	return clampf(dy,-.055,.11) if is_finite(dy) else 0.

func _leg(i:int,moving:float,run:float,lift:float,rest:float,stride:float,fallen:bool,
		height_at:Callable,blend:float) -> void:
	var base := LEGS+JOINTS*i
	var hind := i>=2
	var a := _xy(base)
	var b := _xy(base+1)
	var c := _xy(base+2)
	var d := _xy(base+3)
	# A four-beat walk turns into a gathered gallop. During stance the
	# contact moves backwards at travel speed. During swing it clears grass.
	var offset_walk:float = [0.,.5,.73,.23][i]
	var offset_run:float = [0.,.14,.61,.76][i]
	var phase := fposmod(step+lerpf(offset_walk,offset_run,run),1.)
	var stance := lerpf(.61,.285,run)
	var u := clampf((phase-stance)/(1.-stance),0.,1.)
	var sweep := .5-minf(1.,phase/stance)+smoothstep(0.,1.,u)
	var air := sin(PI*u)*moving
	var turn_arc:=clampf(foot_yaw*.18,-.45,.45)*pivot*sweep*2.
	var ankle := d+Vector2(stride*stance*moving*sweep+points[base].z*turn_arc,air*(.11+.085*run-.044*pivot)-lift)
	if blend>0.:
		var target:=sole_offset(height_at,ankle.x,points[base+3].z,rest)
		hoof_delta[i] = lerpf(hoof_delta[i],target,blend)
		ankle.y += hoof_delta[i]*(1.-.35*air)
	# A scapula slides over the thorax as the leg swings. Shift its origin
	# before solving the elbow so the planted hoof still aims at the ground.
	if not hind and get_bone_count()>WITHERS:
		var slide:=Vector2((ankle.x-d.x)*.21,.023*air-.011*moving*(1.-air))
		if fallen: slide=Vector2.ZERO
		set_bone_pose_position(base,points[base]-points[PELVIS]+Vector3(slide.x,slide.y,0.))
		a+=slide
	var shin := d-c
	var feather := air*(.42+.24*run)
	shin = shin.rotated(sweep*.60*moving+(.18 if hind else -1.)*feather)
	if fallen:
		ankle += Vector2(.14 if i%2 else -.21,.11)
	if rest>0.:
		ankle = ankle.lerp(Vector2(-.29 if hind else .159,(.39 if wolf else .51)+d.y-.019),rest)
		var fold := (1.23 if hind else -1.42)
		if wolf and not hind:
			# A resting canid lays its forepaws ahead of its chest.
			ankle = ankle.lerp(Vector2(.629+.024*i,.489),rest)
			fold = 1.56
		shin = shin.rotated(fold*rest)
	# Solve the elbow/stifle in the sagittal plane, choosing the anatomical
	# branch for the fore and hind pairs. Clamp at extension without scaling.
	var goal := ankle-shin-a
	var l1 := _xy(base).distance_to(b)
	var l2 := b.distance_to(c)
	var reach := clampf(goal.length(),absf(l1-l2)+.001,l1+l2-.001)
	var arc := acos(clampf((l1*l1+reach*reach-l2*l2)/(2.*l1*reach),-1.,1.))
	var upper := goal.angle()+(arc if hind else -arc)
	var lower := (goal.normalized()*reach-Vector2.from_angle(upper)*l1).angle()
	var r1 := upper-(b-_xy(base)).angle()
	var r2 := lower-(c-b).angle()
	var r3 := shin.angle()-(d-c).angle()
	# Front and hind feet sweep in opposite directions around the pivot.
	var roll:=clampf(turn_arc*d.x/maxf(.4,a.y-d.y),-.21,.21)
	set_bone_pose_rotation(base,Quaternion(Vector3.RIGHT,roll)*Quaternion(Vector3.BACK,r1))
	_pitch(base+1,r2-r1)
	_pitch(base+2,r3-r2)
	_pitch(base+3,-r3-.51*air+(.52 if hind else (0. if wolf else -.63))*rest)
