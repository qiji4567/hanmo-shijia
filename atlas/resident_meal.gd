extends RefCounted
## Keep the wrist attachments on the original roster actor. Both targets
## are specified in actor space, before non-uniform world/body scaling.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const Bowl=preload("res://atlas/meal_bowl.gd")
const Fingers=preload("res://atlas/resident_fingers.gd")
const Reach=preload("res://atlas/citizen_load.gd")
const Wardrobe=preload("res://atlas/wardrobe.gd")
const Head=preload("res://atlas/resident_head.gd")
const REST=Vector3(-.023,-.041,.007)
const PALM=Vector3(0.,-.068,.021)
const HOLD=Vector3(.019,0.,0.)
const EDGE=Vector3(.171,.002,0.)
const PERIOD=5.18
static var spoon_shape:Mesh
static var mouthful:Mesh
static var finish:StandardMaterial3D
var spoon:MeshInstance3D
var grains:MeshInstance3D
var bowl:MeshInstance3D
var plain:Transform3D
var tools=[]
var active=false
var near=false
var bite=0.
var dip=0.
var jaw=0.
var phase=0.
var mouth:Vector3
var lip:Vector3
var angle=0.
var elbow_height=-INF
var pause_at:=INF
var pause_start:=-INF
var elapsed_pause:=0.
var ready_delay:=0.
var downward:=0.

static func build_spoon():
	if spoon_shape:return
	var b=Builder.new()
	var wood=Color("#713825")
	var dark=Color("#421e16")
	var gold=Color("#c2924a")
	b.tube(Vector3(-.063,.0,.0),Vector3(.13,.0,.0),.0085,.0046,wood,12)
	var radius=Fingers.SPOON_RADIUS
	b.tube(Vector3.RIGHT*(-.026),Vector3.RIGHT*.064,radius,radius,wood,16)
	for x in [-.027,-.024,.061,.064]:
		b.tube(Vector3.RIGHT*x,Vector3.RIGHT*(x+.002),radius+.0003,radius+.0003,dark,16)
	b.ellipsoid(Vector3(-.063,0.,0.),Vector3(.009,.008,.008),dark)
	for x in [-.055,-.048,.089,.093]:
		b.tube(Vector3.RIGHT*x,Vector3.RIGHT*(x+.002),.008,.0077,gold,10)
	var rings=[Vector3(.001,-.012,.001),Vector3(.021,-.009,.014),Vector3(.028,-.003,.018),
		Vector3(.028,.002,.018),Vector3(.026,.003,.016),Vector3(.018,-.005,.012),Vector3(.001,-.008,.001)]
	for j in rings.size()-1:
		for h in 24:
			var points=[]
			for k in 4:
				var a=TAU*(h+k%2)/24.
				var r=rings[j+(k>>1)]
				points.append(Vector3(.143+cos(a)*r.x,r.y,sin(a)*r.z))
			var tint=dark if j==3 else wood
			b.tri(points[0],points[1],points[2],tint)
			b.tri(points[2],points[1],points[3],tint)
	spoon_shape=b.finish()
	b=Builder.new()
	for j in 22:
		var a=j*2.39996
		var r=sqrt((j+.2)/22.)
		b.ellipsoid(Vector3(r*cos(a)*.019,.010*(1.-r*r),r*sin(a)*.013),
			Vector3(.005,.003,.003),Color("#dda456").lerp(Color("#fff0bf"),.48+.45*cos(a*2.)),6)
	mouthful=b.finish()
	finish=StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo=true
	finish.albedo_color=Color(.71,.62,.55)
	finish.roughness=.55
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED

func bind(row:Array,profile:Dictionary):
	bowl=row[0].get_meta("meal_bowl")
	plain=bowl.transform
	var index=Head.portrait_index(profile)
	var levels=Head.FACE_LEVELS[index/2]
	var lat=asin((levels.w-.0125)/.1305)
	mouth=Head.profile(lat,-PI*.5,Head.FACIAL_SHAPES[index],levels)
	for arm in row[4]:
		var wrist=arm.get_meta("wrist")
		for part in wrist.get_children():
			if part is MeshInstance3D and part.get_index()!=0 and part!=bowl and part.name not in ["Baton","DutyStaff","值更灯"]:
				tools.append([part,part.visible])

func utensils(right:Node3D):
	if spoon:return
	build_spoon()
	spoon=Wardrobe.mesh_part(right,spoon_shape,finish)
	spoon.name="LacquerSpoon"
	grains=Wardrobe.mesh_part(spoon,mouthful,finish,Vector3(.143,.002,0.))
	grains.name="Millet"

func set_meal(row:Array,holding:bool,close:bool):
	if active!=holding:
		active=holding
		for tool in tools:
			if is_instance_valid(tool[0]):
				if holding:tool[1]=tool[0].visible
				tool[0].visible=tool[1] and not holding
	bowl.visible=holding
	if near==close:return
	near=close
	if near:
		utensils(row[4][1].get_meta("wrist"))
		if not bowl.has_meta("simple_bowl"):
			bowl.set_meta("simple_bowl",[bowl.mesh,bowl.material_override])
		Bowl.prepare(false)
		bowl.mesh=Bowl.models[false]
		bowl.material_override=Bowl.glaze
		spoon.show()
	else:
		pause_at=INF
		pause_start=-INF
		ready_delay=0.
		elapsed_pause=0.
		spoon.hide()
		Bowl.restore(bowl)
		bowl.transform=plain
		Wardrobe.set_motion(row[0].get_node("Head/Face"),&"bite_open",0.)
		for arm in row[4]:
			var hand=arm.get_meta("wrist").get_node_or_null("Knuckles")
			if hand:hand.close(.0)

static func wrist_pose(arm:Node3D):
	return arm.transform*arm.get_meta("elbow").transform*arm.get_meta("wrist").transform

