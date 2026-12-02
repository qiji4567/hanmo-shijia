extends Node3D

const Builder = preload("res://atlas/local_mesh_builder.gd")
const COAT=Color("#957148")
const BELLY=Color("#c6ab80")
const HOOF=Color("#38322c")
const BONE=Color("#b19b79")
const WOLF_DEN=Vector3(-37,0,85)
var animals:Array=[]
var birds:Array=[]
var wolves:Array=[]
var hour:=10.0
var coat_material:=StandardMaterial3D.new()
var rng:=RandomNumberGenerator.new()

func model(parent:Node3D,mesh:Mesh) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=coat_material
	parent.add_child(part)
	return part

func torso()->ArrayMesh:
	var b=Builder.new()
	b.loft([Vector4(-.69,.89,.035,.024),Vector4(-.60,.89,.19,.135),
		Vector4(-.42,.89,.255,.185),Vector4(-.16,.84,.22,.148),
		Vector4(.10,.83,.27,.185),Vector4(.34,.89,.29,.175),Vector4(.46,.96,.20,.13),
		Vector4(.48,.99,.05,.05)],COAT,BELLY)
	b.ellipsoid(Vector3(-.65,.95,0),Vector3(.12,.064,.065),Color("#e5d8bb"))
	return b.finish()

func head(has_antlers:bool)->ArrayMesh:
	var b=Builder.new()
	b.loft([Vector4(-.12,.06,.12,.12),Vector4(-.02,.12,.20,.14),
		Vector4(.12,.28,.16,.11),Vector4(.24,.43,.11,.083),
		Vector4(.32,.47,.12,.092),Vector4(.42,.455,.102,.09),
		Vector4(.55,.415,.063,.07),Vector4(.62,.407,.039,.052)],COAT,BELLY)
	b.ellipsoid(Vector3(.609,.413,0),Vector3(.041,.032,.065),HOOF)
	for side in [-1,1]:
		var ear=Vector3(.255,.49,side*.065)
		b.tube(ear,ear+Vector3(-.075,.14,side*.10),.047,.006,COAT)
		b.ellipsoid(Vector3(.402,.478,side*.083),Vector3(.023,.023,.012),Color("#22201b"))
		if has_antlers:
			var a=Vector3(.29,.55,side*.05)
			var fork=a+Vector3(-.11,.19,side*.1)
			var bend=fork+Vector3(-.18,.12,side*.09)
			b.tube(a,fork,.026,.019,BONE)
			b.tube(fork,bend,.020,.014,BONE)
			b.tube(bend,bend+Vector3(.02,.13,side*.085),.015,.002,BONE)
			b.tube(fork,fork+Vector3(.09,.13,side*.015),.015,.002,BONE)
			b.tube(bend,bend+Vector3(-.10,.11,0),.012,.002,BONE)
	return b.finish()

func upper_leg(hind:bool)->ArrayMesh:
	var b=Builder.new()
	var bend=-.092 if hind else .028
	b.tube(Vector3.ZERO,Vector3(bend,-.36,0),.094 if hind else .064,.036,COAT)
	b.ellipsoid(Vector3(bend,-.36,0),Vector3(.039,.052,.034),COAT)
	return b.finish()

func lower_leg(hind:bool)->ArrayMesh:
	var b=Builder.new()
	var ankle=Vector3(.067 if hind else -.017,-.36,0)
	var toe=ankle+Vector3(.043,-.074,0)
	b.tube(Vector3.ZERO,ankle,.032,.017,BELLY)
	b.tube(ankle,toe,.023,.021,HOOF)
	b.ellipsoid(toe+Vector3(.018,-.005,0),Vector3(.051,.026,.026),HOOF)
	return b.finish()

