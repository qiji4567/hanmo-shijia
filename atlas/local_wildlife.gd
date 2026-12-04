extends Node3D

const Fauna = preload("res://atlas/field_fauna.gd")
const Builder = preload("res://atlas/animal_mesh_builder.gd")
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
	# The croup, tucked flank and deeper brisket form one continuous hide.
	b.loft([Vector4(-.695,.90,.012,.014),Vector4(-.664,.90,.125,.095),
		Vector4(-.568,.904,.218,.164),Vector4(-.425,.905,.259,.191),
		Vector4(-.29,.889,.236,.172),Vector4(-.15,.875,.218,.151),
		Vector4(.005,.865,.249,.18),Vector4(.155,.857,.279,.196),
		Vector4(.282,.886,.30,.185),Vector4(.39,.925,.263,.156),
		Vector4(.456,.961,.191,.122),Vector4(.49,.984,.075,.061),Vector4(.498,.991,.003,.003)],COAT,BELLY,24)
	b.loft([Vector4(-.786,.874,.009,.012),Vector4(-.748,.900,.040,.039),
		Vector4(-.69,.947,.059,.054),Vector4(-.615,.976,.028,.034)],
		COAT.darkened(.2),Color("#e5d8bb"),16)
	return b.finish()

func deer_ear(b,side:float)->void:
	var base := Vector3(.262,.50,side*.060)
	var tip := Vector3(.134,.656,side*.211)
	var previous: Array[Vector3] = []
	for i in 9:
		var t := i/8.
		var arch := sin(PI*t)
		var mid := base.lerp(tip,t)+Vector3(.012*arch,.021*arch,0)
		var width := (.003+.057*pow(maxf(0.,arch),.76))*(1.-.15*t)
		var rim := Vector3(0,.72,-side*.66)*width
		var ring: Array[Vector3] = [mid+rim,mid+Vector3(-width*.44,0,0),mid-rim,mid+Vector3(-width*.72,0,0)]
		if i>0:
			for j in 4:
				var next := (j+1)%4
				var tint := Color("#9e7962").lerp(BELLY,.28*t) if j<2 else COAT
				b.tri(previous[j],ring[j],previous[next],tint)
				b.tri(previous[next],ring[j],ring[next],tint)
		previous = ring

func head(has_antlers:bool)->ArrayMesh:
	var b=Builder.new()
	b.loft([Vector4(-.119,.066,.115,.111),Vector4(-.063,.092,.177,.139),
		Vector4(.018,.161,.192,.137),Vector4(.107,.265,.165,.111),
		Vector4(.174,.373,.131,.095),Vector4(.224,.431,.113,.083),
		Vector4(.276,.462,.122,.091),Vector4(.327,.471,.124,.10),
		Vector4(.38,.461,.113,.096),Vector4(.423,.444,.095,.085),
		Vector4(.471,.427,.082,.070),Vector4(.523,.412,.067,.060),
		Vector4(.582,.400,.053,.054),Vector4(.624,.40,.031,.046)],COAT,BELLY,24)
	b.ellipsoid(Vector3(.609,.42,0),Vector3(.037,.028,.055),HOOF,16)
	for side in [-1.,1.]:
		deer_ear(b,side)
		var eye := Vector3(.388,.487,side*.092)
		b.ellipsoid(eye,Vector3(.032,.023,.009),COAT.darkened(.40),14)
		b.ellipsoid(eye+Vector3(.002,.001,side*.004),Vector3(.021,.016,.011),Color("#30241f"),16)
		b.ellipsoid(eye+Vector3(.008,.006,side*.013),Vector3(.003,.003,.002),Color("#ddd4bd"),8)
		b.ellipsoid(Vector3(.625,.427,side*.047),Vector3(.013,.008,.004),Color("#211f1d"),12)
		b.tube(Vector3(.52,.386,side*.057),Vector3(.613,.391,side*.046),.0028,.0017,HOOF,6)
		if has_antlers:
			var base := Vector3(.274,.55,side*.055)
			var brow := base+Vector3(-.024,.102,side*.046)
			var fork := brow+Vector3(-.101,.127,side*.077)
			var crown := fork+Vector3(-.117,.110,side*.055)
			var beam := [base,brow,fork,crown,crown+Vector3(-.012,.104,side*.039),
				crown+Vector3(.035,.193,side*.06)]
			for k in range(beam.size()-1):
				b.tube(beam[k],beam[k+1],.026-.0048*k,.0212-.0048*k,BONE,10)
			b.ellipsoid(base,Vector3(.040,.028,.034),BONE.darkened(.23),12)
			b.tube(brow,brow+Vector3(.072,.065,side*.017),.017,.010,BONE,9)
			b.tube(brow+Vector3(.072,.065,side*.017),brow+Vector3(.119,.15,side*.026),.010,.002,BONE,8)
			b.tube(crown,crown+Vector3(-.102,.12,side*.044),.014,.002,BONE,9)
	return b.finish()

func upper_leg(hind:bool)->ArrayMesh:
	var b=Builder.new()
	var knee := Vector3(-.092 if hind else .028,-.36,0)
	var joint := Vector3(.073 if hind else -.025,-.172,0)
	b.ellipsoid(Vector3(.006,-.018,0),Vector3(.116 if hind else .079,.147,.063),COAT,16)
	b.tube(Vector3.ZERO,joint,.097 if hind else .066,.058,COAT,14)
	b.ellipsoid(joint,Vector3(.065,.066,.051),COAT,14)
	b.tube(joint,knee,.058,.030,COAT,14)
	b.ellipsoid(knee,Vector3(.039,.055,.032),COAT,12)
	return b.finish()

func lower_leg(hind:bool)->ArrayMesh:
	var b=Builder.new()
	var ankle=Vector3(.067 if hind else -.017,-.36,0)
	var toe=ankle+Vector3(.043,-.074,0)
	b.tube(Vector3.ZERO,ankle,.031,.016,BELLY,12)
	b.ellipsoid(ankle,Vector3(.025,.032,.022),COAT,12)
	b.tube(ankle,toe,.022,.020,COAT.darkened(.18),12)
	for side in [-1.,1.]:
		b.ellipsoid(toe+Vector3(.016,-.004,side*.012),Vector3(.042,.023,.0115),HOOF,12)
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
	for i in 9:
		var t=i/8.
		var a=front.lerp(back,t*.80)
		var end=tip+Vector3(-.24*t,-.036*sin(PI*t),-side*.29*pow(t,1.35))
		Fauna.flight_feather(b,a,end,.041,Color("#414d50").lerp(slate,t))
	return b.finish()

func build(seed_value:int)->void:
	rng.seed=seed_value
	coat_material.vertex_color_use_as_albedo=true
	coat_material.vertex_color_is_srgb=true
	coat_material.roughness=.93
	coat_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var pelt=ShaderMaterial.new()
	pelt.shader=preload("res://atlas/country_pelt.gdshader")
	var spotted:ShaderMaterial=pelt.duplicate()
	spotted.set_shader_parameter("spots",true)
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
		model(body,base).material_override=spotted
		var neck=model(body,heads[1 if i==0 else 0])
		neck.material_override=pelt
		neck.position=Vector3(.34,.93,0)
		var legs=[]
		for hind in [0,1]:
			for side in [-1,1]:
				var hip=model(body,ups[hind])
				hip.material_override=pelt
				hip.position=Vector3(-.43 if hind else .27,.82,side*.094)
				var ankle=model(hip,lows[hind])
				ankle.material_override=pelt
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
