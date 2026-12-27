extends Node3D
## A household keeps the same footprint, address and transform at all
## distances. Only the fine joinery is streamed around the active camera.
const NEAR=39.
const MOVE=2.
var cells:Dictionary
var span:float
var groups:Array[MultiMeshInstance3D]=[]
var last:=Vector3.INF
var active:=0

func build(batches:Dictionary,cell_size:float,models:Array[ArrayMesh],material:Material):
	cells=batches.duplicate()
	span=cell_size
	for model in models:
		var stand:=MultiMeshInstance3D.new()
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=model
		mm.instance_count=16
		mm.visible_instance_count=0
		stand.multimesh=mm
		stand.material_override=material
		stand.visible=false
		add_child(stand)
		groups.append(stand)

func _process(_dt:float):
	var camera=get_viewport().get_camera_3d()
	if camera and is_visible_in_tree():present(to_local(camera.global_position))

func present(eye:Vector3):
	if eye.distance_squared_to(last)<MOVE*MOVE:return
	last=eye
	active=0
	var lo:=Vector2i(((Vector2(eye.x,eye.z)-Vector2.ONE*NEAR)/span).floor())
	var hi:=Vector2i(((Vector2(eye.x,eye.z)+Vector2.ONE*NEAR)/span).floor())
	for i in groups.size():
		var stand=groups[i]
		var mm=stand.multimesh
		var near:Array[Transform3D]=[]
		for x in range(lo.x,hi.x+1):
			for y in range(lo.y,hi.y+1):
				var key:=Vector3i(x,y,i)
				if not cells.has(key):continue
				for pose:Transform3D in cells[key]:
					if pose.origin.distance_squared_to(eye)<=NEAR*NEAR:near.append(pose)
		stand.visible=not near.is_empty()
		if mm.instance_count<near.size():mm.instance_count=nearest_po2(near.size())
		mm.visible_instance_count=near.size()
		var bounds:=AABB()
		var local:AABB=mm.mesh.get_aabb()
		for j in near.size():
			mm.set_instance_transform(j,near[j])
			var box:AABB=near[j]*local
			bounds=box if j==0 else bounds.merge(box)
		if not near.is_empty():stand.custom_aabb=bounds.grow(.28)
		active+=near.size()