func bird_body()->ArrayMesh:
	var b=Builder.new()
	var back=Color("#8b9a96")
	var breast=Color("#dddccf")
	b.loft([Vector4(-.32,.02,.018,.022),Vector4(-.20,.04,.078,.085),
		Vector4(-.04,.02,.109,.088),Vector4(.12,.03,.10,.073),Vector4(.22,.04,.041,.045)],back,breast)
	var throat=Vector3(.20,.03,0)
	b.tube(throat,Vector3(.26,.085,0),.06,.043,breast)
	b.tube(Vector3(.26,.085,0),Vector3(.36,.095,0),.044,.035,breast)
	b.ellipsoid(Vector3(.36,.102,0),Vector3(.081,.045,.043),back)
	b.tube(Vector3(.397,.106,0),Vector3(.57,.091,0),.029,.002,Color("#be9a55"))
	for side in [-1,1]:
		b.ellipsoid(Vector3(.387,.115,side*.039),Vector3(.009,.008,.005),HOOF,6)
	return b.finish()

func wing(side:int)->ArrayMesh:
	var b=Builder.new()
	var root=Vector3(.12,0,0)
	var front=Vector3(.09,.075,side*.47)
	var tip=Vector3(-.12,-.02,side*.88)
	var back=Vector3(-.225,0,side*.40)
	var slate=Color("#626f73")
	b.tri(root,front,back,slate)
	b.tri(root,back,Vector3(-.14,0,0),slate)
	b.tri(front,tip,back,slate)
	for i in 6:
		var t=i/6.
		var a=front.lerp(back,t)
		var end=tip+Vector3(-.18*t,0,-side*.16*t)
		b.tri(a,end,front.lerp(back,t+.16),Color("#404d54").lerp(slate,t))
	return b.finish()

func build(seed_value:int)->void:
	rng.seed=seed_value
	coat_material.vertex_color_use_as_albedo=true
	coat_material.vertex_color_is_srgb=true
	coat_material.roughness=.93
	coat_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var pelt=ShaderMaterial.new()
	pelt.shader=preload("res://atlas/local_pelt.gdshader")
	var base=torso()
	var heads=[head(false),head(true)]
	var ups=[upper_leg(false),upper_leg(true)]
	var lows=[lower_leg(false),lower_leg(true)]
	# The herd stays out of the gate passage and grazes in the verge.
	var homes=[Vector3(12,0,53),Vector3(16.4,0,55.4),Vector3(17.4,0,59),Vector3(-46,0,86),Vector3(-49,0,90)]
	for i in homes.size():
		var body=Node3D.new()
		add_child(body)
		body.position=homes[i]
		body.rotation.y=rng.randf_range(-1.5,1.5)
		body.scale=Vector3.ONE*[1.08,.9,.64,.95,.72][i]
		model(body,base).material_override=pelt
		var neck=model(body,heads[1 if i==0 else 0])
		neck.position=Vector3(.34,.93,0)
		var legs=[]
		for hind in [0,1]:
			for side in [-1,1]:
				var hip=model(body,ups[hind])
				hip.position=Vector3(-.43 if hind else .27,.82,side*.094)
				var ankle=model(hip,lows[hind])
				ankle.position=Vector3(-.092 if hind else .028,-.36,0)
				legs.append([hip,ankle])
		animals.append([body,homes[i],neck,legs,rng.randf_range(0,TAU)])
	var torso_mesh=bird_body()
	var wings=[wing(-1),wing(1)]
	var leg_builder=Builder.new()
	for side in [-1,1]:
		var shin=Vector3(-.025,-.26,side*.055)
		leg_builder.tube(Vector3(0,0,side*.055),shin,.015,.009,HOOF)
		for toe in [-1,1]:
			leg_builder.tube(shin,shin+Vector3(.09,0,toe*.036),.009,.003,HOOF)
	var feet_mesh=leg_builder.finish()
	# A weathered snag at each meadow provides real supports at the overnight poses.
	var bark=Color("#716456")
	var branches=Builder.new()
	for flock in 2:
		var trunk=Vector3(-24,0,74) if flock==0 else Vector3(32,0,84)
		var crotch=trunk+Vector3(.34,2.6,-.12)
		branches.tube(trunk,crotch,.22,.13,bark)
		branches.tube(crotch,crotch+Vector3(-.25,1.8,-.4),.13,.035,bark)
		for rank in 6:
			var azimuth=rank*TAU/6.+.4
			var direction=Vector3(cos(azimuth),0,sin(azimuth))
			var shoulder=crotch+Vector3.UP*(rank*.13-.40)
			var elbow=shoulder+direction*.95+Vector3.UP*.41
			var perch=elbow+direction*.57
			branches.tube(shoulder,elbow,.077,.049,bark)
			branches.tube(elbow,perch+direction*.32,.051,.023,bark)
			var body=Node3D.new()
			add_child(body)
			model(body,torso_mesh)
			var feet=model(body,feet_mesh)
			feet.position=Vector3(-.07,-.05,0)
			var left=model(body,wings[0])
			var right=model(body,wings[1])
			var meadow=Vector3(-13,0,56) if flock==0 else Vector3(14,0,68)
			var patch=meadow+direction*(2.+.30*rank)
			birds.append({"body":body,"wings":[left,right],"feet":feet,
				"perch":perch+Vector3.UP*.35,"patch":patch+Vector3.UP*.31,
				"phase":rng.randf()*TAU,"offset":rng.randf_range(-.42,.42),"activity":""})
	model(self,branches.finish())
	build_wolves()

