extends Node3D
## Three pieces of hall equipment stay with the bench when a duty ends.
## The on-duty employee works from both ears of one cup at a time.
const Cup=preload("res://atlas/guest_ear_cup.gd")
const Reach=preload("res://atlas/citizen_load.gd")
const Meal=preload("res://atlas/resident_meal.gd")
const PERIOD=5.62
const ORDER=[1,2,0]
const PALM=Basis(Vector3.LEFT,Vector3.BACK,Vector3.UP)
const SHADOW=[&"cup_a",&"cup_b",&"cup_c"]
var cups:Array[MeshInstance3D]=[]
var seats:Array[Transform3D]=[]
var finish:ShaderMaterial
var current:=-1
var held:=false
var lifting:=.0
var grip:=.0
var view:=.0
var phase:=.0
var hand_frame:Basis
var eye:=Vector3.ZERO
var surface:=.0
var max_bend:=.0

func fit(parent:Node3D,actor:Node3D,record):
	name="HallEquipment"
	parent.add_child(self)
	position=record.work_position
	rotation.y=atan2(-record.facing.x,-record.facing.y)
	scale=actor.scale
	surface=(record.table_y-position.y)/scale.y
	finish=record.get("table_finish")
	if finish:finish.set_shader_parameter("build",Vector2(scale.x,scale.z))
	for i in 3:
		var piece=Cup.make(self,i)
		piece.visibility_range_end=54.
		piece.visibility_range_end_margin=3.
		cups.append(piece)
		seats.append(Transform3D(Basis.IDENTITY,Vector3((i-1)*.314,surface,-.681/scale.z)))
	stop()

func shade(i:int):
	if not finish or not is_inside_tree():return
	var p=cups[i].global_position
	finish.set_shader_parameter(SHADOW[i],Vector4(p.x,p.y,p.z,global_rotation.y))

func stop():
	for i in cups.size():
		cups[i].transform=seats[i]
		shade(i)
	current=-1
	held=false
	grip=.0
	lifting=.0

func prepare(gait,time:float,hands:Array,reply):
	# Derive slot and subframe from the same quotient, including at exact
	# boundaries. Rounding fposmod separately can skip the hand transfer.
	var cycle=time/PERIOD
	var whole=floori(cycle)
	var order=posmod(whole,3)
	var index=ORDER[order]
	if current!=index:
		if current>=0:
			cups[current].transform=seats[current]
			shade(current)
		current=index
	var u=(cycle-whole)*PERIOD
	phase=u
	var pause=reply.weight if reply else .0
	var slot=seats[index].origin
	var prior=seats[ORDER[(order+2)%3]].origin
	var swap=smoothstep(.0,.83,u)
	var cross=prior.lerp(slot,swap)
	var approach=smoothstep(.83,1.07,u)*(1.-smoothstep(5.32,5.62,u))
	var slide=smoothstep(1.07,1.38,u)*(1.-smoothstep(5.01,5.32,u))
	grip=smoothstep(1.38,1.57,u)*(1.-smoothstep(4.82,5.01,u))
	held=u>=1.57 and u<4.82
	lifting=smoothstep(1.61,2.79,u)*(1.-smoothstep(3.67,4.78,u))
	var inspect=smoothstep(2.35,2.92,u)*(1.-smoothstep(3.49,4.13,u))
	var inspect_turn=sin((u-2.73)*4.99+index*.87)*inspect
	var turn=sin(time*1.14)
	var look=reply.shoulder if reply else .0
	var angle=Basis(Vector3.UP,.24*inspect_turn)*Basis(Vector3.RIGHT,.34*inspect)*Basis(Vector3.BACK,inspect_turn*.154)
	var centre=Vector3(.026*turn+.045*inspect_turn,1.076+.065*inspect-.093*pause,-.423-.025*turn+.021*pause)
	var carry=Transform3D(angle,slot.lerp(centre,lifting))
	cups[index].transform=carry
	shade(index)
	# Hover behind the rims while changing places. Slide in at the level
	# of the handles. Both hands close before the base leaves the wood.
	var pickup=cross.lerp(carry.origin,grip)
	var free=1.-approach
	pickup+=Vector3(.0,.142*free-.003*(1.-grip),.097*free)
	hand_frame=angle*PALM
	for j in 2:
		var side=j*2.-1.
		var local=Cup.WRIST
		local.x=side*(local.x+.073*(1.-slide))
		hands[j]=pickup+angle*local
	var low=1.-lifting
	var stretch=maxf(.0,1.-scale.z)
	var drop=.155+(.553-surface)*1.13+stretch*.35
	var reach=absf(cross.x)*low
	gait.work_stance=Vector2(.091,.054)
	gait.work_shift=Vector3(cross.x*.57*low+.012*turn,-.019-low*(drop+.05*reach-.048*free),-.034-low*(.097+.34*stretch-.042*free))
	gait.work_bend=Vector3(-.194-.855*low+.108*free,-cross.x*.43*low+.046*turn+look*.61*lifting,-.32*cross.x*low+.024*inspect_turn)
	# Lead the transfer with the eyes, then let the chest catch up.
	var focus=prior.lerp(slot,smoothstep(.0,.68,u))
	eye=focus.lerp(carry.origin,lifting)+Vector3.UP*.057
	view=.62-.065*lifting

func pose(row:Array,gait,hands:Array,time:float):
	var miss=.0
	max_bend=.0
	for j in 2:
		var arm=row[4][j]
		var pole=Vector3((j*2.-1.)*.89,-.24,1.).lerp(Vector3((j*2.-1.)*.72,-1.,.27),lifting)
		Reach.work_reach(arm,hands[j],hand_frame,pole)
		gait.free_curls[j].cradle_cup(grip)
		var actual=Meal.wrist_pose(arm)
		miss=maxf(miss,hands[j].distance_to(actual.origin))
		var shaft=actual.origin-arm.transform*arm.get_meta("elbow").position
		max_bend=maxf(max_bend,shaft.angle_to(-actual.basis.y))
	var head=row[0].get_meta("head")
	var sight=eye-head.position
	head.rotation.x=clampf(atan2(sight.y,Vector2(sight.x,sight.z).length())+.114,-1.18,-.13)
	# When leaning over the middle cup the line of sight can be almost
	# vertical. A change of millimetres there should not reverse the neck.
	var pivot=sqrt(sight.z*sight.z+.44*sight.y*sight.y+.023)
	head.rotation.y=clampf(atan2(-sight.x,pivot)*.77,-.72,.72)
	head.rotation.z=.018*sin(time*2.32)-.047*lifting*sin(phase*4.52)
	return miss
