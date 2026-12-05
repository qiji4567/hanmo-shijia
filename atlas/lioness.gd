extends Node3D

const Builder = preload("res://atlas/local_mesh_builder.gd")
const TAWNY := Color("#ad804c")
const PALE := Color("#d9bd8f")
const IVORY := Color("#e7d2af")
const CHARCOAL := Color("#382c25")
const SHOULDER := Vector3(.415,.81,0)
const SKULL := Vector3(.284,.151,0)

var trunk := Node3D.new()
var neck: Node3D
var head: Node3D
var jaw: Node3D
var tail: Node3D
var tail_tip: Node3D
var arms: Array[Node3D] = []
var shins: Array[Node3D] = []
var paws: Array[Node3D] = []
var pelt := StandardMaterial3D.new()

func part(parent: Node3D, builder: Builder, at := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = builder.finish()
	node.material_override = pelt
	node.position = at
	parent.add_child(node)
	return node

# A continuous coat gradient along the belly, with shared vertex normals
# across the rings at the short-haired flank and shoulders.
func fur_loft(mesh: Builder, sections: Array, upper: Color, lower: Color, sides: int) -> void:
	for i in range(sections.size()-1):
		for j in sides:
			for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var ring: Vector4 = sections[i+corner.x]
				var angle := posmod(j+corner.y,sides)*TAU/sides
				var tint := lower.lerp(upper,smoothstep(-.97,-.25,cos(angle)))
				mesh.surface.set_color(tint)
				mesh.surface.add_vertex(Vector3(ring.x,ring.y+cos(angle)*ring.z,sin(angle)*ring.w))

func _ready() -> void:
	pelt.vertex_color_use_as_albedo = true
	pelt.vertex_color_is_srgb = true
	pelt.cull_mode = BaseMaterial3D.CULL_DISABLED
	pelt.roughness = .96
	pelt.metallic_specular = .11
	add_child(trunk)
	var body := Builder.new()
	fur_loft(body,[Vector4(-.81,.74,.036,.025), Vector4(-.75,.73,.13,.12),
		Vector4(-.61,.735,.215,.182), Vector4(-.47,.73,.22,.19),
		Vector4(-.28,.735,.17,.145), Vector4(-.08,.709,.184,.158),
		Vector4(.12,.70,.224,.194), Vector4(.31,.717,.255,.213),
		Vector4(.44,.753,.249,.20), Vector4(.53,.79,.19,.166),
		Vector4(.58,.814,.132,.12)],TAWNY,PALE,24)
	part(trunk,body)
	make_head()
	make_tail()
	for hind in [false,true]:
		for side: float in [-1.,1.]:
			make_leg(hind,side)
	pose(0.,0.,0.,0.)

func make_head() -> void:
	var collar := Builder.new()
	fur_loft(collar,[Vector4(-.10,-.028,.184,.164),Vector4(.01,0,.189,.16),
		Vector4(.13,.06,.17,.145),Vector4(.25,.105,.144,.135),
		Vector4(.31,.13,.119,.121)],TAWNY,PALE,20)
	neck = part(trunk,collar,SHOULDER)
	var face := Builder.new()
	fur_loft(face,[Vector4(-.144,-.014,.088,.11),Vector4(-.09,.014,.15,.144),
		Vector4(.00,.021,.158,.151),Vector4(.081,.027,.15,.145),
		Vector4(.146,.018,.128,.125),Vector4(.205,.002,.091,.101),
		Vector4(.273,-.014,.065,.089),Vector4(.306,-.026,.045,.071)],TAWNY,PALE,22)
	face.ellipsoid(Vector3(.30,.002,0),Vector3(.040,.033,.067),CHARCOAL,12)
	for side: float in [-1.,1.]:
		# Rounded ear with tan rim, black reverse and pale inner hairs.
		var ear := Vector3(-.062,.146,.112*side)
		face.ellipsoid(ear,Vector3(.040,.064,.058),TAWNY,14)
		face.ellipsoid(ear+Vector3(-.018,.012,0),Vector3(.026,.050,.050),CHARCOAL,14)
		face.ellipsoid(ear+Vector3(.028,.014,0),Vector3(.012,.040,.043),Color("#b5a18c"),12)
		face.ellipsoid(Vector3(.048,-.021,.109*side),Vector3(.119,.097,.049),TAWNY,16)
		face.ellipsoid(Vector3(.11,.049,.139*side),Vector3(.036,.019,.013),Color("#453421"),14)
		face.ellipsoid(Vector3(.117,.052,.149*side),Vector3(.022,.012,.007),Color("#c8994b"),12)
		face.ellipsoid(Vector3(.12,.053,.156*side),Vector3(.007,.009,.004),CHARCOAL,8)
		face.ellipsoid(Vector3(.099,.077,.130*side),Vector3(.047,.017,.014),TAWNY,12)
		face.ellipsoid(Vector3(.12,.032,.14*side),Vector3(.027,.007,.009),PALE,10)
		var cushion := Vector3(.25,-.046,.063*side)
		face.ellipsoid(cushion,Vector3(.077,.053,.061),IVORY,16)
		for j in 6:
			var follicle := cushion+Vector3((j%3-1)*.017, (.5-floorf(j/3.))*.015, (.051-.003*absi(j%3-1))*side)
			face.ellipsoid(follicle,Vector3(.003,.003,.003),CHARCOAL,5)
			if j<3:
				var bend := follicle+Vector3(-.011, .006+.002*j, .052*side)
				face.tube(follicle,bend,.0018,.0011,IVORY,4)
				face.tube(bend,bend+Vector3(-.022,-.008-.006*j,.042*side),.0011,.0004,IVORY,4)
	head = part(neck,face,SKULL)
	var chin := Builder.new()
	fur_loft(chin,[Vector4(-.012,-.008,.044,.075), Vector4(.071,-.012,.043,.082),
		Vector4(.141,-.01,.033,.071),Vector4(.192,-.003,.023,.051)],PALE,IVORY,16)
	jaw = part(head,chin,Vector3(.093,-.075,0))

# Baked curved centrelines keep the long tail and tuft continuous even
# as the two articulated sections swing in opposite directions.
func curved_tail(curve: Curve3D, widths: PackedFloat32Array, colors: Array[Color]) -> Builder:
	var mesh := Builder.new()
	var length_m := curve.get_baked_length()
	var here := curve.sample_baked(0.)
	for i in range(1,widths.size()):
		var at := curve.sample_baked(length_m*i/(widths.size()-1),true)
		mesh.tube(here,at,widths[i-1],widths[i],colors[i-1],10)
		here = at
	return mesh

func make_tail() -> void:
	var base := Curve3D.new()
	base.bake_interval = .012
	base.add_point(Vector3.ZERO,Vector3.ZERO,Vector3(-.13,-.04,0))
	base.add_point(Vector3(-.24,-.42,.018),Vector3(.037,.12,-.012))
	tail = part(trunk,curved_tail(base,[.050,.046,.041,.037,.034,.031,.029],
		[TAWNY,TAWNY,TAWNY,TAWNY,TAWNY,TAWNY]),Vector3(-.73,.786,0))
	var curl := Curve3D.new()
	curl.bake_interval = .012
	curl.add_point(Vector3.ZERO,Vector3.ZERO,Vector3(-.04,-.13,0))
	curl.add_point(Vector3(-.26,-.21,.045),Vector3(.10,-.002,-.027),Vector3(-.09,.005,.02))
	curl.add_point(Vector3(-.445,-.13,.076),Vector3(.053,-.046,-.01))
	tail_tip = part(tail,curved_tail(curl,[.030,.028,.027,.026,.025,.025,.035,.046,.040,.022,.004],
		[TAWNY,TAWNY,TAWNY,TAWNY,TAWNY,TAWNY,CHARCOAL,CHARCOAL,CHARCOAL,CHARCOAL]),base.get_point_position(1))

# Vertical sections describe fleshy shoulders and thighs narrowing down
# to each joint. The digits stay level as the forearm or hock folds.
func limb(rings: Array) -> Builder:
	var skin := Builder.new()
	for i in range(rings.size()-1):
		var ring: Vector4 = rings[i]
		var next: Vector4 = rings[i+1]
		for j in 16:
			var u := TAU*j/16.
			var v := TAU*(j+1)/16.
			var a := Vector3(ring.x+ring.z*cos(u),ring.y,ring.w*sin(u))
			var b := Vector3(next.x+next.z*cos(u),next.y,next.w*sin(u))
			var c := Vector3(ring.x+ring.z*cos(v),ring.y,ring.w*sin(v))
			var d := Vector3(next.x+next.z*cos(v),next.y,next.w*sin(v))
			var tint := TAWNY.lerp(PALE,.15+.21*float(i)/rings.size())
			skin.tri(a,b,c,tint)
			skin.tri(c,b,d,tint)
	return skin

func make_leg(hind: bool, side: float) -> void:
	var origin := Vector3(-.545 if hind else .34,.76 if hind else .80,.133*side)
	var upper_length := .405 if hind else .373
	var top := limb([Vector4(0,.144,.001,.001),Vector4(0,.139,.072,.061),Vector4(-.008,.074,.124,.10),
		Vector4(0,0,.141 if hind else .109,.097),Vector4(-.020,-.14,.119 if hind else .087,.077),
		Vector4(.008,-.275,.080 if hind else .065,.059),Vector4(0,-upper_length,.053,.043),Vector4(0,-upper_length-.02,.03,.029),Vector4(0,-upper_length-.027,.001,.001)])
	var arm := part(trunk,top,origin)
	var base_length := .415 if hind else .411
	var bottom := limb([Vector4(0,.029,.001,.001),Vector4(0,.024,.052,.044),Vector4(0,-.045,.055,.046),
		Vector4(-.087 if hind else .002,-.18,.061 if hind else .046,.041),
		Vector4(-.104 if hind else -.01,-.226,.043,.037),Vector4(-.029,-.336,.038,.032),
		Vector4(0,-base_length,.035,.030)])
	var shin := part(arm,bottom,Vector3.DOWN*upper_length)
	var foot := Builder.new()
	foot.ellipsoid(Vector3(.017,-.01,0),Vector3(.079,.044,.055),TAWNY,14)
	for digit in 4:
		var z := (digit-1.5)*.022
		foot.ellipsoid(Vector3(.065-.013*absf(digit-1.5),-.024,z),Vector3(.046,.030,.023),TAWNY.lerp(PALE,.25),10)
	arms.append(arm)
	shins.append(shin)
	paws.append(part(shin,foot,Vector3.DOWN*base_length))

func pose(phase: float, speed: float, crouch: float, feeding: float) -> void:
	if arms.size()!=4: return
	var stride := clampf(speed,0.,1.)
	var eating := clampf(feeding,0.,1.)
	var low := clampf(crouch,0.,1.)*(1.-eating)
	var gallop := smoothstep(.48,.90,stride)
	var dip := maxf(.25*low,.165*eating)
	trunk.position.y = -dip + .042*gallop*sin(phase)
	var bite := .5+.5*sin(phase)
	neck.rotation.z = -.20*low - (.70+.10*bite)*eating+.046*gallop*cos(phase)
	head.rotation.z = .14*low + .27*eating
	jaw.rotation.z = -eating*(.035+.18*bite)
	tail.rotation.z = -.78*gallop-.17*low
	tail.rotation.x = (.11+.13*stride)*sin(.79*phase)
	tail_tip.rotation.z = -.24*sin(.73*phase+.7) -.4*gallop
	for i in arms.size():
		var hind := i>=2
		var side_beat := PI if i%2==1 else 0.
		var beat := phase+lerpf(side_beat,side_beat*.21,gallop)
		if hind: beat += lerpf(1.85,3.25,gallop)
		var x := (.02 if hind else .035) + sin(beat)*(.25+.14*gallop)*stride
		var lift := maxf(cos(beat),0.)*(.089+.1*gallop)*stride
		var y := .054+lift-arms[i].position.y-trunk.position.y
		var upper_length := -shins[i].position.y
		var lower_length := -paws[i].position.y
		var reach := clampf(Vector2(x,y).length(),.10,upper_length+lower_length-.0005)
		var elbow := acos(clampf((upper_length**2+reach**2-lower_length**2)/(2.*upper_length*reach),-1.,1.))
		var shoulder_angle := atan2(x,-y) + (elbow if hind else -elbow)
		var lower_angle := atan2(x-upper_length*sin(shoulder_angle),-y-upper_length*cos(shoulder_angle))
		arms[i].rotation.z = shoulder_angle
		shins[i].rotation.z = lower_angle-shoulder_angle
		paws[i].rotation.z = -lower_angle
