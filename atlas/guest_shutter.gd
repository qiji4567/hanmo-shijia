extends Node3D
## Architectural dimensions and the contact surfaces are in metres. The
## window frame faces into the room. The sash axes are building +Z and -Z.
const Builder=preload("res://atlas/local_mesh_builder.gd")
const Timber=preload("res://atlas/cart_running_gear.gd")
const Z=-1.19
const OTHER_Z=.79
const Y=1.62
const W=1.64
const H=1.09
const INSET=.318
const STANCE=.563
const THROW=.362
const TRACK=.032
const PULL=.106
const WRAP_RADIUS=.02113
const BRASS=Color("#bc9045")
const ELM=Color("#784329")
const DARK=Color("#482b1e")
const GILT=Color("#b37242")
static var surround:ArrayMesh
static var shutters:Array[ArrayMesh]=[]
static var fittings:Array[ArrayMesh]=[]
static var grips:ArrayMesh
static var flax:StandardMaterial3D
static var mat:ShaderMaterial
static var bronze:StandardMaterial3D
var leaves:Array[MeshInstance3D]=[]
var handles:Array[Marker3D]=[]
var fractions:=Vector2.ZERO
var screen:ShaderMaterial
var wash:SpotLight3D
var staffed:=false
var attendant:=-1
var occupied:=false
var clear_weather:=true
var shelter_requested:=false
var last_request:=-INF
var target:=1.
var last_energy:=-1.
var last_light:=-1.

# The structural wall and the inner finish use the same four rectangles.
static func panels(depth:float,height:float,trim:float=.0,side:float=1.)->Array[Rect2]:
	var rear:=-depth*.5+trim
	var front:=depth*.5-.90-trim
	var z:=Z if side>.0 else OTHER_Z
	return [Rect2(rear,0.,z-W*.5-rear,height),Rect2(z+W*.5,0.,front-z-W*.5,height),
		Rect2(z-W*.5,0.,W,Y-H*.5),Rect2(z-W*.5,Y+H*.5,W,height-Y-H*.5)]

static func pull_offset(side:float)->Vector3:
	return Vector3(-side*(W*.25-.085),-.246,PULL)

static func prepare():
	if surround:return
	mat=ShaderMaterial.new()
	mat.shader=preload("res://atlas/cart_wood.gdshader")
	mat.set_shader_parameter("wood",preload("res://atlas/surfaces/brown_planks_03.jpg"))
	bronze=StandardMaterial3D.new()
	bronze.vertex_color_use_as_albedo=true
	bronze.vertex_color_is_srgb=true
	bronze.metallic=.66
	bronze.roughness=.36
	flax=StandardMaterial3D.new()
	flax.vertex_color_use_as_albedo=true
	flax.vertex_color_is_srgb=true
	flax.roughness=.86
	var cord=Builder.new()
	# Flattened wraps turn over the copper core, covering the full width
	# of the palm. The outer radius follows the finger pads, not the rod.
	var r=WRAP_RADIUS
	for i in 26:
		var y=Vector3.UP*(i-13)*.006
		var tint=Color("#835730").lightened(.064+.032*sin(i*2.81))
		cord.tube(y,y+.0013*Vector3.UP,r-.00056,r,tint.darkened(.19),24)
		cord.tube(y+.0013*Vector3.UP,y+.0048*Vector3.UP,r,r,tint,24)
		cord.tube(y+.0048*Vector3.UP,y+.006*Vector3.UP,r,r-.00056,tint.darkened(.08),24)
	grips=cord.finish()
	var b=Builder.new()
	for s in [-1.,1.]:
		Timber.board(b,Vector3(s*(W*.5+.032),.0,-.163),Vector3(.102,H+.145,.378),ELM)
		Timber.board(b,Vector3(s*(W*.5+.017),.0,-.352),Vector3(.15,H+.19,.038),DARK)
		Timber.board(b,Vector3(.0,s*(H*.5+.039),-.13),Vector3(W+.38,.094,.456),DARK)
		Timber.board(b,Vector3(.0,s*(H*.5+.046),.064),Vector3(2.61,.082,.161),ELM)
		Timber.board(b,Vector3(.0,s*(H*.5+.042),.144),Vector3(2.53,.009,.012),GILT)
		Timber.board(b,Vector3(.0,s*(H*.5+.01),.082),Vector3(2.60,.021,.027),DARK)
		Timber.board(b,Vector3(s*1.241,-H*.5-.10,.073),Vector3(.126,.130,.139),DARK)
	surround=b.finish()
	for side in [-1.,1.]:
		b=Builder.new()
		for s in [-1.,1.]:
			Timber.board(b,Vector3(s*(W*.25-.032),0.,0.),Vector3(.063,H-.004,.061),ELM)
			Timber.board(b,Vector3(.0,s*(H*.5-.037),0.),Vector3(W*.5-.123,.074,.059),ELM)
			Timber.board(b,Vector3(s*(W*.25-.069),0.,.009),Vector3(.016,H-.14,.041),GILT)
			Timber.board(b,Vector3(.0,s*.463,.011),Vector3(W*.5-.125,.017,.042),DARK)
		for j in 5:
			var x=(j-2.)*.112
			Timber.board(b,Vector3(x,0.,.011),Vector3(.017,.921,.028),ELM)
		for j in 3:
			var y=(j-1)*.322
			Timber.board(b,Vector3(.0,y,.017),Vector3(.699,.023,.027),ELM)
		# The double lozenges are raised on the cross rail.
		for k in [-1.,1.]:
			var p=Vector3(k*.168,.0,.034)
			for a in [-1.,1.]:
				for c in [-1.,1.]:
					b.tube(p+Vector3.RIGHT*a*.108,p+Vector3.UP*c*.121,.009,.009,GILT,6)
					b.tube(p+Vector3.RIGHT*a*.078,p+Vector3.UP*c*.087,.006,.006,ELM,6)
		shutters.append(b.finish())
		b=Builder.new()
		var centre=pull_offset(side)
		b.tube(centre-.102*Vector3.UP,centre+.102*Vector3.UP,.016,.016,BRASS,16)
		for sign_y in [-1.,1.]:
			b.tube(centre+Vector3.UP*sign_y*.078,centre+Vector3.UP*sign_y*.084,.022,.022,BRASS.darkened(.16),24)
			var p=centre+Vector3.UP*sign_y*.094
			b.tube(p-Vector3.BACK*.083,p,.014,.014,BRASS,12)
			b.tube(p-Vector3.BACK*.082,p-Vector3.BACK*.068,.036,.030,BRASS.darkened(.32),16)
			b.ellipsoid(p,Vector3(.020,.021,.020),BRASS,12)
			for s in [-1.,1.]:
				b.ellipsoid(p+Vector3(s*.022,0.,-.066),Vector3(.004,.004,.005),DARK,6)
		fittings.append(b.finish())

