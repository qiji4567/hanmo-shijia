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
const TUCK_START:=[.08,.29,.65,.48]

static var meshes := {}
var points := PackedVector3Array()
var skin := Skin.new()
var coat := ShaderMaterial.new()
var animal := MeshInstance3D.new()
var guard:MeshInstance3D
var wolf := false
var cervid := 0
var offset := 0.
var step := 0.
var backing:=false
var blink := 0.
var graze := 0.
var grinding:=0.
var swallow:=0.
var browse_yaw:=0.
const Browse=preload("res://atlas/browse_blades.gd")
var mouthful:Browse
var bite_gap:=0.
var pursuit_height:=-1.
var pursuit_focus:=0.
var last_speed:=0.
var braking_from:Array[Transform3D]=[]
var braking_time:=0.
var braking_effort:=0.
var breath_phase := 0.
var focus := 0.
var gaze := 0.
# Horizontal bearing of a sound relative to the animal, smoothed separately
# from its travel direction. X is forward, Y is towards its left ear.
var listening:=Vector2.ZERO
var bend:=0.
var counter_swing:=0.
var brush_lag:=0.
var tail_signal:=0.
var tail_tip:=0.
var yaw_rate := 0.
var pivot := 0.
var foot_yaw := 0.
var planted_pads:=PackedVector3Array([Vector3.INF,Vector3.INF,Vector3.INF,Vector3.INF])
var pad_weight:=0.
var pad_release:=1.
var last_style := -1
var litter_age:=-1.
var last_season := -1
var last_wet := -1
var last_wind := Vector2.INF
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

func build(is_wolf:bool, antlers:bool, phase:float, fawn:bool=false, breed:=0) -> void:
	cervid=breed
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
	set_litter_age(0. if style==4 else 1.)
	coat.set_shader_parameter("eye_center",Model.eye_center(wolf,fawn,cervid))
	coat.set_shader_parameter("spots",1. if fawn else (.58 if antlers else .74))
	if cervid!=0:
		coat.set_shader_parameter("cervid",cervid)
		coat.set_shader_parameter("pelt_tone",preload("res://atlas/country_cervids.gd").TINT[cervid])
		if not fawn: coat.set_shader_parameter("spots",0.)
	var key := style+cervid*5
	if not meshes.has(key):
		meshes[key] = Model.new().make(points,wolf,style==1,wolf and fawn,not wolf and fawn,cervid)
	animal.mesh = meshes[key]
	attach_hair("狼" if wolf else ("马鹿" if cervid==2 and style==1 else "鹿"))

# Relative age runs from the spring birth to autumn dispersal. Only the
# individual material changes, so littermates can still share a skinned mesh.
func set_litter_age(age:float)->void:
	var growth:=clampf(age,0.,1.) if last_style==4 else 1.
	if growth==litter_age:return
	litter_age=growth
	coat.set_shader_parameter("puppy_coat",Vector2(1.-smoothstep(.03,.91,growth),1.-smoothstep(.08,.32,growth)))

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

func _head_chain(joint:int) -> Transform3D:
	# Skeleton3D has no updated global pose during initial construction.
	if is_inside_tree():return get_bone_global_pose(joint)
	var pose_in_rig:=get_bone_pose(joint)
	var parent:=get_bone_parent(joint)
	while parent>=0:
		pose_in_rig=get_bone_pose(parent)*pose_in_rig
		parent=get_bone_parent(parent)
	return pose_in_rig

# Centre of the pad or hoof in the rotating foot frame. Used for
# pressure and the ground shadow, including when the toes roll forward.
# Lowest point between the cloven toes. Local ground up in hoof space
# changes as the pastern rotates. Use the support point of the toe ellipse.
func sole_center(up_x:=0.,up_y:=1.) -> Vector3:
	if wolf:return Vector3(.071,-.073,0.)
	var r:=Model.HOOF_RADIUS
	var normal:=Vector3(r.x*up_x,r.y*up_y,0.).normalized()
	return Model.HOOF_CENTER-r*normal

