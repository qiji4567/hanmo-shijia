extends Node3D

const Builder := preload("res://atlas/local_mesh_builder.gd")
# On the front of Xu Wei's counter, between the third and fourth stock pots.
const COUNTER := Vector3(11.73, .832, .99)
# Radius and height, in metres, from foot to lip and down into the open throat.
const SECTION := [
	Vector2(.088,0.), Vector2(.094,.023), Vector2(.095,.056), Vector2(.122,.08),
	Vector2(.164,.14), Vector2(.188,.215), Vector2(.186,.288), Vector2(.169,.36),
	Vector2(.142,.398), Vector2(.11,.419), Vector2(.074,.438), Vector2(.063,.458),
	Vector2(.064,.519), Vector2(.086,.528), Vector2(.084,.55), Vector2(.069,.552),
	Vector2(.055,.537), Vector2(.05,.515), Vector2(.049,.461), Vector2(.065,.437),
	Vector2(.10,.416), Vector2(0.,.404)]
const SIDES := 40
const RATE := 22050
var vessel := MeshInstance3D.new()
var player := AudioStreamPlayer3D.new()
var motion: Tween
var recordings := {}
var placed := false
var on_counter := true
var transfer := 1.
var start_position := Vector3.ZERO
var start_yaw := 0.

func _ready() -> void:
	name = "许苇的旧榼"
	position = COUNTER
	process_mode = Node.PROCESS_MODE_ALWAYS
	var form := Builder.new()
	_throw_body(form)
	_make_ears(form)
	_mend_shoulder(form)
	vessel.mesh = form.finish()
	var clay := StandardMaterial3D.new()
	clay.vertex_color_use_as_albedo = true
	clay.vertex_color_is_srgb = true
	clay.roughness = .90
	clay.cull_mode = BaseMaterial3D.CULL_DISABLED
	vessel.material_override = clay
	add_child(vessel)
	player.unit_size = 5.
	player.max_distance = 30.
	player.volume_db = -4.
	vessel.add_child(player)

func focus_point() -> Vector3:
	return global_position + Vector3.UP * .30

func present(actor: Node3D, hand: Node3D, dt: float) -> void:
	var stage: String = actor.get_meta("evening_stage","duty")
	var at_stall := stage == "duty"
	var first := not placed
	var district := get_parent_node_3d()
	var destination := district.to_global(COUNTER) if district != null else COUNTER
	var yaw := 0.
	if not at_stall:
		# Keep the nearer ear level with the hand and the jar outside the knee.
		var side := signf(hand.position.x)
		var wrist := hand.to_global(Vector3(0.,-.48,-.045))
		destination = wrist + actor.global_basis.x.normalized()*side*.195 - Vector3.UP*.368
		yaw = actor.global_rotation.y
	if placed and at_stall != on_counter:
		start_position = global_position
		start_yaw = global_rotation.y
		transfer = 0.
	on_counter = at_stall
	placed = true
	visible = at_stall or (stage != "inside" and actor.is_visible_in_tree())
	transfer = move_toward(transfer,1.,clampf(dt,0.,.35)/1.1)
	if transfer < 1.:
		var eased := smoothstep(0.,1.,transfer)
		# Lift above the three neighbouring pots before lowering to the wrist.
		global_position = start_position.lerp(destination,eased) + Vector3.UP*.57*sin(PI*transfer)
		global_rotation.y = lerp_angle(start_yaw,yaw,eased)
	elif first or at_stall:
		global_position = destination
		global_rotation.y = yaw
	else:
		# Street actors pivot in place at corners; the hanging clay takes
		# a moment to catch up with a hand swinging across to the other side.
		global_position = global_position.move_toward(destination,2.8*dt)
		global_rotation.y = rotate_toward(global_rotation.y,yaw,6.*dt)

func _ring_point(section: Vector2, angle: float) -> Vector3:
	var radius := section.x
	var height := section.y
	# One slightly lifted pouring lip, pressed out of the wet rim.
	var lip := pow(maxf(0.,cos(angle+.54)),10.) * smoothstep(.496,.535,height)
	radius += .031*lip
	return Vector3(sin(angle)*radius,height+.014*lip,cos(angle)*radius)

func _throw_body(form) -> void:
	for i in range(SECTION.size()-1):
		var upper: Vector2 = SECTION[i+1]
		var lower: Vector2 = SECTION[i]
		for j in SIDES:
			var a := TAU*j/SIDES
			var b := TAU*(j+1)/SIDES
			var clay := Color("#ae6646")
			if i < 3: clay = Color("#784b36")
			elif i in [8,11,13]: clay = Color("#b77150")
			elif i >= 15: clay = Color("#6a4434").lerp(Color("#38251e"),(i-15)/6.)
			var stain := .06*(.5+.5*sin(a*3.+i*.28))
			clay = clay.darkened(stain)
			var p := _ring_point(lower,a)
			var q := _ring_point(lower,b)
			var r := _ring_point(upper,a)
			var s := _ring_point(upper,b)
			form.tri(p,r,q,clay)
			form.tri(q,r,s,clay)