func advance(t:float,profile:Dictionary,addressed:bool):
	var clock=1.+.053*sin(profile.voice+profile.age*.37)
	if t<pause_start:
		pause_at=INF
		pause_start=-INF
		elapsed_pause=0.
		ready_delay=0.
	if not addressed and is_finite(pause_at):
		elapsed_pause+=maxf(t-pause_at,.0)
		pause_at=INF
	phase=fposmod((minf(t,pause_at)-elapsed_pause)*clock,PERIOD)
	if addressed and not is_finite(pause_at):
		pause_start=t
		# Leave the spoon in the bowl or, if the scoop is already leaving,
		# finish the bite first. Resume the same phase after the conversation.
		var late=phase>1.29 and phase<4.75
		var stop=4.75 if late else (PERIOD+1.04 if phase>=4.75 else maxf(phase,1.04))
		pause_at=t+(stop-phase)/clock
		ready_delay=maxf(0.,(3.53-phase)/clock) if late else .0

func pose(row:Array,t:float,profile:Dictionary,gait,reply=null):
	var head=row[0].get_meta("head")
	var left=row[4][0]
	var right=row[4][1]
	var lift=smoothstep(1.25,2.61,phase)
	var away=smoothstep(2.98,4.29,phase)
	var to_lips=lift-away
	bite=smoothstep(2.36,2.60,phase)*(1.-smoothstep(3.0,3.20,phase))
	dip=smoothstep(.41,.94,phase)*(1.-smoothstep(1.24,1.77,phase))
	var munch=smoothstep(3.12,3.47,phase)*(1.-smoothstep(4.55,5.15,phase))
	var chew=munch*(.53+.47*cos(phase*12.1))
	jaw=.71*smoothstep(2.37,2.62,phase)*(1.-smoothstep(2.88,3.16,phase))+.17*chew
	Wardrobe.set_motion(head.get_node("Face"),&"bite_open",jaw)
	var attention=reply.weight if reply else .0
	downward=(.72+.25*dip-.35*to_lips)*(1.-attention)
	head.rotation.x=-.409+.243*to_lips-.076*dip+.043*chew+.016*sin(phase*TAU/PERIOD)
	head.rotation.y=.115-.086*to_lips+.016*sin(t*.97)
	head.rotation.z=-.029-.028*to_lips
	if reply:reply.glance(head)
	# The skull rocks about its attachment under the ears. Resolve that
	# arc before targeting the spoon, including when a reply interrupts.
	head.get_meta("nape").align_head(head)
	lip=head.transform*(mouth+Vector3(0.,-.004*jaw,-.003))
	var forward=Vector3(.61,0.,-.793).normalized()
	var palm=Basis(Vector3.UP.cross(forward),-forward,Vector3.UP)
	var vessel=Basis(Vector3.RIGHT,.045-.078*to_lips)*Basis(Vector3.BACK,-.041+.033*dip)
	var center=Vector3(-.075+.021*to_lips,1.165+.108*to_lips+.007*sin(phase*TAU/PERIOD),-.286-.030*dip-.028*to_lips)
	# Carry the bowl with the trunk and damp the bob of the walking hips.
	center+=gait.body_offset*Vector3(.77,.63,.66)
	var grip=center+vessel*REST
	Reach.reach(left,grip-palm*PALM,palm,Vector3(-.66,-1.,.05))
	bowl.transform=wrist_pose(left).affine_inverse()*Transform3D(vessel,center)
	gait.free_curls[0].close(.24+.14*to_lips)
	# Approach the bowl, pull the spoon through the grain, lift in a small
	# arc, pause at the lip, withdraw empty and let the head settle.
	var stroke=smoothstep(.69,1.63,phase)
	var idle=Vector3(.056,.092,.043)
	var scoop=Vector3(lerpf(.052,-.008,stroke),.009,lerpf(-.018,.015,stroke))
	var axis=Vector3(-.79,-.29,.51).normalized().lerp(Vector3(-.49,.07,.869).normalized(),to_lips).normalized()
	var across=axis.cross(Vector3.UP).normalized()
	var ladle=Basis(axis,across.cross(axis),across)
	var point=center+vessel*idle.lerp(scoop,dip)+axis*.028
	var goal=point.lerp(lip,to_lips)
	var arc=sin(PI*to_lips)
	goal+=Vector3(.041,.016,-.067)*arc
	var grip_right=goal-ladle*(EDGE-HOLD)
	var elbow:Node3D=right.get_meta("elbow")
	var hand=Basis.IDENTITY
	# Orient the fist around the spoon. Each pass updates the hand from the
	# actual forearm direction, without changing the bowl or lip target.
	var forward_hand=across.lerp(ladle.y,.37+.54*to_lips).normalized()
	for j in 4:
		hand=Basis(-axis,-forward_hand,axis.cross(forward_hand))
		Reach.reach(right,grip_right-hand*Fingers.SPOON_GRIP,hand,Vector3(.49,-1.,lerpf(.32,-.18,to_lips)))
		var hinge=right.transform*elbow.position
		var arm=(wrist_pose(right).origin-hinge).normalized()
		var align=arm.slide(axis)
		if align.length_squared()>.001:forward_hand=align.normalized()
		if j==3:
			angle=arm.angle_to(-hand.y)
			elbow_height=hinge.y
	var rotation=hand.inverse()*ladle
	spoon.transform=Transform3D(rotation,Fingers.SPOON_GRIP-rotation*HOLD)
	gait.free_curls[1].hold_spoon()
	var food=smoothstep(1.14,1.49,phase)*(1.-smoothstep(2.71,3.01,phase))
	grains.visible=food>.01
	grains.scale=Vector3.ONE*maxf(.004,food)
