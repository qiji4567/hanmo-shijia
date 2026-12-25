extends SceneTree

const Effects = preload("res://atlas/ground_weather.gd")
const Weather = preload("res://atlas/world_weather.gd")
const Synthesis = preload("res://atlas/weather_synthesis.gd")
var failed := false

func check(passed:bool,text:String) -> void:
	if passed: return
	failed = true
	printerr(text)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var effects := Effects.new()
	effects.rng.seed = 341
	root.add_child(effects)
	var local := {"kind":0,"precip":0.,"temp":17.,"wind":Vector2(2.,0.),"storm":0.}
	effects.present(.5,local,camera,0.)
	check(Weather.wind_caption(effects.wind.length())=="微风" and effects.wind_sound.playing and not effects.rain.emitting,
		"A dry breeze must move the local wind and play only the wind loop")
	local.precip = .12
	effects.present(.5,local,camera,0.)
	var fine_count:int = effects.rain.amount
	check(Weather.caption(local)=="绵绵细雨" and effects.rain.emitting and effects.drizzle_sound.playing and not effects.rain_sound.playing,
		"Fine rain below the travel weather threshold must have particles and its own audio")
	check(effects.rain.direction.x>0. and effects.rain.direction.y<0.,"Drops should follow the wind as they fall")
	local.merge({"kind":2,"precip":.86,"wind":Vector2(16.,4.),"storm":.84},true)
	effects.present(.5,local,camera,0.)
	check(Weather.caption(local)=="雷暴" and effects.rain.amount>fine_count and effects.rain_sound.playing,
		"A land thunderstorm must increase precipitation and start the heavy rain layer")
	check(is_inf(effects.thunder_at) and not effects.thunder_sound.playing,"Thunder must wait for a lightning strike")
	effects.present(effects.next_strike-effects.clock+.001,local,camera,0.)
	var delay:float = effects.thunder_at-effects.clock
	check(effects.flash>.1 and delay>.3 and is_equal_approx(delay,effects.strike_distance/Effects.SPEED_OF_SOUND),
		"A visible flash must schedule the sound using the same strike distance")
	var aim := Vector2(cos(effects.bolt_azimuth),sin(effects.bolt_azimuth))
	effects.present(delay*.55,local,camera,0.)
	check(effects.flash<.01 and not effects.thunder_sound.playing,"The flash should fade before the sound arrives")
	effects.present(delay*.45+.02,local,camera,0.)
	var sound_pos := effects.thunder_sound.global_position-camera.global_position
	check(effects.thunder_sound.playing and aim.dot(Vector2(sound_pos.x,sound_pos.z).normalized())>.99,
		"Thunder must come from the direction of its flash")
	var toggle := CheckButton.new()
	root.add_child(toggle)
	effects.connect_toggle(toggle)
	toggle.button_pressed = false
	check(not effects.wind_sound.playing and not effects.drizzle_sound.playing and not effects.rain_sound.playing and not effects.thunder_sound.playing,
		"The environment toggle must silence all weather layers")
	toggle.button_pressed = true
	effects.present(.15,local,camera,0.)
	effects.hide()
	check(not effects.wind_sound.playing and not effects.rain_sound.playing,"Hidden ground weather must be inaudible from the globe")
	effects.show()
	effects.present(.15,local,camera,0.)
	check(effects.rain_sound.playing,"Returning to the ground should resume weather audio")
	local.merge({"temp":-4.,"kind":4},true)
	effects.present(.4,local,camera,0.)
	check(effects.drop_material.get_shader_parameter("snow") and effects.rain.emitting and is_inf(effects.next_strike),
		"Snow must keep its own particles and cancel further thunder scheduling")
	var front := camera.global_position-camera.global_basis.z*4.
	check(absf(effects.rain.global_position.y-front.y)<effects.rain.emission_box_extents.y and effects.rain.preprocess>0.,
		"A new snow shower must fill eye level immediately")
	effects.roofs=[{"center":Vector3(0,3.2,0),"axis":Vector2.RIGHT,"rise":1.7,"half":Vector2(6.2,5.1)}]
	camera.global_position=Vector3(0,1.68,0)
	effects.select_roof(camera.global_position)
	check(effects.drop_material.get_shader_parameter("shelter_half")==Vector2(6.2,5.1),
		"Standing under a registered roof must shelter the local rain")
	camera.global_position=Vector3(96,1.68,96)
	effects.select_roof(camera.global_position)
	check(effects.drop_material.get_shader_parameter("shelter_half")==Vector2.ZERO,
		"A distant roof cell must not keep sheltering rain")
	check_pcm()
	effects.free()
	toggle.free()
	camera.free()
	# The audio mixer releases stopped playbacks on its next buffer.
	await create_timer(.15).timeout
	if not failed: print("PASS breeze, drizzle, land storm, delayed directional thunder, mute and synthesized audio")
	quit(int(failed))

func check_pcm() -> void:
	for label in ["wind","drizzle","rain","near_thunder","far_thunder"]:
		var sound := Synthesis.stream(label)
		var looped:bool = not label.ends_with("thunder")
		var bytes := sound.data
		var peak := 0
		for i in range(0,bytes.size(),174): peak = maxi(peak,absi(bytes.decode_s16(i)))
		check(sound.stereo==looped and (sound.loop_mode==AudioStreamWAV.LOOP_FORWARD)==looped
			and sound.get_length()>=6. and peak>750 and peak<32767,"Invalid synthesized PCM for "+label)