func build_wolves()->void:
	var b=Builder.new()
	var fur=Color("#766f62")
	var ruff=Color("#ac9e85")
	var dark=Color("#514e49")
	b.loft([Vector4(-.67,.66,.08,.09),Vector4(-.53,.70,.20,.16),
		Vector4(-.22,.69,.19,.14),Vector4(.09,.70,.245,.18),
		Vector4(.36,.79,.26,.17),Vector4(.52,.88,.19,.135),
		Vector4(.62,.96,.11,.10)],fur,ruff)
	var tail_base=Vector3(-.55,.76,.012)
	var tail_tip=Vector3(-.95,.41,.045)
	b.tube(tail_base,tail_tip,.085,.10,fur)
	b.tube(tail_tip,Vector3(-1.13,.32,.06),.10,.015,dark)
	var body_mesh=b.finish()
	b=Builder.new()
	b.loft([Vector4(-.12,0,.13,.13),Vector4(.02,.05,.16,.13),
		Vector4(.17,.032,.12,.10),Vector4(.32,-.02,.068,.075),
		Vector4(.42,-.03,.047,.052)],fur,ruff)
	b.ellipsoid(Vector3(.415,-.013,0),Vector3(.044,.04,.056),HOOF)
	for side in [-1,1]:
		var ear=Vector3(-.015,.14,side*.082)
		b.tube(ear,ear+Vector3(-.045,.16,side*.03),.072,.003,dark,5)
		b.ellipsoid(Vector3(.15,.069,side*.107),Vector3(.024,.015,.011),HOOF)
	var head_mesh=b.finish()
	var leg_meshes=[]
	for hind in [false,true]:
		b=Builder.new()
		var knee=Vector3(.08 if hind else -.03,-.27,0)
		var hock=Vector3(-.09 if hind else -.035,-.48,0)
		var paw=Vector3(-.04 if hind else .015,-.61,0)
		b.tube(Vector3.ZERO,knee,.096 if hind else .077,.045,fur)
		b.tube(knee,hock,.047,.029,ruff)
		b.tube(hock,paw,.032,.028,ruff)
		b.ellipsoid(paw+Vector3(.035,-.009,0),Vector3(.070,.032,.039),dark)
		leg_meshes.append(b.finish())
	for i in 2:
		var body=Node3D.new()
		add_child(body)
		model(body,body_mesh)
		var muzzle=model(body,head_mesh)
		muzzle.position=Vector3(.54,.94,0)
		var legs=[]
		for hind in [0,1]:
			for side in [-1,1]:
				var limb=model(body,leg_meshes[hind])
				limb.position=Vector3(-.43 if hind else .28,.65,side*.107)
				legs.append(limb)
		wolves.append({"body":body,"head":muzzle,"legs":legs})