func piece(parent:Node3D,label:String,shape:Mesh,surface:Material)->MeshInstance3D:
	var model:=MeshInstance3D.new()
	model.mesh=shape
	model.name=label
	model.material_override=surface
	model.visibility_range_end=112.
	parent.add_child(model)
	return model

func fit(parent:Node3D,width:float,side:float=1.):
	prepare()
	parent.add_child(self)
	name="GuestShutter" if side>.0 else "OppositeShutter"
	transform=Transform3D(Basis(Vector3.UP,-side*PI*.5),Vector3(side*(width*.5-INSET),Y,Z if side>.0 else OTHER_Z))
	piece(self,"Mortise",surround,mat)
	var linen:=QuadMesh.new()
	linen.size=Vector2(W*.5-.105,H-.122)
	screen=ShaderMaterial.new()
	screen.shader=preload("res://atlas/guest_screen.gdshader")
	screen.set_shader_parameter("linen",preload("res://atlas/surfaces/ramie.jpg"))
	for j in 2:
		var s=j*2.-1.
		var leaf=piece(self,"Sash%d"%j,shutters[j],mat)
		leaves.append(leaf)
		piece(leaf,"Ramie",linen,screen).position.z=-.009
		piece(leaf,"Bronze",fittings[j],bronze)
		piece(leaf,"Binding",grips,flax).position=pull_offset(s)
		var handle:=Marker3D.new()
		handle.name="Grip"
		handle.position=pull_offset(s)
		leaf.add_child(handle)
		handles.append(handle)
	wash=SpotLight3D.new()
	wash.name="WindowLight"
	wash.visible=false
	wash.position=Vector3(0.,.30,.162)
	wash.basis=Basis.looking_at(Vector3(0.,-.59,1.0),Vector3.UP)
	wash.spot_range=5.9
	wash.spot_angle=64.
	wash.spot_attenuation=1.55
	wash.spot_angle_attenuation=.58
	wash.light_color=Color("#e4efff")
	wash.light_specular=.25
	add_child(wash)
	slide(Vector2.ZERO)

func slide(amount:Vector2):
	fractions=amount.clamp(Vector2.ZERO,Vector2.ONE)
	for j in 2:
		leaves[j].position=Vector3((j*2.-1.)*(W*.25+THROW*fractions[j]),0.,TRACK)

func daylight(sun:float,incidence:float,precip:float,near:float):
	if precip>.45 or sun<.15:
		clear_weather=false
		if sun<.15:shelter_requested=false
	elif precip<.22 and sun>.38:clear_weather=true
	target=1. if clear_weather and not shelter_requested else .0
	var value=sun*(.32+.17*incidence)
	if absf(last_light-value)>.003:
		screen.set_shader_parameter("transmitted",value)
		last_light=value
	var gap=(fractions.x+fractions.y)*.5
	var energy=near*sun*(.21+gap*(.97+.52*incidence))
	if absf(energy-last_energy)>.004 or (energy==.0 and wash.visible):
		wash.visible=energy>.004
		wash.light_energy=energy
		last_energy=energy

func beside(point:Vector3)->bool:
	var p=to_local(point)
	return absf(p.y+Y)<.36 and p.z>.11 and p.z<2.1 and absf(p.x)<1.95

func staff_option(folk,point:Vector3)->String:
	if not staffed or occupied or attendant<0 or not beside(point):return ""
	if last_request<=folk.current_time and last_request+1.8>folk.current_time:return ""
	if folk.conversation_until>folk.current_time and folk.conversation_index==attendant:return ""
	var current=folk.states[attendant]
	if current.status!="当值" or current.action!="开窗通风":return ""
	return "请关窗" if fractions.x>.5 else "请开窗"

func ask_staff(folk,point:Vector3)->String:
	var option=staff_option(folk,point)
	if option.is_empty():return ""
	var reply=folk.talk_to(attendant,point)
	if not reply.available:return ""
	var closing=option=="请关窗"
	var decline=not closing and not clear_weather
	var words="风雨正紧，且等等。" if decline else ("好，这就关。" if closing else "好，这就开。")
	if not decline:
		shelter_requested=closing
		target=.0 if closing else 1.
	last_request=folk.current_time
	folk.conversation_text=words
	folk.conversation_until=folk.current_time+(2.68 if decline else 1.48)
	return "%s　「%s」"%[reply.name,words]
