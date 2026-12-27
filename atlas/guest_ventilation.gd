extends RefCounted
## A single reach, pull and release for each requested change. The handles
## belong to the room. Re-entering never rewinds the shutters.
const Fingers=preload("res://atlas/resident_fingers.gd")
const Wrist=preload("res://atlas/resident_meal.gd")
const Reach=preload("res://atlas/citizen_load.gd")
const DURATION=4.93
var time:=DURATION
var previous:=-INF
var start:=Vector2.ZERO
var result:=Vector2.ZERO
var grasp:=Vector2.ZERO
var reach:=Vector2.ZERO
var attention:=.0
var shift:=.0
var active:=false
var held:=false
var sway:=.0
var leading:=0
var tempo:=1.
var delay:=.0
var span:=.26
var weight:=.0
var glance:=.0
var release:=.0

func set_rhythm(record,manual:bool):
	# The response to an explicit player action starts immediately.
	# Shifts and weather can start several workers on the same frame.
	leading=0
	delay=.0
	span=.26
	tempo=1.
	if manual or not record.has("profile"):return
	var person=record.profile
	var preference=hash([person.name,person.age,person.voice,"窗闩"])
	var seed=(preference%433)/433.
	var opposite=record.get("opposite",false)
	tempo=1.042-.057*seed-.013*smoothstep(42.,75.,person.age)
	span=.181+.126*(preference%239)/239.
	leading=int(preference%5==0)
	delay=(.47+.12*seed if opposite else .074*seed)

func focus_side()->float:
	var shift_attention=smoothstep(1.22,2.76,time)
	return shift_attention if leading==0 else 1.-shift_attention

func stop():
	active=false
	held=false
	time=DURATION
	previous=-INF
	grasp=Vector2.ZERO
	reach=Vector2.ZERO

func prepare(actor:Node3D,record,gait,t:float,reply,manual:float=-1.):
	var window=record.shutter
	var pause=reply.weight if reply else .0
	var delta=clampf(t-previous,.0,.12) if is_finite(previous) else .0
	previous=t
	var desired=Vector2.ONE*(manual if manual>=.0 else window.target)
	if not active and not window.fractions.is_equal_approx(desired):
		active=true
		set_rhythm(record,manual>=.0)
		time=-delay
		start=window.fractions
		result=desired
	if active:
		time=minf(DURATION,time+delta*(1.-pause)*tempo)
		active=time<DURATION
		var travel=Vector2.ZERO
		for j in 2:
			var lag=span if j!=leading else .0
			var phase=time-.44*lag
			travel[j]=smoothstep(1.41+lag,2.91+lag,time)
			reach[j]=smoothstep(.132,1.06,phase)*(1.-smoothstep(3.66,4.77,phase))
			grasp[j]=smoothstep(.91,1.24,phase)*(1.-smoothstep(3.32,3.67,phase))
		window.slide(start+(result-start)*travel)
	window.occupied=active
	held=grasp.x>.999 and grasp.y>.999
	attention=smoothstep(.0,.64,time)*(1.-smoothstep(2.71,3.52,time))
	shift=smoothstep(.02,.86,time)*(1.-smoothstep(3.49,4.87,time))
	glance=1.-2.*focus_side()
	release=smoothstep(3.19,3.96,time)*(1.-smoothstep(3.96,4.90,time))
	weight=cos((time-.96)*1.91)*(1. if leading==0 else -1.)
	sway=.010*sin(t*1.63+record.phase)+.0038*sin(t*.91+record.phase*.56)
	gait.work_stance=Vector2(.051,.077)
	gait.work_shift=Vector3(sway-.023*shift*weight,-.022-.017*shift+.007*release,-.046*shift+.006*release)
	gait.work_bend=Vector3(-.056-.082*shift+.034*release,.067*shift*weight,sway*1.24+.029*weight*shift)

func pose(row:Array,record,gait,t:float,hands:Array):
	var window=record.shutter
	var actor:Node3D=row[0]
	var head:Node3D=actor.get_meta("head")
	var view=(1.-attention)*(.10+.23*sin(t*.81+record.phase))
	head.rotation=Vector3(-.071-.297*attention+.035*sin(t*1.87)+.087*release,view+.154*attention*glance,-.033*attention*glance+.011*cos(t*.89))
	var miss=.0
	for j in 2:
		var side=2.*j-1.
		var arm:Node3D=row[4][j]
		var handle=actor.to_local(window.handles[j].global_position)
		var height=reach[j]
		var along=-side*Vector3.UP
		var back=Vector3(lerpf(.24,-.79,window.fractions[j])*side,.0,1.).normalized()
		var closed=Basis(along,back,along.cross(back))
		var rest=Basis(Vector3.UP,side*.91)*Basis(Vector3.RIGHT,.12)
		var palm=rest.slerp(closed,height)
		var low=Vector3(side*(.225+.008*sin(t*.85)),.727+.012*side,-.121+sway)
		var goal=low.lerp(handle,height)
		# Lift the hand before reaching forward so the fingers clear the sill.
		var arc=height*(1.-height)*4.
		goal+=Vector3(side*.057,.106,.086)*arc
		hands[j]=goal
		Reach.work_reach(arm,goal-palm*Fingers.GRIP,palm,Vector3(side*.61,-1.,.51))
		gait.free_curls[j].close(.16*(1.-height)+grasp[j])
		if grasp[j]>.999:
			miss=maxf(miss,handle.distance_to(Wrist.wrist_pose(arm)*Fingers.GRIP))
	return miss
