extends RefCounted
const Geometry = preload("res://atlas/local_mesh_builder.gd")
var material := StandardMaterial3D.new()
var cache := {}

func _init() -> void:
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.roughness=.93

func _mesh(shape: ArrayMesh) -> MeshInstance3D:
	var instance:=MeshInstance3D.new()
	instance.mesh=shape
	instance.material_override=material
	return instance

# A tapered feather with a raised central ridge. Tail feathers bend in two
# sections and the paired wing coverts follow the sides of the breast.
func _feather(g, base: Vector3, middle: Vector3, tip: Vector3, width: Vector3, color: Color) -> void:
	var ridge:=middle+Vector3.UP*width.length()*.32
	g.tri(base,middle-width,ridge,color)
	g.tri(base,ridge,middle+width,color.lightened(.09))
	g.tri(middle-width,tip,ridge,color.darkened(.10))
	g.tri(ridge,tip,middle+width,color)

func _torso(role: String, variant: int) -> ArrayMesh:
	var g:=Geometry.new()
	if role=="雏鸡":
		g.ellipsoid(Vector3(-.003,.039,0.),Vector3(.066,.054,.049),Color("d7ae60"))
		for side: int in [-1,1]:
			g.ellipsoid(Vector3(-.01,.041,side*.038),Vector3(.041,.031,.019),Color("bd8c50"))
			_feather(g,Vector3(-.053,.050,0.),Vector3(-.069,.059,side*.006),Vector3(-.077,.072,side*.009),Vector3(0.,.006,.007),Color("a98449"))
		return g.finish()
	var cock:=role=="公鸡"
	var mantle:=Color("a24724") if cock else [Color("916646"),Color("ab8058"),Color("76533c")][variant] as Color
	var breast:=Color("28403e") if cock else mantle.lightened(.16)
	g.loft([Vector4(-.246,.123,.015,.017),Vector4(-.176,.132,.082,.076),
		Vector4(-.057,.113,.123,.116),Vector4(.074,.115,.132,.123),
		Vector4(.148,.118,.107,.085),Vector4(.170,.14,.057,.044)],mantle,breast,12)
	for side: int in [-1,1]:
		var s:=float(side)
		g.ellipsoid(Vector3(-.029,.139,.087*s),Vector3(.156,.076,.046),mantle.darkened(.08))
		for i in 6:
			var end:=Vector3(-.202+i*.014,.092+i*.005,s*(.076+i*.009))
			_feather(g,Vector3(.066,.158,s*.104),end+Vector3(.065,.031,0.),end,
				Vector3(0.,.017,s*.007),breast.darkened(.04*i))
		for i in 9:
			var row:=i%3
			var col:=floori(i/3.)
			var start:=Vector3(.072-col*.051,.187-row*.023,s*(.111+row*.006))
			_feather(g,start,start+Vector3(-.026,-.007,s*.004),start+Vector3(-.05,-.023,0.),
				Vector3(0.,.009,s*.003),mantle.lightened(.03*row))
		for i in 4:
			var start:=Vector3(-.185,.152,s*i*.012)
			var end:=Vector3(-.29-i*.02,.224+i*.019,s*(.032+i*.011))
			var middle:=start.lerp(end,.52)+Vector3(0.,.029,0.)
			_feather(g,start,middle,end,Vector3(0.,.019,s*.013),breast.darkened(.06*i))
		if cock:
			for i in 3:
				var start:=Vector3(-.156,.173,s*(.024+i*.01))
				var arch:=Vector3(-.30-i*.016,.41-i*.018,s*(.046+i*.019))
				var tip:=Vector3(-.44-i*.021,.191-i*.014,s*(.061+i*.025))
				var width:=Vector3(.019,.004,s*.009)
				_feather(g,start,start.lerp(arch,.57)+Vector3(.021,.022,0.),arch,width,Color("224d48").lightened(i*.04))
				_feather(g,arch,arch.lerp(tip,.48)+Vector3(-.027,.047,0.),tip,width,Color("263936"))
	return g.finish()

