extends Node3D
## Adult African fish eagle, built in metres with the talons at the origin.
const Builder = preload("res://atlas/local_mesh_builder.gd")
const WHITE := Color("#f2eee0")
const CHESTNUT := Color("#783c26")
const FLIGHT := Color("#2a2928")
const GOLD := Color("#c2a03b")
var head := Node3D.new()
var trunk := Node3D.new()
var folded: MeshInstance3D
var legs: MeshInstance3D
var wings: Array[MeshInstance3D] = []
var plumage := StandardMaterial3D.new()

func attach(parent: Node3D, geometry: Builder) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = geometry.finish()
	instance.material_override = plumage
	parent.add_child(instance)
	return instance

func _ready() -> void:
	plumage.vertex_color_use_as_albedo = true
	plumage.vertex_color_is_srgb = true
	plumage.cull_mode = BaseMaterial3D.CULL_DISABLED
	plumage.roughness = .94
	add_child(trunk)
	var body := Builder.new()
	body.loft([Vector4(-.36,.16,.025,.036),Vector4(-.21,.23,.12,.11),Vector4(-.04,.32,.17,.145),Vector4(.12,.39,.14,.13),Vector4(.17,.42,.07,.085)],CHESTNUT,CHESTNUT.darkened(.15))
	body.loft([Vector4(-.555,.104,.002,.065),Vector4(-.54,.107,.012,.108),Vector4(-.42,.135,.025,.12),Vector4(-.20,.22,.04,.056)],WHITE,WHITE.darkened(.07))
	attach(trunk,body)
	var feet := Builder.new()
	var hip := Vector3(-.054,.23,0)
	for s: float in [-1.,1.]:
		var ankle := Vector3(.012,.022,.061*s)-hip
		feet.tube(Vector3(0,0,.07*s),ankle,.024,.012,GOLD)
		for toe in [-1.,0.,1.]:
			var joint := ankle+Vector3(.073,.004,toe*.03)
			feet.tube(ankle,joint,.012,.008,GOLD)
			feet.tube(joint,joint+Vector3(.016,-.023,0),.009,.001,FLIGHT)
		feet.tube(ankle,ankle+Vector3(-.066,-.012,0),.012,.003,GOLD)
	legs = attach(self,feet)
	legs.position = hip
	trunk.add_child(head)
	head.position = Vector3(.095,.39,0)
	var crown := Builder.new()
	crown.loft([Vector4(-.102,.025,.085,.10),Vector4(-.060,.077,.142,.116),Vector4(.045,.12,.117,.105),Vector4(.119,.144,.063,.065)],WHITE,WHITE.darkened(.10))
	crown.tube(Vector3(.102,.142,0),Vector3(.162,.13,0),.053,.032,GOLD)
	crown.tube(Vector3(.158,.133,0),Vector3(.192,.107,0),.033,.017,FLIGHT)
	crown.tube(Vector3(.19,.11,0),Vector3(.184,.079,0),.017,.002,FLIGHT)
	for s: float in [-1.,1.]:
		crown.ellipsoid(Vector3(.078,.15,.087*s),Vector3(.015,.014,.008),Color("#473c24"))
	attach(head,crown)
	var mantle := Builder.new()
	for s: float in [-1.,1.]:
		var tip := Vector3(-.47,.117,.08*s)
		var edge := [Vector3(.10,.388,.095*s),Vector3(.065,.445,.091*s),Vector3(-.09,.427,.098*s),
			Vector3(-.21,.34,.124*s),Vector3(-.32,.219,.107*s),tip,
			Vector3(-.25,.16,.13*s),Vector3(-.075,.212,.144*s),Vector3(.057,.303,.129*s)]
		var coverts := Vector3(-.079,.323,.17*s)
		for i in edge.size():
			var tone := CHESTNUT.darkened(.32) if i<3 or i>6 else FLIGHT
			mantle.tri(coverts,edge[i],edge[(i+1)%edge.size()],tone)
		for i in 4:
			var root := Vector3(-.05-.035*i,.29+.008*i,(.16-.002*i)*s)
			var outer := tip+Vector3(.02*i,.014*i,.006*i*s)
			mantle.tri(root,outer,root+Vector3(-.065,.025,-.005*s),FLIGHT.lightened(.025*i))
	folded = attach(trunk,mantle)
	for s: float in [-1.,1.]:
		var fan := Builder.new()
		var root_front := Vector3(.10,0,0)
		var root_back := Vector3(-.22,-.04,0)
		var wrist := Vector3(.14,.024,.58*s)
		var trailing := Vector3(-.27,-.045,.51*s)
		var elbow := Vector3(-.016,.067,.29*s)
		fan.tri(root_front,wrist,elbow,CHESTNUT)
		fan.tri(root_back,root_front,elbow,Color("#6e422e"))
		fan.tri(root_back,elbow,trailing,Color("#433830"))
		fan.tri(elbow,wrist,trailing,Color("#604632"))
		var knuckle := Vector3(.097,.040,.80*s)
		var hand_back := Vector3(-.30,-.048,.73*s)
		fan.tri(wrist,knuckle,trailing,FLIGHT.lightened(.09))
		fan.tri(trailing,knuckle,hand_back,FLIGHT.lightened(.05))
		for i in 7:
			var t := i/6.
			var feather_root := knuckle.lerp(hand_back,t)
			var tip := Vector3(.034-.42*t,.01-.065*t,(1.015+.047*sin(PI*t)-.085*t*t)*s)
			var ridge := feather_root.lerp(tip,.74)+Vector3(.012,.01,0)
			var forward := feather_root+Vector3(.047,0,-.06*s)
			var aft := feather_root-Vector3(.059,0,.059*s)
			var tone := FLIGHT.lightened(.023*(i%3))
			fan.tri(forward,ridge,aft,tone)
			fan.tri(aft,ridge,tip,tone)
		var wing := attach(trunk,fan)
		wing.position = Vector3(-.015,.36,s*.07)
		wings.append(wing)
	pose(0.,0.,false)

func pose(spread: float, beat: float, feeding: bool, tuck := 0.) -> void:
	folded.visible = spread<.27
	legs.rotation.z = -tuck*.96
	for i in wings.size():
		var side := -1. if i==0 else 1.
		var wing := wings[i]
		wing.visible = spread>.1
		wing.rotation.y = -side*(1.-spread)*1.5
		wing.rotation.x = -side*(.10 + beat*.39)
	var bite := smoothstep(0.,.85,beat) if feeding else 0.
	trunk.rotation.z = -.60*bite
	trunk.position = Vector3(-.13*bite,-.013*bite,0)
	head.rotation.z = -1.18*bite-.075*spread
