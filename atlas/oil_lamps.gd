extends Node3D

var flames:Array[MeshInstance3D]=[]
var pools:Array[OmniLight3D]=[]
var lamps_lit:=false

func build(layout:Dictionary={},land=null)->void:
	var bronze:=StandardMaterial3D.new()
	bronze.albedo_color=Color("#776443")
	bronze.metallic=.64
	bronze.roughness=.48
	var wick:=StandardMaterial3D.new()
	wick.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	wick.albedo_color=Color("#ffde8d")
	var bowl:=CylinderMesh.new()
	bowl.top_radius=.115
	bowl.bottom_radius=.045
	bowl.height=.054
	var stem:=CylinderMesh.new()
	stem.top_radius=.028
	stem.bottom_radius=.045
	stem.height=.34
	var foot:=CylinderMesh.new()
	foot.top_radius=.050
	foot.bottom_radius=.105
	foot.height=.043
	var flame_shape:=SphereMesh.new()
	flame_shape.radius=.013
	flame_shape.height=.060
	var spots:=[Vector3(12.55,.83,.37),Vector3(-9.48,.83,.38),Vector3(0,0,-26.),Vector3(2.9,0,41.)]
	for site:Dictionary in layout.get("sites",[]):
		if site.id not in ["market","tea","office","music","guesthouse","food"]: continue
		for side in [-1.,1.]:
			var offset:=Vector2(side*(site.size.x*.5-.87),site.size.y*.5+.16)
			var at:=preload("res://atlas/city_workstations.gd").world(site,offset)
			var ground:float=land.height_at(at.x,at.y) if land!=null else 0.
			spots.append(Vector3(at.x,ground+2.02,at.y))
	for spot:Vector3 in spots:
		var stand:=Node3D.new()
		add_child(stand)
		stand.position=spot
		for piece in [[foot,.021],[stem,.21],[bowl,.403],[flame_shape,.457]]:
			var model:=MeshInstance3D.new()
			model.mesh=piece[0]
			model.position.y=piece[1]
			model.material_override=wick if piece[0]==flame_shape else bronze
			stand.add_child(model)
			if piece[0]==flame_shape:
				model.position.x=.083
				model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				flames.append(model)
		var light:=OmniLight3D.new()
		light.position=Vector3(.083,.56,0)
		light.light_color=Color("#ffc077")
		light.omni_range=6.7 if spot.y>1.8 else 5.5
		light.shadow_enabled=true
		light.shadow_bias=.04
		light.distance_fade_enabled=true
		light.distance_fade_begin=40.
		light.distance_fade_length=8.
		stand.add_child(light)
		pools.append(light)
	update(1.,0.)

func update(sun_height:float, seconds:float)->void:
	var strength:=1.-smoothstep(-.12,.05,sun_height)
	if lamps_lit:
		lamps_lit = strength>.01
	else:
		lamps_lit = strength>.02
	for i in pools.size():
		var lit:=lamps_lit
		pools[i].visible=lit
		flames[i].visible=lit
		if lit:
			var flicker:=1.+.036*sin(seconds*7.4+i)+.018*cos(seconds*11.1+i*1.4)
			pools[i].light_energy=1.45*strength*flicker
			flames[i].scale.y=flicker
