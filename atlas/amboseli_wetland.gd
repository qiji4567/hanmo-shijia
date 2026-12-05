extends Node3D
## An African fish eagle watching an open patch of the Amboseli marsh.
## Local occurrence: 2018 Kenya Waterbird Count, Amboseli. Hunting: The Peregrine Fund, African Fish-eagle.
const Eagle = preload("res://atlas/african_fish_eagle.gd")
const Builder = preload("res://atlas/local_mesh_builder.gd")
const Land = preload("res://atlas/amboseli_land.gd")
const PERCH := "枝头望鱼"
const SWOOP := "低飞探爪"
const RETURN := "空爪折返"
const CARRY := "携鱼回枝"
const EAT := "枝头撕食"
const REST := "食后歇息"
const FISH_COUNT := 8
const OUT_SECONDS := 3.2
const BACK_SECONDS := 3.8
const PERCH_TOP := Vector3(9.3,3.52,8.3)
var state := {}
var eagle := Eagle.new()
var fish: Array[MeshInstance3D] = []
var ripples: Array[MeshInstance3D] = []
var colors := StandardMaterial3D.new()

static func initial() -> Dictionary:
	return {"phase":PERCH,"time":0.,"elapsed":0.,"target":-1,"taken":0,"aim":Vector3.ZERO}

static func valid(data: Variant) -> bool:
	if not data is Dictionary or not data.has_all(["phase","time","elapsed","target","taken","aim"]): return false
	if data.phase not in [PERCH,SWOOP,RETURN,CARRY,EAT,REST]: return false
	for field in ["time","elapsed"]:
		if not data[field] is float or not is_finite(data[field]) or data[field]<0.: return false
	if not data.target is int or data.target < -1 or data.target>=FISH_COUNT: return false
	if not data.taken is int or data.taken<0 or data.taken >= (1<<FISH_COUNT): return false
	if not data.aim is Vector3 or not data.aim.is_finite(): return false
	if data.phase in [PERCH,REST]: return data.target==-1
	if data.target<0: return false
	if data.phase in [CARRY,EAT]: return bool(data.taken & (1<<data.target))
	return not bool(data.taken & (1<<data.target))

func _ready() -> void:
	colors.cull_mode = BaseMaterial3D.CULL_DISABLED
	colors.vertex_color_use_as_albedo = true
	colors.vertex_color_is_srgb = true
	colors.roughness = .85
	var wood := Builder.new()
	var base := Vector3(8.1,Land.ground_height(8.1,11.35)-.16,11.35)
	var fork := base+Vector3(.47,2.48,-.34)
	var bark := Color("#706450")
	wood.tube(base,fork,.21,.132,bark,10)
	var crown := fork+Vector3(-.22,1.22,.29)
	wood.tube(fork,crown,.127,.061,bark)
	wood.tube(crown,crown+Vector3(.18,.47,.24),.062,.016,bark.lightened(.05))
	var rest := PERCH_TOP-Vector3.UP*.025
	var elbow := fork.lerp(rest,.62)+Vector3(.10,.19,.15)
	wood.tube(fork,elbow,.12,.08,bark)
	wood.tube(elbow,rest,.08,.054,bark)
	wood.tube(rest,rest+Vector3(.17,-.018,-.54),.054,.018,bark.lightened(.06))
	wood.tube(base+Vector3(.33,1.76,-.25),base+Vector3(-.47,2.64,.66),.082,.022,bark)
	var snag := MeshInstance3D.new()
	snag.mesh = wood.finish()
	snag.material_override = colors
	add_child(snag)
	add_child(eagle)
	var swimmer := fish_mesh()
	var wake := wake_mesh()
	for id in FISH_COUNT:
		var body := MeshInstance3D.new()
		body.mesh = swimmer
		body.material_override = colors
		body.scale = Vector3.ONE*(.87+.09*(id%4))
		add_child(body)
		fish.append(body)
		var ring := MeshInstance3D.new()
		ring.mesh = wake
		ring.material_override = colors
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		ripples.append(ring)