func _make_ears(form) -> void:
	for side in [-1.,1.]:
		var points := [Vector2(.134,.399),Vector2(.182,.436),Vector2(.213,.409),
			Vector2(.22,.365),Vector2(.208,.327),Vector2(.174,.30)]
		for i in range(points.size()-1):
			var start: Vector2 = points[i]
			var end: Vector2 = points[i+1]
			form.tube(Vector3(side*start.x,start.y,0),Vector3(side*end.x,end.y,0),
				.016,.016,Color("#975939"),10)
			form.ellipsoid(Vector3(side*end.x,end.y,0),Vector3.ONE*.016,Color("#975939"))

func _outer_wall(y: float, angle: float, offset := .0015) -> Vector3:
	for i in range(1,16):
		var lo: Vector2 = SECTION[i-1]
		var hi: Vector2 = SECTION[i]
		if y <= hi.y:
			var radius := lerpf(lo.x,hi.x,inverse_lerp(lo.y,hi.y,y)) + offset
			return _ring_point(Vector2(radius,y),angle)
	return _ring_point(SECTION[15],angle)

func _mend_shoulder(form) -> void:
	var split := [Vector2(.545,.20),Vector2(.52,.20),Vector2(.514,.28),
		Vector2(.462,.26),Vector2(.447,.40),Vector2(.428,.32),
		Vector2(.413,.36),Vector2(.394,.30),Vector2(.366,.39),Vector2(.34,.37)]
	for i in range(split.size()-1):
		var a: Vector2 = split[i]
		var b: Vector2 = split[i+1]
		form.tube(_outer_wall(a.x,a.y),_outer_wall(b.x,b.y),.0024,.002,Color("#432b23"))
	var hole_a := _outer_wall(.387,.14)
	var hole_b := _outer_wall(.378,.62)
	for point in [hole_a,hole_b]:
		form.ellipsoid(point,Vector3.ONE*.010,Color("#4a3026"))
	var mid := _outer_wall(.381,.39,.014)
	form.tube(hole_a,mid,.005,.005,Color("#bba272"))
	form.tube(mid,hole_b,.005,.005,Color("#a88c59"))
	var knot := _outer_wall(.377,.58,.008)
	form.ellipsoid(knot,Vector3(.009,.009,.012),Color("#ae976a"))
	form.tube(knot,_outer_wall(.345,.68,.011),.003,.002,Color("#ac9064"))

func shake(has_pebble: bool) -> String:
	if motion != null: motion.kill()
	motion = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	motion.set_trans(Tween.TRANS_SINE)
	var from := vessel.rotation.z
	for tilt in [-.19,.23,-.16,.17,-.06,0.]:
		motion.tween_method(_rock_on_foot,from,tilt,.14)
		from = tilt
	if not recordings.has(has_pebble): recordings[has_pebble] = _rattle(has_pebble)
	player.stream = recordings[has_pebble]
	player.play()
	return "豆子沙沙响了两回，中间夹着一下低低的陶壁声。" if has_pebble else "细碎的豆子沙沙滚了两回，末尾还有一粒慢慢落下。"

func _rock_on_foot(tilt: float) -> void:
	vessel.rotation.z = tilt
	vessel.position.y = .088 * absf(sin(tilt))

func _rattle(has_pebble: bool) -> AudioStreamWAV:
	# Short grains strike in two loose groups. The pebble excites a lower,
	# longer resonance of this same vessel between them.
	var samples := PackedFloat32Array()
	samples.resize(roundi(1.15*RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 181
	for contact in 29:
		var start := (.19 if contact < 16 else .61) + rng.randf_range(0.,.17)
		if contact == 28: start = .87
		var offset := roundi(start*RATE)
		var pitch := rng.randf_range(1280.,2210.)
		var level := rng.randf_range(.08,.17)
		for frame in roundi(.045*RATE):
			var t := float(frame)/RATE
			var envelope := minf(t/.0007,1.) * exp(-t*132.)
			samples[offset+frame] += level * envelope * (.6*sin(TAU*pitch*t)+.4*rng.randf_range(-1.,1.))
	if has_pebble:
		var offset := roundi(.49*RATE)
		for frame in roundi(.18*RATE):
			var t := float(frame)/RATE
			var note := sin(TAU*342.*t)+.32*sin(TAU*839.*t)*exp(-t*26.)
			samples[offset+frame] += .59 * minf(t/.0018,1.) * exp(-t*32.) * note
	var pcm := PackedByteArray()
	pcm.resize(samples.size()*2)
	for i in samples.size(): pcm.encode_s16(i*2,roundi(clampf(samples[i],-1.,1.)*32767.))
	var sound := AudioStreamWAV.new()
	sound.mix_rate = RATE
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.data = pcm
	return sound