func sole_point(leg:Transform3D)->Vector3:
	return leg*sole_center(leg.basis.x.y,leg.basis.y.y)

func muzzle_point() -> Vector3:
	var tip:=Vector3(.963,1.398,0.) if last_style==2 else Vector3(1.033,1.382,0.)
	if wolf:tip=Vector3(.898,.968,0.) if last_style==4 else Vector3(.977,.966,0.)
	return _head_chain(HEAD)*(tip-points[HEAD])

# Aim the muzzle along the live calf's upper lip. Work in each joint's
# own basis and cap the arc. The ribs, hoof targets and body never move.
func sniff_calf(nose:Vector3,contact:float,weight:float)->void:
	if wolf or weight<=0.:return
	var beat:=fposmod(contact,2.64)
	var approach:=smoothstep(.07,.38,beat)*(1.-smoothstep(1.57,2.34,beat))
	var pulse:=.5+.5*sin(9.5*beat)
	var target:=nose+Vector3(-.066,.137-.071*approach+.016*pulse,.026*sin(3.1*contact))
	for joint:int in [NECK,NAPE,HEAD]:
		var inverse:=_head_chain(joint).affine_inverse()
		var from:Vector3=inverse*muzzle_point()
		var toward:Vector3=inverse*target
		if toward.length_squared()<.01:continue
		var delta:=Quaternion(from.normalized(),toward.normalized())
		var share:=.58 if joint!=HEAD else .82
		var amount:=minf(share,.088/maxf(.001,delta.get_angle()))*weight
		var rotation:=Quaternion.IDENTITY.slerp(delta,amount)
		set_bone_pose_rotation(joint,(get_bone_pose_rotation(joint)*rotation).normalized())
	set_bone_pose_rotation(WITHERS,Quaternion.IDENTITY.slerp(get_bone_pose_rotation(NECK),.5))
	if blink>0.:
		var axes:=_head_chain(HEAD).basis
		coat.set_shader_parameter("head_up",axes.y)
		coat.set_shader_parameter("head_side",axes.z)
	coat.set_shader_parameter("nasal_flare",.0019*weight*approach*pulse)

# Adult wolf. Place the narrow part of the strip between the two lips.
# Mesh X spans the muzzle. Its origin is at ground level after release.
func food_grip() -> Transform3D:
	var skull:=_head_chain(HEAD)
	var upper:=skull*(Vector3(.959,.905,0.)-points[HEAD])
	var lower:=_head_chain(JAW)*(Vector3(.943,.921,0.)-points[JAW])
	var axes:=skull.basis.orthonormalized()
	return Transform3D(Basis(axes.z,axes.y,-axes.x),upper.lerp(lower,.49)-axes.y*.035)

func take_grass(remaining:float)->void:
	if wolf or focus>.12 or graze<.83 or bite_gap>.76:return
	if mouthful==null:
		mouthful=Browse.new()
		add_child(mouthful)
	if not mouthful.visible:
		mouthful.take(bite_gap,offset,remaining)
		carry_grass(0.)

func carry_grass(dt:float)->void:
	var upper:=_head_chain(HEAD)
	var pad:=Vector3(.963,1.398,0.) if last_style==2 else Vector3(1.033,1.382,0.)
	var top:=upper*(pad-Vector3(.031,.037,0.)-points[HEAD])
	var lower:=_head_chain(JAW)*(pad-Vector3(.047,.023,0.)-points[JAW])
	mouthful.follow(upper,top.lerp(lower,.55),dt,bite_gap,last_season)

func pup_lip() -> Vector3:
	return _head_chain(HEAD)*Vector3(.278,-.064,0.)

func weather_coat(season:int, wetness:float, wind:=Vector2.ZERO) -> void:
	if wind!=last_wind:
		last_wind=wind
		coat.set_shader_parameter("coat_wind",wind)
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