func fish_mesh() -> ArrayMesh:
	var skin := Builder.new()
	skin.loft([Vector4(-.12,0,.016,.013),Vector4(-.055,.005,.057,.028),Vector4(.043,0,.063,.036),Vector4(.13,.002,.04,.026),Vector4(.17,0,.008,.01)],Color("#63786c"),Color("#c0c4a9"))
	skin.tri(Vector3(-.11,0,0),Vector3(-.205,.056,0),Vector3(-.20,-.048,0),Color("#62716a"))
	skin.tri(Vector3(-.085,.028,0),Vector3(-.06,.084,0),Vector3(.069,.041,0),Color("#58665a"))
	for side: float in [-1.,1.]:
		skin.ellipsoid(Vector3(.105,.019,side*.026),Vector3(.008,.009,.005),Color("#333b33"),6)
	return skin.finish()

func wake_mesh() -> ArrayMesh:
	var rings := Builder.new()
	for row in 2:
		for segment in 22:
			var a := Vector3(cos(segment*TAU/22.),0,sin(segment*TAU/22.))
			var b := Vector3(cos((segment+1)*TAU/22.),0,sin((segment+1)*TAU/22.))
			var radius := .26+.17*row
			var tint := Color("#91a396") if row==0 else Color("#617f74")
			rings.tri(a*radius,b*radius,a*(radius-.011),tint)
			rings.tri(b*radius,b*(radius-.011),a*(radius-.011),tint)
	return rings.finish()

func set_day(saved: Dictionary, days: int) -> void:
	if state.is_empty():
		state = saved if not saved.is_empty() else initial()
	if days>0:
		# This is an open channel. Other fish enter from further along the marsh.
		var taken: int = state.taken
		for id in FISH_COUNT:
			if taken & (1<<id):
				taken &= ~(1<<id)
				days -= 1
				if days==0: break
		state.taken = taken
		state.target = -1
		change_phase(PERCH)
	advance(0.)

func fish_point(id: int, time: float) -> Vector3:
	var phase := time*.19+id*1.94
	var z := 1.-id*.96+.92*cos(phase)
	var depth := .033+.20*(.5+.5*sin(time*.61+id*2.3))
	return Vector3(Land.bank(z)+3.9+.54*(id%3)+1.18*sin(phase),-depth,z)

func swimming_point(id: int) -> Vector3:
	var time: float = state.time
	var point := fish_point(id,time)
	var fright := 0.
	if state.phase==SWOOP:
		fright = smoothstep(OUT_SECONDS-.85,OUT_SECONDS-.2,state.elapsed)
	elif state.phase in [RETURN,CARRY]:
		fright = 1.-smoothstep(.2,2.3,state.elapsed)
	if fright<=0. or point.distance_squared_to(state.aim)>4.: return point
	var toward_bank := (PERCH_TOP-point).slide(Vector3.UP).normalized()
	var heading := (fish_point(id,time+.1)-point).slide(Vector3.UP).normalized()
	if heading.dot(toward_bank)>.12:
		# Fish facing the approaching shadow dart away and drop below talon reach.
		point -= (toward_bank*.33+Vector3.UP*.19)*fright
	return point

func change_phase(next: String) -> void:
	state.phase = next
	state.elapsed = 0.

func choose_fish() -> int:
	var closest := INF
	var target := -1
	for id in FISH_COUNT:
		if state.taken & (1<<id): continue
		var point := fish_point(id,state.time)
		var distance := point.distance_squared_to(PERCH_TOP)
		if point.y>=-.12 and distance<closest:
			closest = distance
			target = id
	return target

