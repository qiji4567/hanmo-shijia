extends PopupPanel

const Wardrobe = preload("res://atlas/wardrobe.gd")
const GOLD := Color("#dec18c")
const PAPER := Color("#f1e7d4")
var townsfolk
var resident := OptionButton.new()
var identity := Label.new()
var number := SpinBox.new()
var selectors:Array[OptionButton] = []
var caption := Label.new()
var result := Label.new()
var stage := SubViewport.new()
var lens := Camera3D.new()
var close_view := false
var turntable := Node3D.new()
var preview:Node3D
var preview_arms := []
var preview_legs := []
var current := 1
var cloth_time := 0.

func setup(bar:Container, residents, font:Font) -> void:
	townsfolk=residents
	title="衣坊"
	exclusive=true
	transient=true
	theme=Theme.new()
	theme.default_font=font
	theme.default_font_size=16
	var panel := StyleBoxFlat.new()
	panel.bg_color=Color("#242d30")
	panel.border_color=Color("#978768")
	panel.set_border_width_all(1)
	for side in [SIDE_TOP,SIDE_LEFT,SIDE_BOTTOM,SIDE_RIGHT]: panel.set_content_margin(side,18)
	add_theme_stylebox_override("panel",panel)
	var entrance := Button.new()
	entrance.text="衣坊"
	entrance.pressed.connect(open)
	bar.add_child(entrance)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",22)
	add_child(columns)
	var left := VBoxContainer.new()
	columns.add_child(left)
	var holder := SubViewportContainer.new()
	holder.stretch=true
	holder.custom_minimum_size=Vector2(396,484)
	holder.size_flags_vertical=Control.SIZE_EXPAND_FILL
	holder.mouse_filter=Control.MOUSE_FILTER_STOP
	holder.gui_input.connect(rotate_view)
	left.add_child(holder)
	holder.add_child(stage)
	setup_stage()
	left.add_child(caption)
	caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	caption.modulate=GOLD
	var right := VBoxContainer.new()
	right.custom_minimum_size.x=306
	right.add_theme_constant_override("separation",9)
	columns.add_child(right)
	var top:=HBoxContainer.new()
	right.add_child(top)
	var title_line:=Label.new()
	title_line.text=townsfolk.settlement_name+"衣坊"
	title_line.add_theme_font_size_override("font_size",24)
	title_line.modulate=PAPER
	title_line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(title_line)
	add_button(top,"关闭",hide)
	for i in townsfolk.people.size():
		var person:Dictionary=townsfolk.resident_profile(i)
		resident.add_item("%s　·　%s" % [person.name,townsfolk.people[i][5]])
	right.add_child(resident)
	resident.item_selected.connect(select_resident)
	right.add_child(identity)
	identity.modulate=Color("#c1c7bf")
	identity.add_theme_font_size_override("font_size",14)
	right.add_child(HSeparator.new())
	var id_row := field(right,"衣样号")
	number.min_value=1
	number.max_value=Wardrobe.TOTAL
	number.step=1
	number.update_on_text_changed=false
	number.custom_arrow_step=1
	number.rounded=true
	number.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	id_row.add_child(number)
	number.value_changed.connect(func(v:float): show_outfit(roundi(v)))
	add_button(id_row,"另选一套",func(): show_outfit(1+posmod(current-1+randi_range(1,Wardrobe.TOTAL-1),Wardrobe.TOTAL)))
	var field_names:=["形制","染色","织纹","缘饰","腰饰"]
	for i in field_names.size():
		var row := field(right,field_names[i])
		var picker := OptionButton.new()
		picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(picker)
		for choice in Wardrobe.OPTIONS[i]: picker.add_item(choice)
		picker.item_selected.connect(change_detail.bind(i))
		selectors.append(picker)
	var foot := HBoxContainer.new()
	right.add_child(foot)
	add_button(foot,"转身",func(): turntable.rotate_y(PI/4.))
	var detail := Button.new()
	detail.text="近看"
	detail.pressed.connect(func():
		close_view=not close_view
		detail.text="全身" if close_view else "近看"
		frame_figure())
	foot.add_child(detail)
	var confirm := add_button(foot,"为此人换装",equip)
	confirm.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	result.add_theme_font_size_override("font_size",14)
	result.modulate=GOLD
	right.add_child(result)
	popup_hide.connect(func(): stage.render_target_update_mode=SubViewport.UPDATE_DISABLED)
	close_requested.connect(hide)
	hide()

func field(container:Container,text:String) -> HBoxContainer:
	var row := HBoxContainer.new()
	container.add_child(row)
	var label:=Label.new()
	label.text=text
	label.custom_minimum_size.x=60
	label.modulate=Color("#dfd5c5")
	row.add_child(label)
	return row

