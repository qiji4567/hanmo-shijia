extends Node3D

const Places = preload("res://atlas/settlement_catalog.gd")
var people:Array=[]
var ball:=SphereMesh.new()
var box:=BoxMesh.new()
var coat:ArrayMesh
var skirt:ArrayMesh
var sleeve:ArrayMesh
var mats:Dictionary={}
var hat:=CylinderMesh.new()
var land
var duty_lantern:MeshInstance3D

const SHIFTS = {"摊主":[7,18],"农人":[5,18],"脚夫":[6,20],"渡工":[6,19],"书吏":[8,17]}

static func on_shift(role:String,hour:float)->bool:
	var shift:Array=SHIFTS.get(role,[6,19])
	return hour>=shift[0] and hour<shift[1]

func profile(rings:Array)->ArrayMesh:
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(rings.size()-1):
		for i in 20:
			var points=[]
			for pair in [[row,i],[row,i+1],[row+1,i],[row+1,i+1]]:
				var ring:Vector3=rings[pair[0]]
				var a:float=TAU*pair[1]/20.
				var fold=1.+.035*cos(a*7.)
				points.append(Vector3(cos(a)*ring.x*fold,ring.y,sin(a)*ring.z*fold))
			for j in [0,1,2,1,3,2]:tool.add_vertex(points[j])
	tool.generate_normals()
	return tool.commit()

func piece(actor:Node3D,mesh:Mesh,material:String,p:Vector3,size3:Vector3)->MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=mats[material]
	part.scale=size3
	part.position=p
	actor.add_child(part)
	return part

func build(place_name:String,ground,rank:int=-1)->void:
	land=ground
	if rank < 0: rank=Places.tier(place_name)
	ball.radial_segments=12
	ball.rings=8
	hat.top_radius=.07
	hat.bottom_radius=.37
	hat.height=.24
	hat.radial_segments=14
	var colors={"indigo":"#3d5360","reed":"#87735c","madder":"#744d40","hemp":"#9c8c70",
		"skin":"#ba9173","hair":"#302c28","sash":"#584a3a","shoe":"#524734"}
	for k in colors:
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(colors[k])
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.roughness=.92
		mats[k]=m
	coat=profile([Vector3(.21,.79,.15),Vector3(.166,.99,.127),Vector3(.20,1.18,.14),Vector3(.215,1.34,.13),Vector3(.082,1.39,.08)])
	skirt=profile([Vector3(.255,.49,.185),Vector3(.233,.62,.164),Vector3(.18,.94,.133),Vector3(.16,1.00,.12)])
	sleeve=profile([Vector3(.102,-.51,.106),Vector3(.096,-.4,.093),Vector3(.085,-.17,.082),Vector3(.09,0,.083)])
	var outfits=["indigo","reed","madder","hemp"]
	for i in [7,9,12,14,16,18,21][rank]:
		var actor=Node3D.new()
		add_child(actor)
		actor.scale=Vector3.ONE*(.97+(i%4)*.023)
		var route=work_route(i,rank)
		var role:String=route[0]
		actor.name=role+str(i+1)
		var dye:String="indigo" if role=="书吏" else outfits[i%4]
		piece(actor,coat,dye,Vector3.ZERO,Vector3.ONE)
		piece(actor,skirt,dye,Vector3.ZERO,Vector3.ONE)
		piece(actor,ball,"sash",Vector3(0,.99,0),Vector3(.385,.105,.286))
		piece(actor,ball,"skin",Vector3(0,1.52,0),Vector3(.184,.238,.174))
		piece(actor,ball,"hair",Vector3(0,1.588,.012),Vector3(.195,.13,.179))
		piece(actor,ball,"hair",Vector3(0,1.66,.024),Vector3(.11,.097,.11))
		piece(actor,ball,"skin",Vector3(0,1.511,-.078),Vector3(.043,.039,.039))
		var trim=piece(actor,box,"hemp",Vector3(.019,1.24,-.118),Vector3(.036,.306,.014))
		trim.rotation.z=-.55
		var legs=[]
		var arms=[]
		for side in [-1,1]:
			var leg=Node3D.new()
			actor.add_child(leg)
			leg.position=Vector3(side*.095,.65,0)
			piece(leg,ball,dye,Vector3(0,-.27,0),Vector3(.13,.62,.15))
			piece(leg,ball,"shoe",Vector3(0,-.59,-.045),Vector3(.132,.109,.242))
			legs.append(leg)
			var arm=Node3D.new()
			actor.add_child(arm)
			arm.position=Vector3(side*.188,1.322,0)
			piece(arm,sleeve,dye,Vector3.ZERO,Vector3.ONE)
			piece(arm,ball,"skin",Vector3(0,-.502,0),Vector3(.080,.111,.079))
			arm.rotation.z=side*.13
			arms.append(arm)
		if role=="农人" or role=="渡工":
			piece(actor,hat,"hemp",Vector3(0,1.72,.01),Vector3.ONE)
		elif role=="脚夫":
			var pole=piece(actor,box,"reed",Vector3(-.16,1.38,0),Vector3(.042,.042,1.38))
			for side in [-1.,1.]:
				piece(actor,box,"sash",pole.position+Vector3(0,-.20,side*.59),Vector3(.023,.40,.023))
				piece(actor,ball,"reed",pole.position+Vector3(0,-.48,side*.59),Vector3(.36,.32,.38))
		elif role=="书吏":
			piece(actor,box,"hair",Vector3(0,1.69,0),Vector3(.19,.16,.16))
			piece(arms[1],box,"reed",Vector3(.02,-.44,-.09),Vector3(.15,.22,.055))
		if i==4:
			duty_lantern=piece(arms[0],box,"hemp",Vector3(0,-.62,-.08),Vector3(.16,.23,.16))
			var glow:=StandardMaterial3D.new()
			glow.emission_enabled=true
			glow.emission=Color("#ffa553")
			duty_lantern.material_override=glow
		people.append([actor,route[1],route[2],legs,arms,role])
	animate(0.)

