extends RefCounted
## A transient texture for each harvested plot. Rows are MultiMesh instances,
## columns are stalk IDs shared by both LODs. No simulation state is mutated.
const BLADE=[Vector3(-.021,0.,-.299),Vector3(-.101,0.,-.33),Vector3(-.205,0.,-.306),Vector3(-.278,0.,-.22)]
var pixels:Image
var heights:ImageTexture
const Grain=preload("res://atlas/severed_grain.gd")
var pieces:Array[MeshInstance3D]=[]
var count:=0
var last_cut:=Vector3.ZERO

static func reset(stand:MultiMeshInstance3D):
	if not stand.has_meta("stubble"):return
	for piece in stand.get_meta("stubble").pieces:
		if is_instance_valid(piece):piece.queue_free()
	stand.remove_meta("stubble")
	stand.material_override.set_shader_parameter("has_stubble",false)
	stand.material_override.set_shader_parameter("stubble",null)

static func sweep(stand:MultiMeshInstance3D,tool:Node3D,body)->int:
	if body.activity!="reap" or not body.cutting or not tool.is_visible_in_tree():return 0
	if not stand.is_visible_in_tree() or stand.material_override.get_shader_parameter("crop_stage")!=4:return 0
	var origins:PackedVector3Array=stand.get_meta("grain_origins")
	var tips:PackedVector3Array=stand.multimesh.mesh.get_meta("stems")
	if origins.is_empty():return 0
	if not stand.has_meta("stubble"):
		var marks=load("res://atlas/cut_stalks.gd").new()
		marks.pixels=Image.create(tips.size(),origins.size(),false,Image.FORMAT_R8)
		marks.pixels.fill(Color.BLACK)
		marks.heights=ImageTexture.create_from_image(marks.pixels)
		stand.set_meta("stubble",marks)
		stand.material_override.set_shader_parameter("stubble",marks.heights)
		stand.material_override.set_shader_parameter("has_stubble",true)
	var cuts=stand.get_meta("stubble")
	var local=stand.global_transform.affine_inverse()*tool.global_transform
	return cuts.stroke(local,origins,tips,stand,body)

func stroke(frame:Transform3D,origins:PackedVector3Array,stems:PackedVector3Array,stand:MultiMeshInstance3D,body)->int:
	var before=count
	var edge=PackedVector3Array()
	for p in BLADE:edge.append(frame*p)
	var center=edge[1]
	for i in origins.size():
		var rel=center-origins[i]
		if absf(rel.x)>1.55 or absf(rel.z)>1.49:continue
		for j in stems.size():
			var stem=stems[j]
			if absf(rel.x-stem.x)>.36 or absf(rel.z-stem.z)>.36:continue
			if pixels.get_pixel(j,i).r>0.:continue
			# A small gathering radius accounts for bending as the stalks
			# are drawn together by the free hand.
			var root=origins[i]+Vector3(stem.x,0.,stem.z)
			for k in edge.size()-1:
				var base=root+Vector3.UP*(edge[k].y-root.y)
				var hit=Geometry3D.get_closest_point_to_segment(base,edge[k],edge[k+1])
				var height=hit.y-root.y
				if height<.09 or height>stem.y-.035:continue
				if Vector2(hit.x-root.x,hit.z-root.z).length()>.124:continue
				pixels.set_pixel(j,i,Color(height/stem.y,0,0))
				count+=1
				last_cut=hit
				if pieces.size()>=32:pieces.pop_front().queue_free()
				var grain=Grain.new()
				stand.add_child(grain)
				grain.begin(body,root,hit,stem.y,stand.material_override.get_shader_parameter("rice"),count)
				pieces.append(grain)
				break
	if count!=before:heights.update(pixels)
	return count-before