func add_button(container:Container, text:String, action:Callable) -> Button:
	var b := Button.new()
	b.text=text
	b.pressed.connect(action)
	container.add_child(b)
	return b

func setup_stage() -> void:
	stage.own_world_3d=true
	stage.render_target_update_mode=SubViewport.UPDATE_DISABLED
	stage.msaa_3d=Viewport.MSAA_2X
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#3e4c50")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#e6d9c8")
	env.ambient_light_energy=.53
	world.environment=env
	stage.add_child(world)
	stage.add_child(turntable)
	var floor_mesh:=CylinderMesh.new()
	floor_mesh.top_radius=.71
	floor_mesh.bottom_radius=.72
	floor_mesh.height=.08
	floor_mesh.radial_segments=72
	var base := Node3D.new()
	stage.add_child(base)
	var wood := StandardMaterial3D.new()
	wood.albedo_texture=preload("res://atlas/surfaces/brown_planks_03.jpg")
	wood.albedo_color=Color("#c9ac8a")
	wood.roughness=.75
	Wardrobe.mesh_part(base,floor_mesh,wood,Vector3(0,-.045,0))
	stage.add_child(lens)
	lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	frame_figure()
	lens.current=true
	for light_data in [[Vector3(-32,149,0),Color("#fff0da"),.91],[Vector3(-35,8,0),Color("#e3ebff"),.52]]:
		var light:=DirectionalLight3D.new()
		stage.add_child(light)
		light.rotation_degrees=light_data[0]
		light.light_color=light_data[1]
		light.light_energy=light_data[2]
		light.shadow_enabled=light_data[2]>.8
		light.directional_shadow_max_distance=5.
		light.shadow_bias=.035

func frame_figure() -> void:
	var height:=.84
	lens.size=2.12
	if close_view and preview:
		var head:Node3D=preview.get_meta("head")
		var stature:=preview.global_basis.y.length()
		height=head.global_position.y-.11*stature
		lens.size=.78*stature
		# Leave room for the widest headwear when the figure turns.
		for child in head.get_children():
			var part:=child as MeshInstance3D
			if not part or not part.mesh: continue
			var bounds:=part.get_aabb().size
			var width:=maxf(bounds.x*part.global_basis.x.length(),bounds.z*part.global_basis.z.length())
			lens.size=maxf(lens.size,width*1.34)
	lens.look_at_from_position(Vector3(.23,height+.28,-3.5),Vector3(0,height,0))

func open() -> void:
	if resident.item_count==0: return
	var selected:=maxi(0,resident.selected)
	resident.select(selected)
	select_resident(selected)
	popup_centered()
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS

func _process(dt:float) -> void:
	if not visible or preview==null: return
	cloth_time+=dt
	Wardrobe.drive_cloth(preview,preview_arms,.35+.25*sin(cloth_time*1.7),cloth_time,.12,preview_legs)

func rotate_view(event:InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		turntable.rotate_y(event.relative.x*.012)

func select_resident(i:int) -> void:
	resident.select(i)
	if preview: preview.free()
	var person:Dictionary=townsfolk.resident_profile(i)
	var role:String=townsfolk.people[i][5]
	current=int(townsfolk.people[i][0].get_meta("outfit"))
	var figure:Dictionary=townsfolk.make_resident(i,role,current)
	preview=figure.actor
	preview_arms=figure.arms
	preview_legs=figure.legs
	turntable.add_child(preview)
	turntable.rotation.y=.13
	frame_figure()
	identity.text="%d 岁　·　%s居民" % [person.age,townsfolk.settlement_name]
	show_outfit(current)

func show_outfit(id:int) -> void:
	current=clampi(id,1,Wardrobe.TOTAL)
	var digits:=Wardrobe.decode(current)
	number.set_value_no_signal(current)
	for i in selectors.size(): selectors[i].select(digits[i])
	if preview and preview.get_meta("outfit")!=current: Wardrobe.apply(preview,preview_arms,current)
	caption.text="%s%s　·　第 %06d 号" % [Wardrobe.DYES[digits[1]],Wardrobe.CUTS[digits[0]],current]
	result.text="身上所穿" if townsfolk.people[resident.selected][0].get_meta("outfit")==current else "试衣中"

func change_detail(choice:int,which:int) -> void:
	var digits:=Wardrobe.decode(current)
	digits[which]=choice
	show_outfit(Wardrobe.encode(digits))

func equip() -> void:
	if townsfolk.wear(resident.selected,current)==OK:
		result.text="已换装并保存"
	else:
		result.text="保存失败，请重试"