func work_route(i:int,rank:int)->Array:
	match i:
		0:
			return ["脚夫",Vector3(1.5,0,40),Vector3(1.5,0,3.5)]
		1:
			return ["摊主",Vector3(11.,0,-.65),Vector3(11.,0,-.65)]
		2:
			return ["农人",Vector3(-1.8,0,53.),Vector3(-1.8,0,16.)]
		3:
			return ["行商",Vector3(5.2,0,4.5),Vector3(25.,0,4.5)]
		4:
			var role:="书吏" if rank>=Places.Rank.COUNTY else "乡人"
			return [role,Vector3(1.1,0,-22.),Vector3(1.1,0,-2.6)]
		5:
			return ["农人",Vector3(-49.,0,392.),Vector3(-13.,0,392.)]
		6:
			var bank:float=land.river_x(-65.)-43.
			return ["渡工",Vector3(bank,0,-65.),Vector3(bank-27.,0,-65.)]
	var lane := (i%4)*1.16-2.
	if i%3==0:
		return ["脚夫",Vector3(lane,0,47.),Vector3(lane,0,-12.)]
	if i%3==1:
		return ["行商",Vector3(-27.,0,4.1+lane*.52),Vector3(21.,0,4.1+lane*.52)]
	return ["乡人",Vector3(lane,0,-15.),Vector3(lane,0,27.)]

func animate(t:float,hour:float=10.)->void:
	var camera:=get_viewport().get_camera_3d() if is_inside_tree() else null
	var night_watch:=hour>=20. or hour<5.
	duty_lantern.visible=night_watch
	for i in people.size():
		var a=people[i]
		if not (on_shift(a[5],hour) or (i==4 and night_watch)):
			a[0].hide()
			continue
		var dist:float=a[1].distance_to(a[2])
		var pause:=2.4+float(i%4)
		var speed:=.70+.11*(i%3)
		var leg_time:=dist/speed
		var phase:=fposmod(t+i*4.1,(leg_time+pause)*2.)
		var returning:=phase>=leg_time+pause
		var progress:=fposmod(phase,leg_time+pause)
		var walking:=progress<leg_time
		var walk:=minf(progress*speed/maxf(dist,.001),1.)
		var p:Vector3=a[1].lerp(a[2],1.-walk if returning else walk)
		p.y=land.height_at(p.x,p.z)
		a[0].visible=camera==null or p.distance_squared_to(camera.position)<220.*220.
		if not a[0].visible: continue
		a[0].position=p
		if dist>.01:
			var direction:Vector3=(a[2]-a[1]).normalized()*(-1 if returning else 1)
			a[0].rotation.y=atan2(-direction.x,-direction.z)
		else: a[0].rotation.y=PI+.12*sin(t*.75)
		for j in 2:
			var swing=sin(t*5.5+i+j*PI) if walking else 0.
			a[3][j].rotation.x=swing*.31
			a[4][j].rotation.x=-swing*.21 if a[5]!="摊主" else .52+.22*sin(t*1.6+j)

