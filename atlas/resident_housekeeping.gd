extends RefCounted
## Cleaning work uses the assigned station, local floor and shift, including
## when its district is unloaded and rebuilt. No separate citizen or clock.
const Linen=preload("res://atlas/linen_pad.gd")
const Reach=preload("res://atlas/citizen_load.gd")
const Meal=preload("res://atlas/resident_meal.gd")
const PALM=Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)
const PAD=Vector3(0.,-.073,.023)
var hand_goals=[Vector3.ZERO,Vector3.ZERO]
var wrist_turn=[.0,.0]
var cloth:Skeleton3D
var angle:=.0
var shift:=.0
var eye_down:=0.
var active:=false
var paused:=0.
var previous:=-INF
var pad_center:=Vector3.ZERO
var miss:=.0
var finish:ShaderMaterial
var broom
var sweeping:=false
var folding
var changing:=false
var window
var airing:=false
var counting:Node3D
var pressure:=.0
var shear:=.0

func stop(gait):
	if not active:return
	active=false
	previous=-INF
	paused=.0
	eye_down=.0
	if cloth:cloth.hide()
	if broom:broom.hide()
	if folding:folding.stop()
	if window:window.stop()
	if counting:counting.stop()
	if finish:
		finish.set_shader_parameter("support",null)
		finish.set_shader_parameter("towel",null)
		finish=null
	if gait:
		gait.work_shift=Vector3.ZERO
		gait.work_bend=Vector3.ZERO
		gait.work_stance=Vector2.ZERO
		for digits in gait.free_curls:digits.close(.0)

func prepare(actor:Node3D,record,gait,t:float,reply):
	active=true
	finish=record.get("table_finish")
	var pause=reply.weight if reply else .0
	if t>previous and t-previous<.2:paused+=(t-previous)*pause
	previous=t
	var time=(t+record.phase-paused)*(1.+.055*sin(record.profile.voice))
	sweeping=record.job.stage==1
	changing=record.job.stage==3
	gait.work_stance=Vector2(.068,.089) if sweeping else Vector2(.038,.047)
	airing=record.job.stage==0
	if record.job.stage==4:
		counting=record.inventory
		counting.prepare(gait,time,hand_goals,reply)
		eye_down=counting.view
		return
	if airing:
		if not window:window=preload("res://atlas/guest_ventilation.gd").new()
		window.prepare(actor,record,gait,t,reply)
		eye_down=.19*window.attention
		return
	if changing:
		if not folding:
			folding=preload("res://atlas/linen_handling.gd").new()
			folding.fit(actor)
		folding.prepare(actor,record,gait,time,hand_goals,reply,t)
		eye_down=.48-.16*folding.raising-.26*pause
		return
	if sweeping:
		if not broom:
			broom=preload("res://atlas/reed_broom.gd").new()
			broom.fit(actor)
		broom.sweep(gait,time)
		eye_down=.60-.36*pause
		return
	var beat=time*3.29+.21*sin(.89*time)+.15*sin(time*1.71)
	var sweep=sin(beat)
	var drive=cos(beat)
	var wide=.164+.031*sin(.92*time)
	var pass_z=.699+.043*sin(2.*beat+.58)+.017*cos(.92*time)
	var top=(record.table_y-actor.position.y)/actor.scale.y
	var zscale=actor.scale.z
	shift=.055*sweep+.012*sin(time*.84)
	angle=-.23*drive+.082*sin(beat*.6)
	pressure=clampf(.46+.44*drive*drive+.079*sweep-.24*pause,.16,1.)
	shear=drive*(1.-pause)
	pad_center=Vector3(.183+wide*sweep,top,-pass_z/zscale)
	hand_goals[0]=Vector3(-.205,top,-.629/zscale)
	hand_goals[1]=pad_center+Vector3.UP*(Linen.HEIGHT-pressure*Linen.COMPRESS)
	wrist_turn[0]=-.12
	wrist_turn[1]=angle
	var press=smoothstep(.64,.76,pass_z)
	var reach=maxf(.0,.99-zscale)
	# A taller frame has less clearance above a fixed worktop. Lower the
	# shoulders before solving reach, without stretching the forearms.
	var drop=.171+.036*press+.079*reach+(.564-top)*(1.48 if top<.564 else .55)
	gait.work_shift=Vector3(shift,-drop,-.124-.026*press-.36*reach)
	gait.work_bend=Vector3(-1.03-.086*press+.042*pause,-.116*sweep-.043*drive,-.032*sweep)
	eye_down=.59-.31*pause

func gaze_target(actor:Node3D,record:Dictionary)->Vector3:
	if counting:return actor.to_global(counting.eye)
	if changing:return actor.to_global(hand_goals[0].lerp(hand_goals[1],.5))
	if sweeping:return actor.to_global(broom.tip)
	if airing:
		if window.attention<.08:return Vector3.INF
		var handles=record.shutter.handles
		return handles[0].global_position.lerp(handles[1].global_position,window.focus_side())
	return actor.to_global(pad_center)

func pose(row:Array,gait,t:float,record:Dictionary={}):
	var actor=row[0]
	var head:Node3D=actor.get_meta("head")
	if counting:
		miss=counting.pose(row,gait,hand_goals,t)
		return
	if airing:
		miss=window.pose(row,record,gait,t,hand_goals)
		return
	if changing:
		miss=folding.pose(row,gait,t,hand_goals)
		return
	if sweeping:
		miss=broom.apply(row,gait,t,hand_goals)
		head.rotation=Vector3(-.72-.093*broom.pressure,-.42*broom.motion+.044,-.052*broom.motion)
		return
	if not cloth:
		cloth=Linen.new()
		cloth.fit(actor)
	cloth.rub(pad_center,angle,t,pressure)
	if finish:
		var palm=actor.to_global(hand_goals[0])
		var pad=cloth.global_position
		var yaw=actor.global_rotation.y
		finish.set_shader_parameter("support",Vector4(palm.x,palm.y,palm.z,yaw+wrist_turn[0]))
		finish.set_shader_parameter("build",Vector2(actor.scale.x,actor.scale.z))
		finish.set_shader_parameter("towel",Vector4(pad.x,pad.y,pad.z,yaw+angle))
	var toward=pad_center-head.position
	head.rotation.x=clampf(atan2(toward.y,Vector2(toward.x,toward.z).length())+.185,-1.21,-.72)+.018*cos(t*4.77)
	head.rotation.y=clampf(-toward.x*.8,-.31,.13)
	head.rotation.z=.031*sin(t*.86)
	miss=.0
	for j in 2:
		var arm=row[4][j]
		var hand=Basis(Vector3.UP,wrist_turn[j])*PALM
		var target=hand_goals[j]-hand*PAD
		Reach.work_reach(arm,target,hand,Vector3((j*2.-1.)*.82,-.14,1.))
		if j==0:gait.free_curls[j].press_flat(.78-.3*pressure)
		else:gait.free_curls[j].press_flat(pressure,shear)
		var skin=Meal.wrist_pose(arm)
		miss=maxf(miss,hand_goals[j].distance_to(skin*PAD))
