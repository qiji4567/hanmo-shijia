extends RefCounted

const Builder = preload("res://atlas/local_mesh_builder.gd")
const INK := Color("#322f2c")
const SLATE := Color("#637487")
const CROWN := Color("#875037")
const GOLD := Color("#dcad46")

static func plumage(raptor: bool) -> ArrayMesh:
	var b := Builder.new()
	var back := SLATE if raptor else CROWN
	var belly := Color("#dcc9aa") if raptor else Color("#cfbf9e")
	# Build each body at tree-sparrow scale, then give the hawk its longer tail and legs.
	b.loft([Vector4(-.048,.003,.006,.007),Vector4(-.031,.008,.018,.019),
		Vector4(-.008,.011,.026,.026),Vector4(.016,.015,.027,.024),
		Vector4(.033,.019,.020,.018)],back,belly)
	var face := Vector3(.029,.034,0)
	b.ellipsoid(face,Vector3(.025,.021,.022) if raptor else Vector3(.024,.024,.023),back)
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
			b.tri(a-edge,a+edge,c-edge,tint)
			b.tri(a+edge,c+edge,c-edge,tint)
	var bill := Vector3(.047,.032,0)
	if raptor:
		b.tube(bill,bill+Vector3(.010,-.001,0),.007,.0045,GOLD)
		b.tube(bill+Vector3(.010,-.001,0),bill+Vector3(.010,-.009,0),.0045,.0003,INK)
	else:
		b.tube(bill,bill+Vector3(.017,-.003,0),.009,.001,INK)
		b.ellipsoid(Vector3(.040,.018,0),Vector3(.010,.010,.015),INK)
	for side: int in [-1,1]:
		if raptor:
			# Fine, warm breast bars beneath the folded secondaries.
			for i in 5:
				var x := -.018+i*.010
				var z := .020+.004*sin((i+1)*PI/6.)
				var high := Vector3(x,.013,side*(z+.001))
				var low := Vector3(x+.007,-.004,side*(z-.002))
				b.tri(high,low,low+Vector3(.0025,.001,0),Color("#ac754b"))
		else:
			b.ellipsoid(face+Vector3(.003,-.003,side*.019),Vector3(.015,.013,.005),Color("#eee2ca"))
			b.ellipsoid(face+Vector3(-.002,-.005,side*.023),Vector3(.006,.005,.0025),INK)
		var eye := face+Vector3(.011,.005,side*.019)
		if raptor: b.ellipsoid(eye,Vector3(.005,.005,.003),GOLD)
		b.ellipsoid(eye+Vector3(0,0,side*.002),Vector3(.0028,.003,.002),INK)
		var ankle := Vector3(.004,-.027,side*.012)
		var foot := Vector3(.010,-.038,side*.012)
		var leg := GOLD if raptor else Color("#a17866")
		b.tube(Vector3(.003,-.005,side*.012),ankle,.0028,.0019,leg)
		b.tube(ankle,foot,.0019,.0017,leg)
		for toe in [-1,0,1]:
			b.tube(foot,foot+Vector3(.011,0,toe*.006),.0016,.0005,leg,5)
	return b.finish()

static func folded_wings(raptor: bool) -> ArrayMesh:
	var b := Builder.new()
	var back := SLATE if raptor else Color("#80583d")
	for side: int in [-1,1]:
		# The closed wing overlaps the flank, with the long primaries folded back.
		var shoulder := Vector3(.012,.033,.018*side)
		var wrist := Vector3(-.008,.028,.029*side)
		var lower := Vector3(.001,.012,.027*side)
		var tip := Vector3(-.068,-.003,.012*side)
		b.tri(shoulder,wrist,lower,back)
		for j in 5:
			var t := j/5.
			var first := wrist.lerp(lower,t)
			var last := wrist.lerp(lower,t+.2)
			var end := tip+Vector3(.028*t,-.005*t,side*.004*t)
			var ridge := first.lerp(last,.65)+Vector3(0,.0006,side*.0009)
			b.tri(first,ridge,end,back.darkened(.13+.045*j))
			b.tri(ridge,last,end,back.lightened(.09 if raptor else .28))
		var collar := shoulder.lerp(wrist,.54)
		b.tri(shoulder,lower,collar+Vector3(.001,.001,side*.002),back.lightened(.08))
		for k in 4:
			var root := shoulder.lerp(lower,(k+.4)/5.)+Vector3(0,.001,side*.001)
			var end := root+Vector3(-.023-k*.001,-.006,side*.003)
			b.tri(root,end,end+Vector3(.001,.002,side*.001),back.lightened(.27 if not raptor else .12))
	return b.finish()

static func wing(side: int, raptor: bool) -> ArrayMesh:
	var b := Builder.new()
	var tone := SLATE if raptor else Color("#77513d")
	var root := Vector3(.019,.015,0)
	var edge := Vector3(.018,.022,.043*side)
	var tip := Vector3(-.013,.009,(.138 if raptor else .092)*side)
	var back := Vector3(-.036,.014,0)
	b.tri(root,edge,back,tone)
	for i in 8:
		var t := i/8.
		var a := edge.lerp(back,t)
		var c := edge.lerp(back,t+.125)
		var reach := .44*sin((t+.30)*PI)
		var end := tip+Vector3(-.038*t,0,side*(.022*reach-.055*t*t))
		var shoulder := a.lerp(c,.5)+Vector3(0,.001,0)
		b.tri(a,end,shoulder,tone.lightened(.08))
		b.tri(shoulder,end,c,tone.darkened(.17))
	return b.finish()

static func part(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = mat
	parent.add_child(piece)
	return piece

static func bird(parent: Node3D, meshes: Array, mat: Material, scale_factor: float) -> Dictionary:
	var body := Node3D.new()
	parent.add_child(body)
	body.scale = Vector3.ONE*scale_factor
	part(body,meshes[0],mat)
	var wings := [part(body,meshes[1],mat),part(body,meshes[2],mat)]
	var model := {"body":body,"wings":wings,"folded":part(body,meshes[3],mat)}
	pose(model,0.,false)
	return model

static func pose(bird_model: Dictionary, beat: float, flying: bool) -> void:
	bird_model.folded.visible = not flying
	for i in 2:
		var wing_part: Node3D = bird_model.wings[i]
		wing_part.visible = flying
		wing_part.rotation.x = float(2*i-1)*beat
