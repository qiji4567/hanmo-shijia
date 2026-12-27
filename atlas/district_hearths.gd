extends Node3D

const PorchLamp = preload("res://atlas/porch_lamp.gd")
const GLOW = preload("res://atlas/hearth_glow.gdshader")
const VillageStreet = preload("res://atlas/village_street.gd")
var sites: Array[Dictionary] = []
var panes: MultiMesh
var flames: MultiMesh
var lamps: Array[OmniLight3D] = []
var plumes: Array[CPUParticles3D] = []
var world
var folk
var doors := MultiMesh.new()
var routines: Array = []
var delay := 0.
var last_hour := -1.

func build(architecture, people) -> void:
	folk = people
	world = folk.village_world
	routines = folk.street_evening.routines
	sites = architecture.hearth_sites
	doors.transform_format = MultiMesh.TRANSFORM_3D
	doors.mesh = BoxMesh.new()
	doors.instance_count = sites.size()*2
	var woodwork := MultiMeshInstance3D.new()
	woodwork.multimesh = doors
	woodwork.material_override = architecture.door_material
	add_child(woodwork)
	var wick := SphereMesh.new()
	wick.radius = .033
	wick.height = .115
	wick.radial_segments = 6
	wick.rings = 3
	panes = batch(BoxMesh.new(),sites.size()*2,false)
	flames = batch(wick,sites.size()*2,true)
	for i in sites.size():
		var site := sites[i]
		for j in 2: panes.set_instance_transform(i*2+j,site.panes[j])
		flames.set_instance_transform(i,Transform3D(Basis.IDENTITY,site.wick))
		var point: Vector3 = site.porch.origin
		site.phase = fposmod(absf(point.x*.37+point.z*.21), 1.)
		site.strength = 0.
		set_door(i,0.)
		site.assigned = folk.street_evening.households.has(site.porch.origin)
		if site.assigned:
			var flame := PorchLamp.place(self,site,folk.land)
			flames.set_instance_transform(i+sites.size(),flame)
			site.supper_wick = flame.origin
		if world != null:
			for house in VillageStreet.HOUSE_ROOMS:
				var room: String = VillageStreet.HOUSE_ROOMS[house]
				if point.distance_to(architecture.village_doors[room].origin) < 1.6:
					site.house = house
					site.room = room
					break
	# The nearest lamps light the person and the ground. Distant houses use
	# the same lit window and wick meshes without a light per dwelling.
	for i in 4:
		var light := OmniLight3D.new()
		light.light_color = Color("#ffb568")
		light.omni_range = 8.
		light.omni_attenuation = 1.12
		light.shadow_enabled = false
		add_child(light)
		light.hide()
		lamps.append(light)
	for i in 3:
		var smoke := make_smoke()
		add_child(smoke)
		plumes.append(smoke)

func set_door(i: int, angle: float) -> void:
	var site := sites[i]
	for leaf in 2:
		var side := -1. if leaf == 0 else 1.
		var hinge: Transform3D = site.door.translated_local(Vector3(side*.625,0,0))
		hinge = hinge.rotated_local(Vector3.UP,-side*angle)
		var panel := hinge.translated_local(Vector3(-side*.3125,1.10,0))
		panel.basis = panel.basis.scaled_local(Vector3(.617,2.20,.09))
		doors.set_instance_transform(i*2+leaf,panel)
	site.angle = angle

