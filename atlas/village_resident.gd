extends Node3D
const MealBowl=preload("res://atlas/meal_bowl.gd")
## A local presentation of one register entry. All holdings and actions belong to the world.
const Detail=preload("res://luoyang/person.gd")
var near_body:Detail
var ground_height:=Callable()
var distant_parts: Array=[]
var near_style:=0
var high_detail:=false
var person_id: String
var head := Node3D.new()
var hair_bun: MeshInstance3D
var skin_tone: StandardMaterial3D
var hair_tone: StandardMaterial3D
var collar_inset: MeshInstance3D
var forms: Dictionary
var frame_width := 1.
var years_seen := -1
var layers := {"inner": [], "trousers": [], "coat": [], "hat": [], "shoes": [], "wrap": []}
var worn := {}
var arms := []
var thighs := []
var knees := []
var pick_area := Area3D.new()
var phase := 0.0
var lantern: MeshInstance3D
var lamp_hook: MeshInstance3D
var bowl: MeshInstance3D
var field_tools: Node3D
var shuttle: MeshInstance3D
var spindle:Node3D
var grain_tray:Node3D
var figure := Node3D.new()
var kneeling := 0.
var last_pose := -1.
var in_row:=false
var row_pivot:=0.

func _joint(parent: Node3D, offset: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = offset
	parent.add_child(joint)
	return joint

func _cloth(slot: String, part: MeshInstance3D) -> void:
	layers[slot].append(part)

func _part(folk, parent: Node3D, shape: String, fabric: String, slot := "", where := Vector3.ZERO, cut := Vector3.ONE) -> MeshInstance3D:
	var mesh: Mesh = forms[shape] if forms.has(shape) else folk.ball
	var part: MeshInstance3D = folk.piece(parent,mesh,fabric,where,cut)
	distant_parts.append(part)
	if fabric == "skin": part.material_override = skin_tone
	elif fabric == "hair": part.material_override = hair_tone
	if slot != "": _cloth(slot,part)
	return part

func build(folk, id: String, record: Dictionary) -> void:
	person_id = id
	near_style=1+3*posmod(id.hash(),2) if record.get("sex")=="女" else (2 if record.age_years>=52 else 3)
	name = id
	set_meta("person_id",id)
	forms = folk.resident_forms()
	var variation := posmod(id.hash(),11)
	phase = variation*.56
	skin_tone = folk.mats.skin.duplicate()
	var tones := [Color("#bf967a"),Color("#ba8c6f"),Color("#ad8064"),Color("#c9a288"),Color("#cea98d")]
	skin_tone.albedo_color = tones[posmod((id+"肤").hash(),tones.size())]
	hair_tone = folk.mats.hair.duplicate()
	frame_width = (.925 if record.get("sex") == "女" else 1.) + float(posmod((id+"骨").hash(),13))*.009
	add_child(head)
	head.position = Vector3(0,1.401,-.008)
	update_age(record.age_years)
	_part(folk,self,"torso","skin")
	_part(folk,self,"ball","skin","",Vector3(0,1.383,.003),Vector3(.130,.158,.120))
	_part(folk,head,"head","skin")
	_part(folk,head,"hair","hair")
	var eye_spacing := .041 + float(posmod((id+"眉").hash(),8))*.001
	for side in [-1.,1.]:
		_part(folk,head,"ball","skin","",Vector3(.095*side,.103,.004),Vector3(.027,.055,.040))
		var eye := _part(folk,head,"ball","hair","",Vector3(eye_spacing*side,.124,-.084),Vector3(.037,.011,.012))
		eye.rotation.y = -.41*side
		var brow := _part(folk,head,"ball","hair","",Vector3(eye_spacing*side,.148,-.082),Vector3(.049,.011,.014))
		brow.rotation = Vector3(0,-.40*side,.07*side)
	_part(folk,head,"nose","skin","",Vector3(0,.094,-.088))
	_part(folk,head,"ball","lip","",Vector3(0,.048,-.084),Vector3(.041,.009,.011))
	var bun_width := .108 if record.get("sex") == "女" else .081
	hair_bun = _part(folk,head,"ball","hair","",Vector3(0,.246,.044),Vector3(bun_width,.073,bun_width))
	_part(folk,head,"cap","indigo","hat")
	_part(folk,head,"cap_band","trim","hat")
	_part(folk,self,"inner","ramie","inner").set_meta("undercoat",true)
	_part(folk,self,"inner_short","shirt_edge","inner").set_meta("undercoat",true)
	_part(folk,self,"inner_long","shirt_edge","inner").set_meta("undercoat",true)
	_part(folk,self,"coat","indigo","coat")
	_part(folk,self,"hem","trim","coat")
	collar_inset = _part(folk,self,"inset","linen","coat")
	_part(folk,self,"flap","trim","coat")
	_part(folk,self,"lapel_short","edge","coat")
	_part(folk,self,"lapel_long","edge","coat")
	_part(folk,self,"sash","sash","coat")
	_part(folk,self,"sash_end","sash","coat")
	_part(folk,self,"ball","sash","coat",Vector3(.122,.991,-.099),Vector3(.057,.045,.048))
	_part(folk,self,"swaddle","linen","wrap")
	_part(folk,self,"lapel_long","hemp","wrap",Vector3(0,-.033,-.042),Vector3(1.22,1,1.02))
	_part(folk,self,"ball","trouser","trousers",Vector3(0,.791,0),Vector3(.331,.273,.244))
	for side in [-1.,1.]:
		var thigh := _joint(self,Vector3(.089*side,.759,0))
		var knee := _joint(thigh,Vector3(0,-.360,0))
		thighs.append(thigh)
		knees.append(knee)
		_part(folk,thigh,"thigh","skin")
		_part(folk,thigh,"ball","skin","",Vector3(0,-.382,0),Vector3(.106,.10,.122))
		_part(folk,knee,"calf","skin")
		_part(folk,knee,"foot","skin")
		_part(folk,thigh,"trouser_top","trouser","trousers")
		_part(folk,thigh,"ball","trouser","trousers",Vector3(0,-.380,.002),Vector3(.148,.122,.175))
		_part(folk,knee,"trouser_calf","trouser","trousers")
		_part(folk,knee,"binding","ankle","trousers")
		_part(folk,knee,"sole","shoe","shoes")
		_part(folk,knee,"shoe","straw_upper","shoes")
		_part(folk,knee,"shoe_strap","straw_cord","shoes")
		var arm := _joint(self,Vector3(.165*side,1.290,-.001))
		arms.append(arm)
		arm.rotation.z = side*.145
		_part(folk,arm,"arm","skin")
		_part(folk,arm,"hand","skin")
		_part(folk,arm,"inner_sleeve","ramie","inner").set_meta("undercoat",true)
		_part(folk,arm,"wrist_cuff","ramie","inner").set_meta("exposed_cuff",true)
		_part(folk,arm,"sleeve","indigo","coat")
		_part(folk,arm,"cuff","trim","coat")
	var vessel := CylinderMesh.new()
	vessel.radial_segments = 12
	vessel.rings = 1
	vessel.top_radius = .088
	vessel.bottom_radius = .043
	vessel.height = .067
	bowl = folk.piece(arms[0],vessel,"madder",Vector3(0,-.50,-.045),Vector3.ONE)
	bowl.hide()
	if record.job == "织工":
		shuttle = folk.piece(arms[1],folk.ball,"reed",Vector3(0,-.48,-.045),Vector3(.048,.042,.23))
		shuttle.hide()
	if record.get("work_place","") == "field": field_tools = folk.field_tools(arms[1])
	if record.job == "更夫":
		lamp_hook = folk.piece(arms[0],folk.box,"reed",Vector3(0,-.58,-.03),Vector3(.025,.14,.025))
		lantern = folk.piece(arms[0],folk.box,"linen",Vector3(0,-.723,-.03),Vector3(.14,.18,.14))
		var glow := StandardMaterial3D.new()
		glow.albedo_color = Color("#b98b52")
		glow.emission_enabled = true
		glow.emission = Color("#ffd294")
		lantern.material_override = glow
	# Pose the whole clothed figure together when resting on folded legs.
	var parts := get_children()
	add_child(figure)
	for part in parts:
		part.reparent(figure,false)
	pick_area.collision_layer = 8
	pick_area.collision_mask = 0
	pick_area.set_meta("person_id", id)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .24
	shape.height = 1.68
	collision.shape = shape
	collision.position.y = .84
	pick_area.add_child(collision)
	add_child(pick_area)

func update_age(years: int) -> void:
	if years == years_seen: return
	years_seen = years
	var variation := posmod(person_id.hash(),11)
	var growth := clampf(years/16.,0.,1.)
	var height := .38 + growth*.62
	scale = Vector3(frame_width*(.94+growth*.06), .95+variation*.01, 1.) * height
	var head_growth := lerpf(1.62,1.,growth)
	var face_width := .92 + float(posmod((person_id+"颊").hash(),12))*.013
	head.scale = Vector3(head_growth*face_width,head_growth,head_growth)
	hair_tone.albedo_color = Color("#302b28").lerp(Color("#9f9a8f"),clampf((years-45.)/38.,0.,1.))

func dress(outfit: Dictionary, folk) -> void:
	if worn == outfit: return
	worn = outfit.duplicate()
	var winter: bool = worn.coat == "棉衣"
	hair_bun.visible = worn.get("hat","") == ""
	for slot in layers:
		for part: MeshInstance3D in layers[slot]:
			part.visible = worn.get(slot,"") != ""
			if part.has_meta("undercoat") and worn.coat != "": part.visible = false
			if part.has_meta("exposed_cuff") and worn.coat == "": part.visible = false
			if slot != "coat": continue
			if not part.has_meta("dye"):
				part.set_meta("cut",part.scale)
				part.set_meta("seam",part.position)
				part.set_meta("dye",part.material_override)
			var padding := Vector3(1.105,1.,1.13) if winter else Vector3.ONE
			part.scale = part.get_meta("cut") * padding
			part.position = part.get_meta("seam") * padding
			var dye: Material = part.get_meta("dye")
			if winter and dye == folk.mats.indigo: part.material_override = folk.mats.quilt
			elif winter and dye == folk.mats.trim: part.material_override = folk.mats.quilt_edge
			elif winter and dye == folk.mats.edge: part.material_override = folk.mats.quilt_lapel
			else: part.material_override = dye
	collar_inset.material_override = folk.mats.ramie if worn.get("inner","") != "" else skin_tone

func pose(t: float, action: String, walking: bool) -> void:
	var stride := sin(t*5.3+phase) if walking else 0.0
	if in_row:
		stride=.32*sin(t*PI/.96+phase) if row_pivot==0. else .24*sin(row_pivot*TAU*2.)
	var at_home := action.begins_with("porch_")
	var sit := at_home and not walking
	var target := 1. if sit else 0.
	var dt := maxf(0.,t-last_pose)
	kneeling = target if last_pose < 0. else move_toward(kneeling,target,dt*1.19)
	figure.position.y = -.59*kneeling
	last_pose = t
	action = action.trim_prefix("porch_")
	head.rotation.y = sin(t*.75+phase)*.15*kneeling
	head.rotation.x = sin(t*1.2+phase)*.05*kneeling
	if bowl != null: bowl.visible = action in ["eat","drink","tavern"] and not walking
	var hands_on_crop := action in ["sow","irrigate","weed","harvest","glean"]
	if field_tools != null:
		field_tools.visible = action in ["weed","harvest"]
		field_tools.get_node("Sickle").visible = action == "harvest"
		field_tools.get_node("Hoe").visible = action == "weed"
	figure.rotation.x = .17 + .06*sin(t*2.1+phase) if hands_on_crop and not walking else 0.
	if shuttle != null: shuttle.visible = action == "weave" and not walking
	if lantern != null:
		lantern.visible = action == "work"
		lamp_hook.visible = lantern.visible
	for i in 2:
		var step := stride * (1.0 if i == 0 else -1.0)
		thighs[i].rotation.x = lerpf(step*.28,1.55,kneeling)
		knees[i].rotation.x = lerpf(maxf(0.0,-step)*.31,-2.75,kneeling)
		var lift := .29*kneeling
		if action in ["eat","drink","tavern"]:
			lift = 1.15 + sin(t*1.8+phase)*.43 if i == 0 else .16
			if i == 0: bowl.rotation.x = -lift + .26
		elif hands_on_crop:
			lift = .54+.43*sin(t*2.1+phase+i*.5)
		elif action == "weave":
			lift = .66 + sin(t*2.6+phase+i*PI)*.29
		elif action == "home_play":
			lift = .35+.24*sin(t*2.8+phase+i*PI)
		elif action in ["work","treat","draw_water","glean"]:
			lift = -.32 + sin(t*2.1 + phase + i)*.22
		elif action in ["chat","buy","play","gamble"]:
			lift = -.18 + sin(t*1.35 + i)*.14
		arms[i].rotation.x = -step*.27 + lift


func update_detail(t:float,walking:bool,nearby:bool,action:="",job:="",visitor:=Vector3.INF):
	# Special inventory states keep their own layered clothing.
	var use_detail=nearby and years_seen>=14 and worn.get("coat","")=="短褐" and worn.get("shoes","")!="" and worn.get("hat","")==""
	if use_detail and near_body==null:
		near_body=Detail.new()
		figure.add_child(near_body)
		near_body.rotation.y=PI
		near_body.build(near_style,person_id.hash(),false)
		near_body.ground_height=ground_height
		if job=="织工":
			# Keep the same equipped garment. Change only this resident's
			# copy of the cloth materials, preserving gold trim and lining.
			var tinted={}
			for garment in near_body.rig.body_parts+[near_body.skirt]:
				for surface in garment.mesh.get_surface_count():
					var mat=garment.get_surface_override_material(surface)
					if mat.get_shader_parameter("mode") not in [4,5,7]:continue
					if mat!=near_body.folds and mat not in near_body.sleeves[0].materials and mat not in near_body.sleeves[1].materials:
						if not tinted.has(mat):tinted[mat]=mat.duplicate()
						mat=tinted[mat]
						garment.set_surface_override_material(surface,mat)
					mat.set_shader_parameter("woad",true)
	if use_detail!=high_detail:
		high_detail=use_detail
		near_body.visible=use_detail
		if not use_detail:
			MealBowl.restore(bowl)
			bowl.transform=Transform3D(Basis.IDENTITY,Vector3(0,-.50,-.045))
			if field_tools!=null:field_tools.transform=Transform3D(Basis.IDENTITY,Vector3(0,-.49,-.02))
			if shuttle!=null:shuttle.position=Vector3(.02,-.48,-.045)
		for piece in distant_parts:
			piece.layers=0 if use_detail else 1
	if grain_tray!=null:grain_tray.hide()
	if spindle!=null and (not use_detail or walking or action!="weave"):spindle.hide()
	if use_detail:
		near_body.age_face(years_seen)
		# The distant figure lowers its root. The near rig lowers its pelvis
		# instead, leaving both ankle IK targets in the ground frame.
		near_body.position.y=-figure.position.y
		near_body.kneel=smoothstep(0.,1.,kneeling)
		action=action.trim_prefix("porch_")
		var q=Vector2(position.x,position.z)-preload("res://atlas/disaster_scenery.gd").MILLET_PLOT
		near_body.uneven_ground=absf(minf(10.-absf(q.x),8.5-absf(q.y)))<1.3
		match action:
			"buy","chat","gamble","play":near_body.activity="talk"
			"drink","eat","weave":near_body.activity=action
			"tavern":near_body.activity="drink"
			"weed","sow","harvest","irrigate","glean":near_body.activity="farm"
			"work":near_body.activity={"摊主":"sell","更夫":"light","织工":"weave"}.get(job,"")
			_:near_body.activity=""
		if action in ["weed","harvest"] and field_tools!=null:
			near_body.activity="hoe" if action=="weed" else "reap"
			figure.rotation.x=0.
		if near_body.activity=="sell" and not walking and person_id=="lin_po":
			near_body.activity="sift"
		if shuttle!=null and action=="weave" and not walking:
			near_body.activity="thread"
			shuttle.hide()
		near_body.customer.target=visitor if near_body.activity=="sift" else Vector3.INF
		near_body.row_steps=in_row
		near_body.pivot=row_pivot
		if in_row:
			figure.rotation.x=0.
			if row_pivot!=0.:
				if near_body.activity=="reap":near_body.activity="carry_sickle"
				elif near_body.activity=="hoe":near_body.activity="carry_hoe"
		var dt=t-near_body.clock
		near_body.follow(t,position,0.,Vector2(arms[0].rotation.x,arms[1].rotation.x) if not walking else Vector2.ZERO,walking or (in_row and row_pivot==0.))

		if near_body.activity=="sift":
			if grain_tray==null:
				grain_tray=preload("res://atlas/grain_tray.gd").new()
				near_body.add_child(grain_tray)
			grain_tray.follow(near_body,dt)
		if bowl.visible:
			MealBowl.hold(bowl,near_body)
		if near_body.activity=="thread":
			if spindle==null:
				spindle=preload("res://luoyang/shuttle.gd").new()
				near_body.add_child(spindle)
				spindle.hide()
			spindle.follow(near_body,dt)
		if field_tools!=null and field_tools.visible:
			if near_body.activity=="hoe":near_body.grip_hoe(field_tools,Vector3(0,-.176,-.87))
			elif near_body.activity=="carry_hoe":near_body.carry_hoe(field_tools)
			elif near_body.activity in ["reap","carry_sickle"]:preload("res://atlas/harvest_sickle.gd").hold(near_body,field_tools)
			else:field_tools.global_position=near_body.palm(0)
			near_body.sleeve_haft(field_tools,field_tools.get_node("Sickle").visible)
		else:near_body.free_cuffs()