func listen(toward:Vector3,dt:float) -> void:
	var aim:=Vector2.ZERO
	if toward.is_finite() and toward.length_squared()>.001:
		var bearing:Vector3=get_parent().basis.orthonormalized().transposed()*toward
		aim=Vector2(bearing.x,-bearing.z).normalized()
	var rate:=13. if aim!=Vector2.ZERO else 4.
	listening=listening.lerp(aim,1.-exp(-dt*rate)) if dt>0. else aim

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
	if rest>=1.:yaw_rate=0.
	var arc:=clampf(yaw_rate*dt,-absf(delta),absf(delta))
	if arc*delta<=0.: arc=0.
	actor.rotation.y+=arc
	foot_yaw=arc/dt
	var alignment:=cos(delta-arc)
	# A startled animal can spring off the hind legs before fully aligned.
	return lerpf(.48 if urgent else 0.,1.,smoothstep(.12,.96,alignment))

# Keep the last planted and airborne paws distinct through deceleration.
# This state belongs to the individual skeleton, never to the shared skin.
func brake_stride()->void:
	if last_speed<.75 or not wolf or last_style==4:return
	braking_from.clear()
	for index in get_bone_count():braking_from.append(get_bone_pose(index))
	braking_effort=smoothstep(.75,6.4,last_speed)
	braking_time=0.

func ease_brake()->void:
	for index in get_bone_count():
		var lag:=.0
		if index>=LEGS and index<WITHERS:
			var leg:=int((index-LEGS)/JOINTS)
			lag=(.036 if leg>=2 else 0.)+.024*(leg%2)
		elif index in [TAIL,TAIL+1]:lag=.074
		var ramp:=smoothstep(lag,.174+lag,braking_time)
		if ramp<1.:set_bone_pose(index,braking_from[index].interpolate_with(get_bone_pose(index),ramp))

# Local +X is forward. Positive yaw turns into -Z, so the upper ribs
# bank about -X while the tail trails outwards. Only the rib chain
# bends. The pelvis and four IK roots stay in their original frame.
func corner(dt:float,pace:float,rest:float,fallen:bool)->void:
	if dt<=0. or fallen or rest>=.99:
		bend=0.
		counter_swing=0.
		brush_lag=0.
		return
	var rate:=foot_yaw
	var weight:=1.-maxf(rest,graze)
	if wolf:weight*=1.-pursuit_focus
	var effort:=tanh(rate*(.19+.042*minf(6.,pace)))*weight
	var response:=15. if last_style==2 else (10. if not wolf and cervid==2 else 12.)
	bend=lerpf(bend,effort,1.-exp(-dt*response))
	counter_swing=lerpf(counter_swing,bend,1.-exp(-dt*9.))
	brush_lag=lerpf(brush_lag,counter_swing,1.-exp(-dt*6.))