func batch(mesh: Mesh, count: int, is_flame: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var group := MultiMeshInstance3D.new()
	group.multimesh = mm
	var material := ShaderMaterial.new()
	material.shader = GLOW
	material.set_shader_parameter("flame",is_flame)
	group.material_override = material
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(group)
	return mm

func make_smoke() -> CPUParticles3D:
	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(.5,.5)
	puff.fill_to = Vector2(1.,.5)
	puff.gradient = Gradient.new()
	puff.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0)])
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = puff
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sheet := QuadMesh.new()
	sheet.material = mat
	sheet.size = Vector2(1.3,1.5)
	var p := CPUParticles3D.new()
	p.emitting = false
	p.local_coords = false
	p.amount = 15
	p.lifetime = 3.4
	p.mesh = sheet
	p.direction = Vector3.UP
	p.spread = 11.
	p.initial_velocity_min = .48
	p.initial_velocity_max = .74
	p.scale_amount_min = .68
	p.scale_amount_max = 1.25
	p.color_ramp = Gradient.new()
	p.color_ramp.offsets = PackedFloat32Array([0.,.17,.64,1.])
	p.color_ramp.colors = PackedColorArray([Color(.52,.46,.39,0),Color(.59,.55,.50,.31),Color(.64,.62,.59,.17),Color(.65,.65,.65,0)])
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func present(dt: float, hour: float, eye: Vector3, wind: Vector2) -> void:
	delay -= dt
	if delay > 0. and dt > 0. and absf(hour-last_hour) < .2: return
	delay = .20
	last_hour = hour
	var awake := {}
	if world != null:
		for person: Dictionary in world.state.people.values():
			if person.alive and person.get("daily_action","") not in ["sleep","lodge"]:
				awake[person.place] = true
	var passing := PackedVector3Array()
	var lit_porches := {}
	for r: Dictionary in routines:
		if r.row[0].get_meta("doorway",false): passing.append(r.row[0].position)
		if r.stage in ["homeward","porch","entering","leaving"]: lit_porches[r.home.origin] = true
	if world != null:
		for actor in folk.residents.values():
			if actor.get_meta("doorway",false): passing.append(actor.position)
	var lit: Array[int] = []
	var cooking: Array[int] = []
	var distances := PackedFloat32Array()
	var supper := -1
	var nearest := 14.*14.
	for i in sites.size():
		var site := sites[i]
		var p: float = site.phase
		var attended: bool = not site.has("house") or awake.has("home_"+str(site.house)) or awake.has(site.room)
		if site.assigned:
			attended = lit_porches.has(site.porch.origin)
		var evening := 1. if hour < 4.75 and (site.assigned or site.has("house")) else smoothstep(17.15+p*.45,18.05+p*.45,hour)
		if not site.assigned and not site.has("house"):
			evening *= 1.-smoothstep(20.8+p*2.65,21.5+p*2.4,hour)
		var dawn := smoothstep(4.85+p*.55,5.3+p*.55,hour)*(1.-smoothstep(6.,7.,hour))
		var strength := maxf(evening,dawn) if attended else 0.
		if dt > 0. and absf(strength-site.strength) > .15:
			strength = move_toward(site.strength,strength,.18)
		var color := Color(strength,p,0)
		for j in 2: panes.set_instance_custom_data(i*2+j,color)
		flames.set_instance_custom_data(i,color)
		if site.assigned:
			flames.set_instance_custom_data(i+sites.size(),color)
			var near := eye.distance_squared_to(site.supper_wick)
			if strength > .025 and near < nearest:
				nearest = near
				supper = i
		site.strength = strength
		var opens := false
		for pos in passing:
			if pos.distance_squared_to(site.door.origin) > 14.: continue
			var local: Vector3 = site.door.affine_inverse()*pos
			if absf(local.x) < 1.25 and local.z > -1.65 and local.z < 2.7:
				opens = true
				break
		var angle := move_toward(float(site.angle),1.3 if opens else 0.,.64)
		if not is_equal_approx(angle,site.angle): set_door(i,angle)
		var dist := eye.distance_squared_to(site.wick)
		distances.append(dist)
		if dist < 80.*80. and strength > .025: lit.append(i)
		var meal := (hour >= 17.+p and hour < 19.2+p) or (hour > 5.2+p and hour < 7.+p)
		if attended and meal and dist < 160.*160.: cooking.append(i)
	lit.sort_custom(func(a:int,b:int): return distances[a]<distances[b])
	cooking.sort_custom(func(a:int,b:int): return distances[a]<distances[b])
	for i in lamps.size():
		var light := lamps[i]
		# Reuse the last of four lights for the nearest occupied supper.
		var local := i == lamps.size()-1 and supper >= 0
		light.shadow_enabled = local
		if local:
			var site := sites[supper]
			light.visible = true
			light.position = site.supper_wick
			light.light_energy = 1.43*site.strength*(1.-smoothstep(9.,14.,sqrt(nearest)))
			light.light_color = Color("#ffc181")
			light.omni_attenuation = 1.24
			light.omni_range = 5.8
			light.shadow_bias = .032
			light.shadow_normal_bias = .41
			continue
		light.visible = i < lit.size()
		if light.visible:
			var site := sites[lit[i]]
			light.position = site.wick + site.porch.basis.z * .24
			light.light_color = Color("#ffb568")
			light.omni_range = 8.
			light.omni_attenuation = 1.12
			light.light_energy = 1.55*site.strength
	for i in plumes.size():
		var plume := plumes[i]
		if i >= cooking.size():
			plume.emitting = false
		else:
			var outlet: Vector3 = sites[cooking[i]].smoke
			if not outlet.is_equal_approx(plume.position):
				plume.position = outlet
				plume.restart()
			plume.gravity = Vector3(wind.x*.10,.26,wind.y*.10)
			plume.emitting = true