func animate_wolves(elapsed:float)->void:
	for i in wolves.size():
		var wolf=wolves[i]
		var h=fposmod(hour+i*.4,24.)
		# Dusk to dawn patrol starts and ends at the den; fade into a folded resting pose.
		var since_dusk=fposmod(h-17.,24.)
		var progress=clampf(since_dusk/14.,0.,1.)
		var active=smoothstep(0.,.055,progress)*(1.-smoothstep(.945,1.,progress))
		var theta=progress*TAU*2.
		var home=WOLF_DEN+Vector3(i*2.,0,i*1.15)
		var body:Node3D=wolf.body
		body.position=home+Vector3(7.5*sin(theta),-.39*(1.-active),3.8*(1.-cos(theta)))
		body.rotation.y=atan2(-3.8*sin(theta),7.5*cos(theta))
		wolf.head.rotation.z=lerpf(-.48,-.08,active)+.038*sin(elapsed*1.3+i)
		for j in 4:
			var stride=sin(elapsed*4.4+i+[0.,PI,PI,0.][j])*.39
			wolf.legs[j].rotation.z=lerpf(1.23 if j<2 else -1.23,stride,active)

func animate_bird(bird:Dictionary,elapsed:float)->void:
	var h=fposmod(hour+bird.offset,24.)
	var perch:Vector3=bird.perch
	var patch:Vector3=bird.patch
	var body:Node3D=bird.body
	var start=perch
	var finish=patch
	var t=0.
	var activity="夜栖"
	if h>=5.5 and h<7.:
		t=(h-5.5)/1.5
		activity="飞行"
	elif (h>=7. and h<11.) or (h>=15. and h<18.):
		t=1.
		activity="觅食"
	elif (h>=11. and h<12.5) or (h>=18. and h<19.5):
		start=patch
		finish=perch
		t=(h-(11. if h<12.5 else 18.))/1.5
		activity="飞行"
	elif h>=12.5 and h<13.5:
		activity="午歇"
	elif h>=13.5 and h<15.:
		t=(h-13.5)/1.5
		activity="飞行"
	var arc=sin(PI*t)
	var span=smoothstep(0.,.22,arc)
	body.position=start.lerp(finish,smoothstep(0.,1.,t))+Vector3.UP*arc*4.8
	var yaw=atan2(start.z-finish.z,finish.x-start.x)
	body.rotation.y=lerp_angle(bird.phase,yaw,span)
	var peck=pow(maxf(0.,sin(elapsed*2.8+bird.phase)),4.) if activity=="觅食" else 0.
	body.rotation.z=-.56*peck
	bird.feet.rotation.z=-1.3*span-body.rotation.z
	var flap=.07+.55*sin(elapsed*5.2+bird.phase)
	for side in [-1,1]:
		var feather:Node3D=bird.wings[0 if side<0 else 1]
		feather.rotation.y=-side*1.30*(1.-span)
		feather.rotation.x=side*lerpf(.07,flap,span)
		feather.scale.z=lerpf(.48,1.,span)
	bird.activity=activity

func animate(elapsed:float,_dt:float)->void:
	animate_wolves(elapsed)
	for i in animals.size():
		var a=animals[i]
		var walk_t=elapsed*.072+a[4]
		var point:Vector3=a[1]+Vector3(cos(walk_t)*1.65,0,sin(walk_t)*1.25)
		var travelling=smoothstep(-.26,.55,sin(walk_t*.91+.45))
		# A wolf approaching the grazing herd makes the nearest deer lift their heads and back away.
		for wolf in wolves:
			var away=point-wolf.body.position
			away.y=0.
			var alert=1.-smoothstep(4.,10.,away.length())
			point+=away.normalized()*alert*2.8
			travelling=maxf(travelling,alert)
		a[0].position=point
		a[0].rotation.y=atan2(-cos(walk_t)*1.25,-sin(walk_t)*1.65)
		# Cervids flex at the neck while feeding; legs use two joint pivots.
		a[2].rotation.z=lerpf(-1.68,.09,travelling)+sin(elapsed*.75+i)*.045
		for j in 4:
			var phase=elapsed*1.75+a[4]+([0.,PI,PI,0.][j])
			a[3][j][0].rotation.z=sin(phase)*.16*travelling
			a[3][j][1].rotation.z=maxf(0.,-cos(phase))*.20*travelling
	for bird in birds:
		animate_bird(bird,elapsed)