func pose(elapsed:float, dt:float, speed:float, rest:float, feed:float, alert:float=0., fallen:bool=false,
		height_at:Callable=Callable(), exertion:=0., meal_y:=-1., grip:=-1.) -> void:
	last_speed=speed
	var brace:=0.
	if not braking_from.is_empty():
		braking_time+=dt
		if dt<=0. or braking_time>=.48 or fallen or speed>1.:
			braking_from.clear()
		else:
			brace=braking_effort*smoothstep(0.,.146,braking_time)*(1.-smoothstep(.16,.48,braking_time))
	var t := elapsed + offset
	var drift := sin(t*1.42+sin(t*.91))
	# Integrate the additional rate so a change in effort never skips a breath.
	breath_phase=fposmod(breath_phase+dt*exertion*7.8,TAU) if dt>0. else 0.
	var breath := sin(t*(2.01+.11*sin(offset))+breath_phase)*(1.+.87*exertion)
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
		if jump:
			pace = 0.
			corner(0.,0.,0.,false)
		blend = 1. if reset else 1.-exp(-28.*dt)
		last_ground = here
	else:
		last_ground = Vector2.INF
	var rotating:=absf(foot_yaw)*(1.-rest) if not fallen else 0.
	pivot=smoothstep(.08,.88,rotating)*(1.-smoothstep(.18,1.35,pace))
	pad_weight=0.
	if wolf and dt>0. and not fallen and rest<=.001 and not height_at.is_valid() and braking_from.is_empty():
		if rotating>.28:pad_release=0.
		else:pad_release=minf(1.,pad_release+dt)
		if pad_release<.46:pad_weight=1.-smoothstep(.4,1.48,pace)
	if pad_weight<=0. and wolf:
		pad_release=1.
		planted_pads.fill(Vector3.INF)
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
		listening=Vector2.ZERO
		breath = 0.
		rest = 0.
		graze = 0.
		run = 0.
		t = 0.
		drift = 0.
		focus = 0.
	coat.set_shader_parameter("nasal_flare",maxf(0.,breath)*.00145)
	# Sleek closure, slower return. The phase varies across animals.
	var phase:=fposmod(1.48*t+offset+.40,TAU)/1.48-.40/1.48
	var closure:=smoothstep(-.111,-.019,phase)*(1.-smoothstep(.027,.18,phase))
	closure=1. if fallen else maxf(closure,.82*rest*(1.-focus))
	if closure!=blink:
		blink = closure
		coat.set_shader_parameter("blink",blink)
	var stride := lerpf(.62 + .46*smoothstep(0.,1.8,pace),2.58,run)
	var cadence:=maxf(pace/stride,minf(2.7,rotating*.83))
	step = fposmod(step+dt*minf(3.75,cadence)*(-1. if backing else 1.),1.)
	stride=pace/cadence if cadence>.001 else 0.
	var pulse := sin(TAU*step)
	var lift := moving*lerpf(-.018+.015*cos(2.*TAU*step),.004+.066*pulse,run)-.026*rest-.083*brace
	set_bone_pose_position(PELVIS,points[PELVIS]+Vector3.UP*lift)
	set_bone_pose_scale(RIBS,Vector3(1.,1.+.012*breath,1.+.028*breath))
	corner(dt,pace,rest,fallen)
	var flex:=bend*(1.-graze)*(1.-rest)
	if wolf:flex*=1.-pursuit_focus
	var bank:=flex*lerpf(.065,.235,smoothstep(.3,4.,pace))
	var curve:=.205*flex
	_rotate(RIBS,Vector3(-bank,curve,.008*breath+.051*run*cos(TAU*step)-.125*brace))
	# Bend the breast down and open the angle below the skull. This puts
	# the lips ahead of the brow instead of driving the forehead into food.
	var reach_food:=smoothstep(.16,.91,graze) if last_style==4 and meal_y>=0. else 0.
	var rock:=-.046*brace
	if brace>0.:set_bone_pose_position(PELVIS,points[PELVIS]+Vector3(rock,lift,0.))
	if reach_food>0.:
		_pitch(RIBS,.008*breath-.32*reach_food)
	var chew := .5+.5*sin(t*9.+sin(t*1.3))
	# Resting cervids grind on one side for a short bout, gather the
	# jaw beneath the muzzle, swallow and pause. Keep the phase local to
	# this animal so a streamed herd never restarts in unison.
	var cud:=0. if wolf or fallen else smoothstep(.46,.93,rest)*(1.-focus)*(1.-moving)
	var sweep:=0.
	grinding=0.
	swallow=0.
	if cud>0.:
		var rate:float=(1.13 if last_style==2 else 1.)*(1.+.075*sin(offset*3.)-.033*cervid)
		var clock:=t*rate
		var stage:=fposmod(clock,7.2)
		var beat:=TAU*(clock*1.21+.051*sin(clock*2.1))
		var side:=1. if fposmod(clock,14.4)<7.2 else -1.
		grinding=cud*smoothstep(.0,.44,stage)*(1.-smoothstep(5.22,5.72,stage))
		swallow=cud*smoothstep(5.72,6.04,stage)*(1.-smoothstep(6.04,6.56,stage))
		sweep=side*grinding*(.23+.77*sin(beat))
		chew=lerpf(chew,.5-.5*cos(beat),cud)
	var lead:=0. if fallen else gaze*(1.-.62*graze)
	# Let the nearer ear track the sound before the animal glances.
	# Keep the feet, body heading and predator's contact target unchanged.
	var rear:=maxf(0.,-listening.x)
	var glance:=focus*listening.y*(.09+.28*smoothstep(-.35,.89,sin(t*3.14)))*(1.-graze)
	if wolf:
		# Keep the last bite aligned with the jaw contact solver. Before
		# the strike, look across the turn rather than along the flank path.
		glance=focus*(1.-pursuit_focus)*(1.-graze)*.62*listening.y
	coat.set_shader_parameter("look_ahead",clampf(.24*lead+.025*drift+.17*glance,-.14,.14))
	var turn := lead+glance+(.12+.11*focus)*drift*(1.-.73*run)
	if meal_y>=0.:turn*=1.-.83*graze
	if pivot>.01: graze=minf(graze,1.-pivot*.45)
	var head_pitch := .048*drift+.085*focus-.19*run-.16*rest
	var nod := pulse*.051*moving+breath*.019+.056*swallow-.012*chew*grinding
	if fallen:
		head_pitch = -.49
		nod = 0.
	_rotate(NECK, Vector3(bank*.39,turn*.38-curve*.52,lerpf(head_pitch+nod,-1.15 if wolf else -1.61,graze)-(.28*rest if wolf else 0.)))
	if not wolf and graze>0. and browse_yaw!=0.:
		set_bone_pose_rotation(NECK,Quaternion(Vector3.UP,browse_yaw*graze)*get_bone_pose_rotation(NECK))
	_rotate(NAPE,Vector3(0.,turn*.37,lerpf(.04*focus,-.27 if wolf else -.55,graze)-.1*rest-.084*swallow))
	_rotate(HEAD,Vector3(.027*drift-.022*sweep+bank*.41,turn*.25,lerpf(-.09*rest+.4*nod-.039*focus,
		(.23 if wolf else 1.20)+.047*chew+.045*drift,graze)+1.145*reach_food))
	if wolf and pursuit_focus>0. and pursuit_height>=0. and not fallen:
		# Follow the moving flank, lowering the jaw further for a calf.
		var joint:=_head_chain(NECK).origin
		var arm:=muzzle_point()-joint
		var desired:=asin(clampf((pursuit_height+.04-joint.y)/maxf(.01,Vector2(arm.x,arm.y).length()),-.99,.99))
		var bow:=clampf(desired-atan2(arm.y,arm.x),-.93,.47)*pursuit_focus
		set_bone_pose_rotation(NECK,get_bone_pose_rotation(NECK)*Quaternion(Vector3.BACK,bow))
	elif not wolf and graze>.8 and height_at.is_valid():
		_reach_grass(height_at, .075+.021*chew)
	elif reach_food>0.:
		# The short juvenile neck cannot reach the soil on straight legs.
		# Sink into the bite before solving all four paws with the new lift.
		var target:=meal_y+.018+.018*chew
		var lip:=pup_lip()
		var lunge:=smoothstep(.8,1.,graze)
		rock=clampf(.565+.18*lunge-lip.x,-.18,.04)*reach_food
		lift-=clampf(lip.y-target,0.,.237)*smoothstep(.61,1.,graze)
		set_bone_pose_position(PELVIS,points[PELVIS]+Vector3(rock,lift,0.))
	elif wolf and meal_y>=0. and graze>.4:
		# Lift the muzzle to the exposed flank, preserving a small tug on
		# each chew. Solve from the current nose instead of a fixed head tilt.
		var origin:=_head_chain(NECK).origin
		var arm:=muzzle_point()-origin
		var radius:=Vector2(arm.x,arm.y).length()
		var dy:=meal_y+.016+.026*chew-origin.y
		var pitch:=asin(clampf(dy/maxf(.01,radius),-.99,.99))-atan2(arm.y,arm.x)
		var arc:=clampf(pitch,-.22,.79)*smoothstep(.4,1.,graze)
		set_bone_pose_rotation(NECK,get_bone_pose_rotation(NECK)*Quaternion(Vector3.BACK,arc))
	# Half rotation avoids the loss of neck volume from interpolating two
	# opposing matrices when grazing. The mandible still follows the skull.
	set_bone_pose_rotation(WITHERS,Quaternion.IDENTITY.slerp(get_bone_pose_rotation(NECK),.5))
	if blink>0.:
		var head_axes:=_head_chain(HEAD).basis
		coat.set_shader_parameter("head_up",head_axes.y)
		coat.set_shader_parameter("head_side",head_axes.z)
	var pant:float=exertion*(1.-graze)*(.123+.043*breath) if not fallen else 0.
	# A running deer flares its nostrils and mostly keeps the lower lip
	# against the muzzle. Wolves keep the wider pant and bite clearance.
	var gap:=run*.143+pant
	if not wolf:
		gap=.014*run+.36*pant
	var opening:float=(.036+.065*chew)*maxf(graze,.7*rest)+gap
	if cud>0.:
		opening=opening*(1.-cud)+(.011+.092*chew)*grinding+.013*swallow
	if wolf and not fallen:opening=maxf(opening,.23*pursuit_focus)
	if grip>=0. and not fallen:
		# Hold a steady bite while turning, then open and ease the jaw shut.
		var let_go:=smoothstep(0.,.072,grip)
		opening=lerpf(.186+.007*chew+.089*let_go,opening,smoothstep(.075,.36,grip))
	bite_gap=chew
	if mouthful!=null and mouthful.visible:
		if fallen or focus>.26 or rest>.2 or run>.12:
			mouthful.hide()
		else:
			opening=maxf(opening,.019+.072*chew)
			sweep=mouthful.side*(1.-chew)*.58
	if cud>0. or (mouthful!=null and mouthful.visible):
		_rotate(JAW,Vector3(-.028*sweep,.058*sweep,-opening))
	else:
		_pitch(JAW,-opening)
	if mouthful!=null and mouthful.visible:carry_grass(dt)
	for k in 2:
		var flick := pow(maxf(0.,cos(t*(1.37+.19*k)+3.*k)),18.) if not fallen else 0.
		var side := 1. if k==1 else -1.
		var near_ear:=maxf(0.,-side*listening.y)
		var swivel:=listening.y*(.18+.52*near_ear)-side*.88*rear
		_rotate(EAR+k,Vector3(side*(.19*flick-.16*focus+.23*rear),side*(.52*flick-.14*drift)+lead*.56+swivel,.25*flick+.16*run+.24*near_ear))
	var switch := 0. if fallen else sin(t*9.3)*pow(maxf(0.,cos(t*1.16)),4.)
	# The raised tail shows the pale underside during an alarm sprint.
	# A roe carries a short stump. The tip follows the base and settles later.
	if not wolf:
		var signal_weight:=smoothstep(.56,2.6,pace)*focus*(1.-rest)
		if fallen or dt<=0.:
			tail_signal=0. if fallen else signal_weight
			tail_tip=tail_signal
		else:
			tail_signal=lerpf(tail_signal,signal_weight,1.-exp(-dt*(13. if signal_weight>tail_signal else 3.6)))
			tail_tip=lerpf(tail_tip,tail_signal,1.-exp(-dt*7.))
	var flag:float=tail_signal*[.98,.18,.43][cervid] if not wolf else 0.
	var curl:float=tail_tip*[.29,.02,.16][cervid] if not wolf else 0.
	var inertia:float=1. if wolf else [1.,.22,.69][cervid]
	_rotate(TAIL,Vector3(0.,.27*switch+.10*drift+.46*counter_swing*inertia,-.57*run-.13*focus+.12*switch-(.267 if wolf else .14)*rest-flag))
	_rotate(TAIL+1,Vector3(0.,-.25*switch+.19*drift+.35*brush_lag*inertia,-.15*run+.16*switch-curl))
	for i in 4:
		_leg(i,moving,run,lift,rest,stride,fallen,height_at,blend,rock)
	if not braking_from.is_empty():ease_brake()