func _head(role: String) -> ArrayMesh:
	var g:=Geometry.new()
	var chick:=role=="雏鸡"
	var cock:=role=="公鸡"
	var juvenile:=role=="童鸡"
	var top:=Vector3(.041,.061,0.) if chick else Vector3(.071,.221 if cock else .168,0.)
	var face:=Color("ebc477") if chick else (Color("ba672e") if cock else Color("b8885a"))
	var neck_radius:=.031 if chick else .073
	g.tube(Vector3.ZERO,top,neck_radius,neck_radius*.60,face,10)
	var skull:=Vector3(.040,.039,.035) if chick else Vector3(.059,.055,.047)
	g.ellipsoid(top,skull,face)
	var beak:=Color("cea058")
	for side: int in [-1,1]:
		var s:=float(side)
		var eye:=top+skull*Vector3(.39,.18,s*.88)
		var r:=.005 if chick else .008
		g.ellipsoid(eye,Vector3.ONE*r,Color("2a2118"),7)
		if not chick:
			for i in 5:
				var base:=top+Vector3(-.023,-.023-i*.014,.026*s)
				_feather(g,base,base+Vector3(-.013,-.023,.012*s),base+Vector3(-.049,-.077,.021*s),
					Vector3(0.,.004,.009*s),face.lightened(.06*i))
	var bill_start:=top+Vector3(skull.x*.77,-.002,0.)
	var bill_end:=bill_start+Vector3(.033 if chick else .065,-.009 if chick else -.018,0.)
	g.tube(bill_start,bill_end,skull.y*.34,.001,beak,6)
	if not chick:
		var comb:=Color("b33a36") if not juvenile else Color("a2644b")
		var crest_size:=1. if cock else (.43 if juvenile else .61)
		var crest:=top+Vector3(0.,skull.y*.86,0.)
		g.ellipsoid(crest,Vector3(.052,.023,.013)*crest_size,comb)
		for i in 5:
			var start:=crest+Vector3((i-2)*.018,.005,0.)*crest_size
			g.tube(start,start+Vector3(-.007,.023+sin(i*.8)*.015,0.)*crest_size,.012*crest_size,.001,comb,6)
		for side: int in [-1,1]:
			g.ellipsoid(top+Vector3(.033,-.047,side*.015),Vector3(.018,.038,.012)*crest_size,comb,8)
	return g.finish()

func _leg(chick: bool) -> ArrayMesh:
	var g:=Geometry.new()
	var foot:=Vector3(.012,-.164,0.)
	var hock:=Vector3(-.032,-.036,0.)
	var tint:=Color("c59960")
	var size:=.37 if chick else 1.
	g.tube(Vector3.ZERO,hock*size,.024*size,.014*size,Color("a07d54"))
	g.tube(hock*size,foot*size,.012*size,.009*size,tint)
	for toe: int in [-1,0,1]:
		var end:=foot+Vector3(.061-abs(toe)*.02,-.004,toe*.028)
		g.tube(foot*size,end*size,.007*size,.002*size,tint,5)
	g.tube(foot*size,(foot+Vector3(-.034,-.002,0.))*size,.007*size,.001*size,tint,5)
	return g.finish()

func bird(role: String, id: int) -> Node3D:
	var actor:=Node3D.new()
	actor.name="Chicken_%d" % id
	actor.set_meta("role",role)
	var key:=role+str(id%3 if role=="母鸡" else 0)
	if not cache.has(key): cache[key]=[_torso(role,id%3),_head(role),_leg(role=="雏鸡")]
	var meshes:Array=cache[key]
	var chick:=role=="雏鸡"
	var leg_height:=.062 if chick else .168
	var body:=_mesh(meshes[0])
	body.name="Body"
	body.position.y=leg_height
	actor.add_child(body)
	var head:=_mesh(meshes[1])
	head.name="Head"
	head.position=Vector3(.031,.052,0.) if chick else Vector3(.091,.12,0.)
	body.add_child(head)
	for side: int in [-1,1]:
		var leg:=_mesh(meshes[2])
		leg.name="Left" if side==-1 else "Right"
		leg.position=Vector3(0.,leg_height,side*(.019 if chick else .042))
		actor.add_child(leg)
	return actor

