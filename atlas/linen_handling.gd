extends RefCounted
const Sheet=preload("res://atlas/guest_linen.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
const Reach=preload("res://atlas/citizen_load.gd")
const Meal=preload("res://atlas/resident_meal.gd")
const PERIOD=5.67
const PALM=Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)
const PAD=Vector3(.0,-.062,.02859)
var linen:Skeleton3D
var held:=false
var raising:=.0
var grip:=.0
var beat:=0.
var rest=[Vector3.ZERO,Vector3.ZERO]
var grab=[Vector3.ZERO,Vector3.ZERO]
var width:=0.
var heading:=0.

func fit(actor:Node3D):
	linen=Sheet.new()
	linen.fit(actor)

func stop():
	linen.hide()
	held=false

func prepare(actor:Node3D,record,gait,time:float,hands:Array,reply,t:float):
	var u=fposmod(time,PERIOD)
	beat=u
	var top=(record.table_y-actor.position.y)/actor.scale.y
	linen.top=top
	linen.lip=-.525/actor.scale.z
	var hold=u>=.48 and u<4.46
	grip=smoothstep(.21,.55,u)*(1.-smoothstep(4.42,4.76,u))
	var lift=smoothstep(.64,1.90,u)*(1.-smoothstep(3.09,4.28,u))
	var toss=smoothstep(1.63,2.11,u)*(1.-smoothstep(2.88,3.54,u))
	var snap=sin((u-1.74)*9.38)*toss
	var trail=smoothstep(2.77,3.38,u)*(1.-smoothstep(3.48,4.33,u))
	raising=lift
	heading=sin(time*.93)*.053
	var bent=1.-lift
	var pause=1.-smoothstep(.0,.36,u)+smoothstep(4.69,5.19,u)
	var low=.166+(.553-top)*.84+maxf(.0,1.-actor.scale.z)*.15
	gait.work_shift=Vector3(.014*sin(time*2.),-.023-(low-.023)*bent-.041*trail+.038*pause,-.034-.086*bent-.042*trail)
	gait.work_bend=Vector3(-.149-.905*bent-.22*trail+.147*pause-.031*snap,heading*.68,.017*sin(time*1.51))
	var folded=.213+.016*bent+.01*snap
	width=folded*2.
	var forward=.638/actor.scale.z
	var drop=Vector3(.0,top+.013,-forward)
	var up=Vector3(.018*sin(time*2.11),1.19+.051*snap,-.469-.033*cos(u*7.13))
	var center=drop.lerp(up,lift)
	center.z-=.125*trail
	# When addressed, let the towel settle closer to the chest. The hands
	# remain attached. The loose edge and breath continue while work pauses.
	var free=smoothstep(.52,.94,lift)
	var answer=reply.weight*free if reply else .0
	var turn=reply.shoulder*.64*free if reply else .0
	gait.work_bend.y+=turn
	center.y-=answer*(.126+.005*sin(t*1.97))
	center.z+=.052*answer
	var relax=.0
	if reply and free>.0:
		var transfer=reply.transfer*free
		var breath=reply.inhale*answer
		relax=transfer*.021
		gait.work_shift+=Vector3(transfer*.030,breath*.006-.008*absf(transfer),-.016*reply.lean*free)
		gait.work_bend+=Vector3(-.043*reply.lean*free+.018*breath,.013*transfer,.028*transfer)
		center+=Vector3(.036*transfer,-.008*absf(transfer)+.009*breath,-.014*reply.lean*free)
	for j in 2:
		var side=j*2.-1.
		rest[j]=Vector3(side*.226,top+.004,-forward)
		if not linen.visible:
			grab[j]=rest[j]
		elif not held:
			grab[j]=linen.points[j*(Sheet.NX-1)]
		var p=center+Vector3(side*folded,side*(.014*cos(time*2.3)*lift+relax),side*(.019*lift*sin(time*2.88)+relax*.55))
		var corner=grab[j]
		if u<1.15:
			var approach=corner.lerp(p,smoothstep(.45,1.15,u))
			approach.y=maxf(approach.y,top+.013)
			p=approach
		elif u>=4.46 and not hold:
			p=corner if not held else p
			p.y=maxf(p.y,top+.013)
		var release=1.-grip
		p+=Vector3(side*.027*release,.068*release,.068*release)
		if absf(turn)>.00001:p=Basis(Vector3.UP,turn)*p
		hands[j]=p
	held=hold

func pose(row:Array,gait,t:float,hands:Array):
	var head=row[0].get_meta("head")
	var center=hands[0].lerp(hands[1],.5)
	var view=center-head.position-Vector3.UP*(.086*raising)
	head.rotation.x=clampf(atan2(view.y,Vector2(view.x,view.z).length())+.176,-1.17,-.12)
	head.rotation.y=-view.x*.66+.077*sin(t*1.83)
	head.rotation.z=.024*cos(t*1.81)
	var miss=.0
	for j in 2:
		var side=j*2.-1.
		var arm=row[4][j]
		var orientation=Basis(Vector3.UP,side*(.125+.20*raising))*Basis(Vector3.RIGHT,-.071-.24*raising)*PALM
		var elbow=Vector3(side*.81,-.41,1.).lerp(Vector3(side*.42,-1.,.38),raising)
		Reach.work_reach(arm,hands[j]-orientation*PAD,orientation,elbow)
		gait.free_curls[j].pinch_linen(grip)
		var palm=Meal.wrist_pose(arm)*PAD
		miss=maxf(miss,palm.distance_to(hands[j]))
		hands[j]=palm
	linen.drape(hands[0] if held else rest[0],hands[1] if held else rest[1],held,t)
	return miss