func advance(dt: float) -> void:
	state.time += dt
	state.elapsed += dt
	var id: int = state.target
	match state.phase:
		PERCH:
			if state.elapsed>=5.:
				id = choose_fish()
				if id>=0:
					state.target = id
					state.aim = fish_point(id,state.time)
					change_phase(SWOOP)
		SWOOP:
			if state.elapsed<OUT_SECONDS*.8:
				state.aim = fish_point(id,state.time)
			elif state.elapsed>=OUT_SECONDS:
				var p := swimming_point(id)
				# Once the legs reach forward the bird has committed to this patch of water.
				var grasp := contact_point()
				if p.y >= -.15 and p.distance_to(grasp)<.37:
					state.taken |= 1<<id
					change_phase(CARRY)
				else:
					change_phase(RETURN)
		RETURN,CARRY:
			if state.elapsed>=BACK_SECONDS:
				if state.phase==CARRY:
					change_phase(EAT)
				else:
					state.target = -1
					change_phase(PERCH)
		EAT:
			if state.elapsed>=12.:
				state.target = -1
				change_phase(REST)
	update_bodies()

func contact_point() -> Vector3:
	var aim: Vector3 = state.aim
	return Vector3(aim.x,-.035,aim.z)

func update_bodies() -> void:
	var point := PERCH_TOP
	var heading := Vector3(-.8,0,-7)
	var spread := 0.
	var tuck := 0.
	var beat := sin(float(state.time)*8.1)
	var pitch := 0.
	if state.phase==SWOOP:
		var t := clampf(state.elapsed/OUT_SECONDS,0.,1.)
		heading = contact_point()-PERCH_TOP
		point = PERCH_TOP.lerp(contact_point(),t)+Vector3.UP*sin(PI*t)*.78
		spread = smoothstep(0.,.15,t)
		tuck = spread*(1.-smoothstep(.56,.86,t))
		pitch = -.40*sin(PI*t)
		beat *= 1.-smoothstep(.20,.55,t)
	elif state.phase in [CARRY,RETURN]:
		var t := clampf(state.elapsed/BACK_SECONDS,0.,1.)
		var start := contact_point()
		var approach := (start-PERCH_TOP).slide(Vector3.UP).normalized()
		var first := start+approach*3.2+Vector3.UP*.68
		var second := PERCH_TOP+Vector3(5.8,.4,-1.1)
		point = start.bezier_interpolate(first,second,PERCH_TOP,t)
		heading = start.bezier_derivative(first,second,PERCH_TOP,t)
		spread = 1.-smoothstep(.84,1.,t)
		tuck = spread if state.phase==RETURN else 0.
		pitch = -.14*sin(PI*t)
	elif state.phase in [EAT,REST]:
		heading = Vector3(-5.8,0,1.1)
	eagle.position = point
	eagle.rotation = Vector3(0,-atan2(heading.z,heading.x),pitch)
	var bite := sin(float(state.time)*2.6) if state.phase==EAT else beat
	eagle.pose(spread,bite,state.phase==EAT,tuck)
	eagle.head.rotation.y = .47*sin(float(state.time)*.64) if state.phase in [PERCH,REST] else 0.
	for id in FISH_COUNT:
		var carried: bool = id==state.target and state.phase in [CARRY,EAT]
		var swimming: bool = (state.taken & (1<<id))==0
		var fish_pos := swimming_point(id)
		fish[id].visible = swimming or carried
		if carried:
			if state.phase==EAT:
				fish[id].position = point+heading.normalized()*.10+Vector3.UP*.031
			else:
				fish[id].position = point+Vector3(0,-.028,0)
			fish[id].rotation.y = eagle.rotation.y+.7
			fish[id].rotation.x = .87
			var size := .87+.09*(id%4)
			if state.phase==EAT: size *= lerpf(1.,.16,clampf(state.elapsed/12.,0.,1.))
			fish[id].scale = Vector3.ONE*size
		elif swimming:
			fish[id].position = fish_pos
			var dir := fish_point(id,state.time+.1)-fish_pos
			fish[id].rotation = Vector3(0,-atan2(dir.z,dir.x),0)
			fish[id].scale = Vector3.ONE*(.87+.09*(id%4))
		var wake := ripples[id]
		wake.visible = swimming and fish_pos.y>-.112
		if wake.visible:
			wake.position = Vector3(fish_pos.x,.009,fish_pos.z)
			wake.scale = Vector3.ONE*(.55+.70*(1.+fish_pos.y/.112))