func pose(actor: Node3D, phase: float, activity: String, moving: bool) -> void:
	var body:=actor.get_node("Body") as Node3D
	var head:=body.get_node("Head") as Node3D
	var left:=actor.get_node("Left") as Node3D
	var right:=actor.get_node("Right") as Node3D
	var stride:=sin(phase*2.2) if moving else 0.
	var scratch:=0.
	var head_angle:=0.
	var settled:=(activity.contains("抱卵") or activity.contains("窝产蛋") or activity.contains("过夜") or activity.contains("棚下"))
	var chick: bool=actor.get_meta("role")=="雏鸡"
	if not moving and settled:
		head_angle=-.25
	elif activity.contains("打鸣"):
		head_angle=.17+.14*sin(phase*1.7)
	elif activity.contains("刨"):
		scratch=minf(0.,sin(phase*2.5)) if not moving else 0.
		head_angle=-.85+sin(phase)*.16
	elif not settled:
		var dip:=pow(maxf(0.,cos(phase*1.9)),2.)
		head_angle=-.22-dip*(1.75 if not moving else 1.52)
	body.position.y=(.062 if chick else .168)+(.003 if chick else .009)*absf(stride)
	body.rotation.z=0.
	if settled and not moving:
		body.position.y*=.61
		body.rotation.z=-.035
	left.rotation.z=.49*stride+scratch
	right.rotation.z=-.49*stride
	head.rotation.z=head_angle
	head.rotation.y=.10*sin(phase*.43) if not settled else -.15

func egg() -> MeshInstance3D:
	if not cache.has("egg"):
		var g:=Geometry.new()
		g.ellipsoid(Vector3.ZERO,Vector3(.024,.029,.022),Color("e4cfad"))
		cache.egg=g.finish()
	return _mesh(cache.egg)

