extends SubViewportContainer
## A private, evenly lit fitting room using the same character as the village street.
const Folks = preload("res://atlas/district_households.gd")
const Resident = preload("res://atlas/village_resident.gd")
const Clothing = preload("res://life/clothing.gd")

var view := SubViewport.new()
var studio := Node3D.new()
var folk := Folks.new()
var camera := Camera3D.new()
var subject: Resident
var village: Dictionary
var person_id := ""
var dragging := false
var subject_angle := .21

func _init() -> void:
	custom_minimum_size = Vector2(220,230)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "左右拖动可转身"
	view.world_3d = World3D.new()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.msaa_3d = Viewport.MSAA_2X
	add_child(view)
	view.add_child(studio)
	studio.add_child(folk)
	folk.prepare_meshes()
	var lighting := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#425457")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e6e1d5")
	env.ambient_light_energy = .48
	lighting.environment = env
	studio.add_child(lighting)
	var key := DirectionalLight3D.new()
	key.light_color = Color("#fff0dc")
	key.light_energy = .73
	key.rotation_degrees = Vector3(-36, -142, 0)
	key.shadow_enabled = true
	studio.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("#cbdee8")
	fill.light_energy = .30
	fill.rotation_degrees = Vector3(-26, 38, 0)
	studio.add_child(fill)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(200,200)
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#4b5a5a")
	floor_material.roughness = 1.0
	var floor_piece := MeshInstance3D.new()
	floor_piece.mesh = floor_mesh
	floor_piece.material_override = floor_material
	floor_piece.position.y = -.003
	studio.add_child(floor_piece)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = 1.98
	camera.position = Vector3(0,1.37,-4.1)
	studio.add_child(camera)
	camera.current = true

func _ready() -> void:
	resized.connect(_redraw)
	visibility_changed.connect(_redraw)
	_sync()

func show_person(state: Dictionary, id: String) -> void:
	village = state
	person_id = id
	if is_node_ready(): _sync()

func _redraw() -> void:
	if is_inside_tree() and is_visible_in_tree():
		view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _sync() -> void:
	var person: Dictionary = village.get("people",{}).get(person_id,{})
	if is_instance_valid(subject) and (person.is_empty() or subject.person_id != person_id):
		folk.remove_child(subject)
		subject.queue_free()
		subject = null
	if person.is_empty():
		_redraw()
		return
	if subject == null:
		subject = Resident.new()
		folk.add_child(subject)
		subject.build(folk, person_id, person)
		subject.pose(0,"",false)
		subject_angle = .21
	subject.update_age(person.age_years)
	subject.dress(Clothing.outfit(village,person_id),folk)
	subject.rotation.y = subject_angle
	var center := .85 * subject.scale.y
	camera.size = maxf(1.70, 1.94 * subject.scale.y)
	camera.position.y = center + .70
	camera.look_at(Vector3(0,center,0),Vector3.UP)
	_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		accept_event()
	elif event is InputEventMouseMotion and dragging and is_instance_valid(subject):
		subject_angle += event.relative.x * .013
		subject.rotation.y = subject_angle
		_redraw()
		accept_event()
