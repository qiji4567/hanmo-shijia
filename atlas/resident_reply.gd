extends RefCounted
## Local upper-body response to an in-person conversation. Never rotates
## the route, moves the station or advances the clock used for work.
var start:=-INF
var finish:=-INF
var previous:=-INF
var yaw:=0.
var pitch:=0.
var weight:=0.
var eye:=0.
var watching:=false
var shoulder:=0.
var opening:=0.
var speaking:=false
var nod:=0.
var tilt:=0.
var aside:=0.
var transfer:=0.
var inhale:=0.
var lean:=0.
var rounded:=.0
var dental:=.0
var phrase_start:=-INF
var phrase=preload("res://atlas/resident_speech.gd").new()

func say(line:String,voice:int,when:float):
	if when==phrase_start:return
	phrase_start=when
	phrase.prepare(line,voice)

func follow(t:float,until:float,listener:Vector3,actor:Node3D,voice:int,delay:float):
	var dt=clampf(t-previous,0.,.12)
	var active=t<until
	if active and (start==-INF or t>finish+.55 or t<previous):
		start=t
		yaw=0.
		pitch=0.
		dt=0.
	if active:finish=until
	elif finish>t:finish=t
	previous=t
	var from:Vector3=actor.position+Vector3.UP*1.585*actor.scale.y
	var working:bool=actor.has_meta("housekeeping") and actor.get_meta("housekeeping").active
	if working:
		var face=actor.get_meta("head")
		from=actor.transform*(face.position+Vector3.UP*.041)
	var aim=listener+Vector3.UP*1.59-from
	var flat=Vector2(aim.x,aim.z).length()
	var turn=angle_difference(actor.rotation.y,atan2(-aim.x,-aim.z)) if flat>.025 else 0.
	if absf(turn)>2.95 and yaw*turn<0.:turn=-turn
	var up=clampf(atan2(aim.y,maxf(.24,flat)),-.26,.43 if working else .24)
	yaw=move_toward(yaw,clampf(turn,-.92,.92),dt*3.85)
	pitch=move_toward(pitch,up,dt*.93)
	var age=t-start
	var ready=age-delay
	# Acquire the listener just before raising the chin. On release,
	# lead the neck back to the work with a short downward saccade.
	watching=age>=.045 and ready>-.09 and t<finish-.018
	var out=1.-smoothstep(.0,.54,t-finish)
	weight=smoothstep(.01,.53,ready)*out
	eye=clampf((turn-yaw*weight)*1.67,-.88,.88)*smoothstep(.02,.15,age)*out
	shoulder=.255*yaw*weight
	var seconds=ready-.43
	var tempo=1.+.091*sin(voice*3.13+.37)
	var cadence=seconds*tempo
	nod=-.085*exp(-pow((cadence-.14)/.135,2.))+.033*exp(-pow((cadence-.4)/.18,2.))
	var delivered=seconds-maxf(.0,phrase_start-start)
	# Move the eyes first, shift weight across the planted feet, then
	# settle the head as the next phrase starts. No per-syllable bob.
	var sign_side=-1. if voice%2==0 else 1.
	inhale=.0
	aside=.0
	for breath in phrase.breaths:
		var x=delivered-breath.x
		if absf(x)>.9:continue
		inhale+=breath.y*exp(-pow((x-.04)/.27,2.))
		eye-=sign_side*.52*breath.y*exp(-pow((x+.08)/.135,2.))*weight
		aside-=sign_side*.076*breath.y*exp(-pow((x-.06)/.247,2.))
		nod+=breath.y*(.034*exp(-pow((x+.08)/.178,2.))-.082*exp(-pow((x-.245)/.206,2.)))
	eye=clampf(eye,-.93,.93)
	var shift=smoothstep(.33,1.32,cadence)-smoothstep(2.45,3.88,cadence)
	transfer=sign_side*(shift-.33*smoothstep(2.43,3.19,cadence))*weight
	tilt=-transfer*.068+.008*sin(cadence*3.41+voice)
	lean=(.46+.46*sin(cadence*1.65+.42)-.39*inhale)*weight
	shoulder+=.04*transfer
	speaking=delivered>0. and delivered<phrase.duration and active
	var lips:Vector3=phrase.sample(delivered)*smoothstep(.0,.19,finish-t)
	opening=lips.x
	rounded=lips.y
	dental=lips.z

func glance(head:Node3D):
	var target=Vector3(pitch-.027+nod,yaw+aside+.018*transfer,-.037*yaw+tilt)
	head.rotation=head.rotation.lerp(target,weight)
