extends RefCounted

const Builder = preload("res://atlas/local_mesh_builder.gd")
const INK := Color("#322f2c")
const SLATE := Color("#637487")
const CROWN := Color("#875037")
const GOLD := Color("#dcad46")

const Flight=preload("res://atlas/meadow_flight.gd")
static func plumage(raptor: bool) -> Array:
	var face_mesh:=Builder.new()
	var tail_mesh:=Builder.new()
	var legs:=Builder.new()
	var b := Builder.new()
	var back := SLATE if raptor else CROWN
	var belly := Color("#dcc9aa") if raptor else Color("#cfbf9e")
	# Build each body at tree-sparrow scale, then give the hawk its longer tail and legs.
	b.loft([Vector4(-.048,.003,.006,.007),Vector4(-.031,.008,.018,.019),
		Vector4(-.008,.011,.026,.026),Vector4(.016,.015,.027,.024),
		Vector4(.033,.019,.020,.018),Vector4(.044,.022,.009,.012),
		Vector4(.045,.022,.002,.002)],back,belly,22)
	var face := Vector3(.029,.034,0)
	face_mesh.ellipsoid(face,Vector3(.025,.021,.022) if raptor else Vector3(.024,.024,.023),back,18)
	var tail_length := .100 if raptor else .072
	for i in 5:
		var s := (i-2)*.0065
		var tip := Vector3(-tail_length+absf(s)*.13,-.016-absf(s)*.22,s*1.65)
		var base := Vector3(-.026,.018,s)
		for j in 8:
			var a := base.lerp(tip,j*.125)
			var c := base.lerp(tip,(j+1)*.125)
			var edge := Vector3(0,0,.0038)
			var tint := Color("#46505d") if raptor and j%2==0 else back.lightened(.07-i*.018)
			tail_mesh.tri(a-edge,a+edge,c-edge,tint)
			tail_mesh.tri(a+edge,c+edge,c-edge,tint)
	var bill := Vector3(.047,.032,0)
	if raptor:
		face_mesh.tube(bill,bill+Vector3(.010,-.001,0),.007,.0045,GOLD)
		face_mesh.tube(bill+Vector3(.010,-.001,0),bill+Vector3(.010,-.009,0),.0045,.0003,INK)
	else:
		face_mesh.tube(bill,bill+Vector3(.017,-.003,0),.009,.001,INK)
		face_mesh.ellipsoid(Vector3(.040,.018,0),Vector3(.010,.010,.015),INK)
	for side: int in [-1,1]:
		if raptor:
			# Fine, warm breast bars beneath the folded secondaries.
			for i in 7:
				var x := -.022+i*.008
				var z := .018+.008*sin((i+1)*PI/8.)
				var high := Vector3(x,.013,side*(z+.001))
				var low := Vector3(x+.007,-.004,side*(z-.002))
				var bar:=Color("#99654b")
				var mid:=high.lerp(low,.47)+Vector3(.001,0.,.002*side)
				b.tri(high,mid,mid+Vector3(.002,0.,0.),bar)
				b.tri(mid,low,mid+Vector3(.002,0.,0.),bar)
		else:
			face_mesh.ellipsoid(face+Vector3(.003,-.003,side*.019),Vector3(.015,.013,.005),Color("#dfd2b9"),16)
			face_mesh.ellipsoid(face+Vector3(-.002,-.005,side*.023),Vector3(.006,.005,.0025),INK,14)
		var eye := face+Vector3(.011,.005,side*.019)
		if raptor: face_mesh.ellipsoid(eye,Vector3(.005,.005,.003),GOLD)
		face_mesh.ellipsoid(eye+Vector3(0,0,side*.002),Vector3(.0033,.0034,.0022),INK)
		face_mesh.ellipsoid(eye+Vector3(.0012,.001,.0039*side),Vector3(.00072,.00072,.00048),Color("#fff6d8"),8)
		var ankle := Vector3(.004,-.027,side*.012)
		var foot := Vector3(.010,-.038,side*.012)
		var leg := GOLD if raptor else Color("#a17866")
		legs.tube(Vector3(.003,-.005,side*.012),ankle,.0028,.0019,leg)
		legs.tube(ankle,foot,.0019,.0017,leg)
		for toe in [-1,0,1]:
			legs.tube(foot,foot+Vector3(.011,0,toe*.006),.0016,.0005,leg,5)
	return [b,face_mesh,tail_mesh,legs]

static func part(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = mat
	parent.add_child(piece)
	return piece

static func bird(parent:Node3D,raptor:bool,mat:Material,scale_factor:float)->Dictionary:
	var body:=Node3D.new()
	parent.add_child(body)
	body.scale=Vector3.ONE*scale_factor
	var rig:=Flight.new()
	body.add_child(rig)
	rig.build(raptor,mat,plumage)
	return {"body":body,"rig":rig}
