extends SceneTree

const World = preload("res://life/village_world.gd")
const Preview = preload("res://life/wardrobe_preview.gd")
const Clothing = preload("res://life/clothing.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var world := World.new()
	world.setup(190)
	var preview := Preview.new()
	preview.show_person(world.state,"he_zhao")
	root.add_child(preview)
	assert(preview.view.world_3d != root.world_3d)
	assert(preview.subject.worn == Clothing.outfit(world.state,"he_zhao"))
	var adult_height := preview.subject.scale.y
	var adult_head := preview.subject.head.scale.y
	var complexion := preview.subject.skin_tone.albedo_color
	var actor := preview.subject
	assert(world.act("he_zhao","daily_rest") == "")
	var shoes_key: String = world.state.people.he_zhao.dressed.shoes
	assert(Clothing.act(world.state,"he_zhao","remove_"+shoes_key) == "")
	preview.show_person(world.state,"he_zhao")
	assert(preview.subject == actor and not actor.layers.shoes[0].visible)
	preview.show_person(world.state,"he_miao")
	assert(preview.subject.person_id == "he_miao")
	assert(preview.subject.scale.y < adult_height and preview.subject.head.scale.y > adult_head)
	preview.show_person(world.state,"he_zhao")
	assert(preview.subject.skin_tone.albedo_color == complexion)
	assert(not preview.subject.layers.shoes[0].visible)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	preview._gui_input(click)
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(100,0)
	var initial_direction := preview.subject.rotation.y
	preview._gui_input(drag)
	assert(absf(preview.subject.rotation.y-initial_direction) > 1.)
	preview.show_person(world.state,"")
	assert(preview.subject == null)
	preview.free()
	print("PASS private wardrobe viewport, live outfit, identity, childhood proportions and turning")
	quit()