# Preserve the actual stride at contact. The forequarters fold first;
# the neck and brush follow the chest, then lose their angular motion.
func settle_fall(start:Array,progress:float)->void:
	for bone in get_bone_count():
		var delay:=0.
		var tuck:=0.
		if bone>=LEGS and bone<WITHERS:
			var leg:=int((bone-LEGS)/JOINTS)
			var section:=(bone-LEGS)%JOINTS
			var hind:=leg>=2
			delay=(.13 if hind else 0.)+.035*section+.036*(leg%2)
			tuck=[-.31,.67,-.72,.19][section]*(-.8 if hind else 1.)
		elif bone in [NECK,NAPE,HEAD,JAW,EAR,EAR+1]:
			delay=.16 if bone==NECK else .26
			if bone==NAPE:tuck=-.17
		elif bone in [TAIL,TAIL+1]:
			delay=.31
			tuck=.24
		var blend:=smoothstep(delay,.84+delay*.5,progress)
		var from:Transform3D=start[bone]
		var current:=from.interpolate_with(get_bone_pose(bone),blend)
		if tuck!=0.:
			current.basis=current.basis*Basis(Vector3.BACK,tuck*4.*blend*(1.-blend))
		set_bone_pose(bone,current)

# Solve in the neck's sagittal plane. The first adjustment also shifts the
# muzzle along the hillside, so resample there once. Ease off on head lift.
func _reach_grass(height_at:Callable, clearance:float) -> void:
	var actor:Node3D=get_parent()
	var rest_turn:=get_bone_pose_rotation(NECK)
	var pivot_x:=get_bone_global_pose(NECK).origin.x
	var angle:=0.
	var weight:=smoothstep(.8,1.,graze)
	for i in 2:
		var nose:=muzzle_point()
		var at:=actor.transform*nose
		var ground:float=height_at.call(Vector2(at.x,at.z))
		if not is_finite(ground):return
		var error:float=(ground-at.y)/maxf(.001,actor.scale.y)+clearance
		if absf(error)<.002:return
		angle=clampf(angle+error/maxf(.34,nose.x-pivot_x),-.30,.30)
		set_bone_pose_rotation(NECK,rest_turn*Quaternion(Vector3.BACK,angle*weight))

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
		height_at:Callable,blend:float,rock:=0.,lock_stance:=false) -> void:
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
	var tuck:=(.52 if hind else -.63)*rest if not wolf else 0.
	var ankle := d+Vector2(stride*stance*moving*sweep+points[base].z*turn_arc-rock,air*(.11+.085*run-.044*pivot)-lift)
	var lateral:=-turn_arc*d.x
	if pad_weight>0.:
		# Plant in the glade's coordinates, independently for each pad.
		# Lift off into the next step without carrying an old world anchor.
		var actor:Node3D=get_parent()
		var transform_in_glade:=actor.transform
		var local:=Vector3(ankle.x+.022,0.,points[base].z+lateral)
		if phase<=stance and pad_release==0. and not planted_pads[i].is_finite():
			planted_pads[i]=transform_in_glade*local
		if planted_pads[i].is_finite():
			var offset_local:=transform_in_glade.affine_inverse()*planted_pads[i]-local
			offset_local.y=0.
			# Lift each diagonal before withdrawing the offset as the
			# body comes to rest, even when the walk clock has stopped.
			var settle:=clampf((pad_release-(.18 if i==1 or i==2 else 0.))/.24,0.,1.)
			var raised:=sin(PI*settle)*smoothstep(.012,.075,offset_local.length())
			ankle.y+=raised*.048*pad_weight
			var correction:=offset_local.limit_length(.175)*pad_weight*(1.-smoothstep(.0,.57,u))*(1.-smoothstep(.08,.92,settle))
			ankle.x+=correction.x
			lateral+=correction.z
			if u>.57:planted_pads[i]=Vector3.INF
	var shoulder_y:=0.
	if blend>0.:
		var target:=sole_offset(height_at,ankle.x,points[base+3].z,rest)
		if lock_stance:
			if not hind:
				# The shoulder blade can descend along the ribs to extend
				# downhill reach. Keep the upper and lower bone lengths fixed.
				shoulder_y=.61*minf(0.,target)*smoothstep(.004,.061,-target)
			target=maxf(-.074,target-shoulder_y)
		# While a cart passes over a ridge, the hoof stays at its own
		# road height. Filter the swing, never the planted world point.
		var contact_blend:=lerpf(1.,blend,smoothstep(0.,.66,air)) if lock_stance else blend
		hoof_delta[i] = lerpf(hoof_delta[i],target,contact_blend)
		ankle.y += (hoof_delta[i]+shoulder_y)*(1.-.35*air)
	# A scapula slides over the thorax as the leg swings. Shift its origin
	# before solving the elbow so the planted hoof still aims at the ground.
	if not hind:
		var slide:=Vector2((ankle.x-d.x)*.21,.023*air-.011*moving*(1.-air)+shoulder_y)
		if wolf:slide.y+=.061*smoothstep(.54,1.,rest)
		if fallen: slide=Vector2.ZERO
		set_bone_pose_position(base,points[base]-points[PELVIS]+Vector3(slide.x,slide.y,0.))
		a+=slide
	var shin := d-c
	var feather := air*(.42+.24*run)
	shin = shin.rotated(sweep*.60*moving+(.18 if hind else -1.)*feather)
	if fallen:
		ankle += Vector2(.14 if i%2 else -.21,.11)
	if rest>0.:
		var fold := 1.23 if hind else -1.42
		if wolf:
			# Account for both the actor lowering by .39 m and pelvis motion.
			# One forepaw reaches ahead of the other during the transition.
			var reach_t:=smoothstep(.12 if i==1 else 0.,1. if i==1 else .88,rest)
			var lift_paw:=(.013 if hind else .032)*sin(PI*reach_t)
			ankle.x=lerpf(ankle.x,-.29 if hind else .629+.024*i,reach_t)
			ankle.y+=.39*rest+lift_paw
			fold=1.09 if hind else 1.29
		else:
			# Keep one forefoot planted while the other tucks back. Carry
			# pelvis drop and toe roll through the IK target, not the shin.
			var start:float=TUCK_START[i]
			var bend:=smoothstep(start,start+.32,rest)
			ankle.x=lerpf(ankle.x,-.29 if hind else .159,bend)
			var support:=sole_center(sin(tuck),cos(tuck))
			var depth:=-Vector2(support.x,support.y).rotated(tuck).y
			ankle.y+=.51*rest+depth-d.y+(.018 if hind else .037)*sin(PI*bend)
		shin = shin.rotated(fold*rest)
	# Solve the elbow/stifle in the sagittal plane, choosing the anatomical
	# branch for the fore and hind pairs. Clamp at extension without scaling.
	var roll:=clampf(turn_arc*d.x/maxf(.4,a.y-d.y),-.21,.21)
	var flatten:=0.
	if pad_weight>0.:
		# Rotate the leg plane about the shoulder/hip, solving against the
		# full length to the planted paw. Counter-roll the last joint.
		var drop:=a.y-ankle.y
		roll=lerpf(roll,clampf(atan2(-lateral,drop),-.34,.34),pad_weight)
		ankle.y-=drop*(1./cos(roll)-1.)*pad_weight
		flatten=-roll*pad_weight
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
	set_bone_pose_rotation(base,Quaternion(Vector3.RIGHT,roll)*Quaternion(Vector3.BACK,r1))
	_pitch(base+1,r2-r1)
	_pitch(base+2,r3-r2)
	_pitch(base+3,-r3-.51*air+tuck)
	if flatten!=0.:
		set_bone_pose_rotation(base+3,get_bone_pose_rotation(base+3)*Quaternion(Vector3.RIGHT,flatten))
