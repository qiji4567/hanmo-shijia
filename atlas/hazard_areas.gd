extends MeshInstance3D

# Each ring follows the same atlas radius used to query affected settlements.
var displayed: Array[String] = []

func _ready() -> void:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.no_depth_test = true
	ink.albedo_color = Color("#ffac69cf")
	ink.render_priority = 4
	material_override = ink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func refresh(relief, events: Array) -> void:
	var ids: Array[String] = []
	for event in events: ids.append(event.id)
	if ids == displayed: return
	displayed = ids
	if events.is_empty():
		mesh = null
		return
	var rings := SurfaceTool.new()
	rings.begin(Mesh.PRIMITIVE_TRIANGLES)
	for event in events:
		var inner := PackedVector3Array()
		var outer := PackedVector3Array()
		for i in 41:
			var direction := Vector2.from_angle(i * TAU / 40.)
			for edge in [0,1]:
				var width := .93 if edge == 0 else 1.
				var p: Vector2 = event.position + direction * event.radius * width
				var vertex := Vector3(p.x, relief.elevation(p.x,p.y) + .08, p.y)
				if edge == 0: inner.append(vertex)
				else: outer.append(vertex)
		for i in 40:
			for vertex in [inner[i], outer[i], outer[i+1], inner[i], outer[i+1], inner[i+1]]:
				rings.add_vertex(vertex)
	mesh = rings.commit()