func yard() -> Node3D:
	var g:=Geometry.new()
	var wood:=Color("816146")
	var straw:=Color("a08050")
	var rng:=RandomNumberGenerator.new()
	rng.seed=31782
	# Short stalks and husks lie on the district terrain, which carries its
	# own worn patches, soil texture, rain and snow.
	for i in 105:
		var cluster:Vector3=[Vector3(1.70,0.,.62),Vector3(-.18,0.,1.06),Vector3(-1.38,0.,-.74)][i%3]
		var spot:=cluster+Vector3(rng.randfn(0.,.34),.016,rng.randfn(0.,.29))
		var angle:=rng.randf()*TAU
		var along:=Vector3(cos(angle),0.,sin(angle))
		var across:=Vector3(-along.z,0.,along.x)
		if i%3==0:
			var end:=spot+along*rng.randf_range(.08,.21)
			g.tube(spot,end,.004,.0025,straw.lightened(.16),4)
			g.tube(end,end+along*.053+across*.024,.003,.001,straw,4)
		else:
			g.tri(spot-along*.015,spot+across*.007,spot+along*.023,Color("b18f53"))
			g.tri(spot-along*.015,spot+along*.023,spot-across*.008,Color("ab854a"))
	# Low split-stick boundaries keep the open yard readable from the lane.
	for span: Array in [[Vector3(-3.8,0.,2.68),Vector3(-3.8,0.,-2.7),11],
		[Vector3(-3.8,0.,-2.7),Vector3(3.6,0.,-2.7),15],
		[Vector3(3.6,0.,-2.7),Vector3(3.6,0.,.38),6]]:
		var a: Vector3=span[0]
		var b: Vector3=span[1]
		var count: int=span[2]
		for i in count+1:
			var post:=a.lerp(b,float(i)/count)
			g.tube(post,post+Vector3(rng.randf_range(-.04,.04),rng.randf_range(.48,.62),.015),.044,.029,wood,6)
		for h: float in [.14,.36]:
			g.tube(a+Vector3.UP*h,b+Vector3.UP*h,.027,.026,wood.darkened(.05),6)
	# Open-sided roost with a straw gable, two poles and a ground-level nest.
	for x: float in [-3.60,-.80]:
		for z: float in [-2.52,-.88]:
			g.tube(Vector3(x,0.,z),Vector3(x,1.08,z),.059,.051,wood,8)
	for z: float in [-2.21,-1.76,-1.31]:
		g.tube(Vector3(-3.56,.425,z),Vector3(-.86,.425,z),.034,.036,wood.lightened(.08),8)
	# Braided wattles close the windward wall, leaving the front open.
	for i in 13:
		var post:=Vector3(-3.56+i*.222,0.,-2.53)
		g.tube(post,post+Vector3.UP*.86,.022,.017,wood.darkened(.13),5)
	for row in 8:
		for i in 12:
			var a:=Vector3(-3.56+i*.222,.10+row*.079,-2.53)
			var bend:=.028 if (i+row)%2==0 else -.028
			g.tube(a+Vector3.BACK*bend,a+Vector3(.222,.008,-bend),.016,.015,wood.lightened(.03*float(row%3)),5)
	for s: int in [-1,1]:
		var peak:=Vector3(-3.76,1.60,-1.71)
		var eave:=Vector3(-3.76,1.08,-1.71+s*.99)
		var far:=Vector3(3.16,0.,0.)
		g.tri(peak,eave,peak+far,straw)
		g.tri(eave,eave+far,peak+far,straw)
		for i in 48:
			var along:=Vector3(i*.067,0.,0.)
			var tip:=eave+along+Vector3(0.,-.04-rng.randf()*.055,s*rng.randf()*.065)
			g.tube(peak+along,tip,.025,.018,straw.lightened(rng.randf_range(-.12,.13)),5)
	for center: Vector3 in [Vector3(-2.87,.046,-1.83),Vector3(-1.20,.029,-1.11)]:
		for i in 32:
			var a:=TAU*i/32.
			var v:=Vector3(cos(a),0.,sin(a))
			var start:=center+v*.21
			var end:=start+Vector3(-v.z,.105,v.x)*.52+Vector3(-v.x*.10,.027,-v.z*.10)
			g.tube(start,end,.023,.01,straw.lightened(rng.randf_range(0.,.27)),5)
	var bowl:=Vector3(2.66,.015,-1.62)
	var clay:=Color("885c42")
	for i in 20:
		var a:=Vector3(cos(TAU*i/20.),0.,sin(TAU*i/20.))
		var b:=Vector3(cos(TAU*(i+1)/20.),0.,sin(TAU*(i+1)/20.))
		var rim_a:=bowl+a*.24+Vector3.UP*.123
		var rim_b:=bowl+b*.24+Vector3.UP*.123
		g.tri(bowl+a*.17,rim_a,rim_b,clay)
		g.tri(bowl+a*.17,rim_b,bowl+b*.17,clay)
		g.tube(rim_a,rim_b,.009,.009,clay.lightened(.12),5)
		g.tri(rim_a,bowl+Vector3.UP*.028,rim_b,clay.darkened(.28))
		g.tri(bowl+Vector3.UP*.086,bowl+a*.198+Vector3.UP*.086,bowl+b*.198+Vector3.UP*.086,Color("52605a"))
	var yard_mesh:=_mesh(g.finish())
	yard_mesh.name="HouseholdYard"
	return yard_mesh
