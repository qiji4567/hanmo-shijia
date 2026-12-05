extends Node3D

signal inspect_requested(route: Dictionary, party: Dictionary)
const Layout = preload("res://atlas/road_layout.gd")
const COLORS := {"大马路":Color("#e9ac67"),"官马路":Color("#9dc8cd"),"民马路":Color("#f0df9d")}
const WIDTHS := {"大马路":8.0,"官马路":5.8,"民马路":3.8}
const PARTY_COLORS := {"马车":Color("#ab442e"),"驴车":Color("#6c5927"),"行人":Color("#334d5c")}
var layout := Layout.new()
var book
var terrain
var road_mesh := MeshInstance3D.new()
var dots := MultiMeshInstance3D.new()
var controls := HFlowContainer.new()
var route_picker := OptionButton.new()
var party_picker := OptionButton.new()
var observe := Button.new()
var waybill := Label.new()
var parties: Array = []
var time := 10.0

func setup(parent: Container) -> void:
	add_child(road_mesh)
	add_child(dots)
	parent.add_child(controls)
	parent.add_child(waybill)
	controls.visibility_changed.connect(func(): waybill.visible = controls.visible)
	party_picker.item_selected.connect(show_waybill)
	var legend := Label.new()
	legend.text = "大马路 · 赭　 官马路 · 青　 民马路 · 黄"
	legend.tooltip_text = "全国视角标出所选路线上的车马与行人。里程从下拉框中的首站算起。"
	controls.add_child(legend)
	controls.add_child(route_picker)
	controls.add_child(party_picker)
	observe.text = "到路上看"
	controls.add_child(observe)
	route_picker.item_selected.connect(func(_i: int): refresh_picker())
	observe.pressed.connect(func():
		if party_picker.selected >= 0: inspect_requested.emit(layout.routes[route_picker.selected], parties[party_picker.selected]))
	controls.hide()
	hide()

func reset(pairs: Array, roads, relief, distance: float) -> void:
	book = roads
	terrain = relief
	layout.build(pairs, book, relief)
	route_picker.clear()
	for route in layout.routes:
		route_picker.add_item("%s—%s · %s" % [route.a,route.b,book.road_class(route.a,route.b)])
	road_mesh.mesh = null
	if visible: show_layer(true,10.,distance)
	else: refresh_picker()

func show_layer(enabled: bool, hour: float, distance: float) -> void:
	visible = enabled
	controls.visible = enabled
	if not enabled: return
	if road_mesh.mesh == null and not layout.routes.is_empty():
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = true
		mat.render_priority = 3
		surface.set_material(mat)
		for route in layout.routes:
			var grade: String = book.road_class(route.a,route.b)
			var line: PackedVector2Array = route.points
			for i in range(1,line.size()):
				var normal: Vector2 = line[i].direction_to(line[i-1]).orthogonal() * WIDTHS[grade]*.02
				for p: Vector2 in [line[i-1]-normal,line[i-1]+normal,line[i]-normal,line[i]-normal,line[i-1]+normal,line[i]+normal]:
					surface.set_color(COLORS[grade])
					surface.add_vertex(Vector3(p.x,terrain.elevation(p.x,p.y)+.055,p.y))
		road_mesh.mesh = surface.commit()
	refresh(hour,distance)

func refresh(hour: float, distance: float) -> void:
	time = hour
	if not visible: return
	var positions := PackedVector3Array()
	var colors := PackedColorArray()
	# Use the selected service at overview scale so dots stay distinguishable.
	for i in layout.routes.size():
		if distance > 28. and i != route_picker.selected: continue
		var route := layout.routes[i]
		for party: Dictionary in book.traffic_on(route.a,route.b,time):
			var p := Layout.point_at(route,party.progress)
			positions.append(Vector3(p.x,terrain.elevation(p.x,p.y)+.10,p.y))
			colors.append(PARTY_COLORS[party.kind])
	if not dots.multimesh:
		var mark := SphereMesh.new()
		mark.radial_segments = 8
		mark.rings = 3
		var material := StandardMaterial3D.new()
		material.no_depth_test = true
		material.render_priority = 4
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		mark.material = material
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = mark
		dots.multimesh = multi
	var mm := dots.multimesh
	if mm.instance_count != positions.size(): mm.instance_count = positions.size()
	var size := clampf(distance*.0030,.016,.34)
	for i in positions.size():
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),positions[i]))
		mm.set_instance_color(i,colors[i])
	refresh_picker()

func refresh_picker() -> void:
	if party_picker.get_popup().visible: return
	var selected_id := str(party_picker.get_selected_metadata()) if party_picker.selected >= 0 else ""
	if route_picker.selected >= 0:
		var route: Dictionary = layout.routes[route_picker.selected]
		parties = book.traffic_on(route.a,route.b,time)
	else: parties = []
	party_picker.clear()
	for row: Dictionary in parties:
		party_picker.add_item("%d 班 · %s · %s · %s · %.1f 公里" % [party_picker.item_count+1,row.driver,row.kind,row.activity,row.km])
		party_picker.set_item_metadata(party_picker.item_count-1,row.id)
		if row.id == selected_id: party_picker.select(party_picker.item_count-1)
	observe.disabled = parties.is_empty()
	show_waybill(party_picker.selected)

func show_waybill(index: int) -> void:
	if index<0 or index>=parties.size():
		waybill.text = ""
		return
	var row: Dictionary = parties[index]
	waybill.text = "%s　籍贯%s　%s → %s" % [row.driver,row.home,row.origin,row.destination]
	if row.get("units",0)>0:
		waybill.text += "　%s %d份　%s交货，%s签收" % [row.cargo,row.units,row.pickup,row.dropoff]
	elif row.kind!="行人":
		waybill.text += "　空车"
	waybill.text += "　"+row.person_activity
	if row.animal_id!="": waybill.text += "　"+row.animal_name+" · "+row.animal_activity

