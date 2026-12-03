extends Node3D

var hearth_light:=OmniLight3D.new()
var smoke:=CPUParticles3D.new()
var steam:=CPUParticles3D.new()
var next_update:=0.
var time:=0.

func build(stove:Transform3D,chimney:Vector3,steam_source:Vector3)->void:
	add_child(hearth_light)
	hearth_light.position=stove*Vector3(0,.75,.43)
	hearth_light.light_color=Color("#ff9b4f")
	hearth_light.light_energy=.84
	hearth_light.omni_range=2.4
	hearth_light.shadow_enabled=true
	hearth_light.distance_fade_enabled=true
	hearth_light.distance_fade_begin=32.
	hearth_light.distance_fade_length=12.
	var texture:=_vapour_texture()
	_plume(smoke,chimney,texture,false)
	_plume(steam,steam_source,texture,true)

func _vapour_texture()->Texture2D:
	var noise:=FastNoiseLite.new()
	noise.seed=91
	noise.frequency=.065
	noise.fractal_octaves=3
	var stamp:=Image.create(48,48,false,Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var radius:=Vector2(x-23.5,y-23.5).length()/23.5
			var mottling:=noise.get_noise_2d(x,y)
			var alpha:float=clampf(1.-radius+ .26*mottling,0.,1.)*(1.-smoothstep(.80,1.,radius))
			stamp.set_pixel(x,y,Color(1.,1.,1.,alpha*.68))
	stamp.generate_mipmaps()
	return ImageTexture.create_from_image(stamp)

func _plume(particles:CPUParticles3D,origin:Vector3,mask:Texture2D,is_steam:bool)->void:
	var billboard:=StandardMaterial3D.new()
	billboard.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	billboard.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	billboard.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	billboard.vertex_color_use_as_albedo=true
	billboard.albedo_texture=mask
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*(.55 if is_steam else 1.2)
	quad.material=billboard
	particles.mesh=quad
	particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.position=origin
	particles.amount=14 if is_steam else 24
	particles.lifetime=1.85 if is_steam else 4.9
	particles.preprocess=particles.lifetime
	particles.direction=Vector3(.12,1.,.03)
	particles.spread=13.
	particles.gravity=Vector3(.12 if is_steam else .21,.13,.04)
	particles.initial_velocity_min=.33 if is_steam else .68
	particles.initial_velocity_max=.57 if is_steam else .98
	particles.angle_min=-180.
	particles.angle_max=180.
	particles.angular_velocity_min=-18.
	particles.angular_velocity_max=18.
	particles.scale_amount_min=.72
	particles.scale_amount_max=1.18
	var growth:=Curve.new()
	growth.add_point(Vector2(0,.27))
	growth.add_point(Vector2(1.,1.))
	particles.scale_amount_curve=growth
	var tone:=Color("#eee7d6") if is_steam else Color("#a99d91")
	var fade:=Gradient.new()
	fade.offsets=PackedFloat32Array([0.,.18,.55,1.])
	fade.colors=PackedColorArray([Color(tone,0.),Color(tone,.28 if is_steam else .43),Color(tone,.18),Color(tone,0.)])
	particles.color_ramp=fade
	particles.local_coords=false
	add_child(particles)

func _process(delta:float)->void:
	time+=delta
	next_update-=delta
	if next_update>0.: return
	next_update=.18
	var camera:=get_viewport().get_camera_3d()
	var close:=camera!=null and is_visible_in_tree() and camera.global_position.distance_to(smoke.global_position)<190.
	var district=get_parent()
	if district.get("townsfolk")!=null:
		var hour:float=district.townsfolk.current_hour
		close=close and hour>=4.0 and hour<21.
	smoke.emitting=close
	steam.emitting=close
	hearth_light.visible=close
	hearth_light.light_energy=.84+.07*sin(time*7.1)+.04*cos(time*11.2)
