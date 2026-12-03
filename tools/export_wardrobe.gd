extends SceneTree
## Godot 4: godot --path . --max-fps 0 --disable-vsync --script res://tools/export_wardrobe.gd -- OUTPUT [FIRST_PAGE] [LAST_PAGE]
## Re-running resumes the export. Delete a page first to regenerate it.
const Wardrobe=preload("res://atlas/wardrobe.gd")
const Town=preload("res://atlas/townsfolk.gd")
const SIZE:=Vector2i(1020,1600)
const STEP:=2.15

class FlatLand:
	extends RefCounted
	func height_at(_x:float,_z:float)->float: return 0.
	func river_x(_z:float)->float: return 0.

class Folios:
	extends Control
	var first:=1
	func _draw()->void:
		var ink:=Color("#ede8db")
		var rule:=Color("#405055")
		for i in 100:
			var x:=float((i%10)*102)
			var y:=float((i/10)*160)
			draw_string(ThemeDB.fallback_font,Vector2(x,y+153),"%06d"%(first+i),HORIZONTAL_ALIGNMENT_CENTER,102,12,ink)
			if i<10: draw_line(Vector2(x,0),Vector2(x,1600),rule)
			if i%10==0: draw_line(Vector2(0,y),Vector2(1020,y),rule)

var studio:=SubViewport.new()
var lighting:=Node3D.new()
var group:=Node3D.new()
var folios:=Folios.new()
var tailor:=Town.new()
var edge:StandardMaterial3D
var materials:Array[ShaderMaterial]=[]
var last_model:=-1

func _initialize()->void: call_deferred("run")

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":
		printerr("Use the graphics renderer and supply the output directory after --")
		quit(1)
		return
	var start:=clampi(int(args[1]),1,1000) if args.size()>1 else 1
	var end:=clampi(int(args[2]),start,1000) if args.size()>2 else 1000
	var path:=args[0].path_join("pages")
	if DirAccess.make_dir_recursive_absolute(path)!=OK:
		quit(1)
		return
	setup()
	var started:=Time.get_ticks_msec()
	var rendered:=0
	for page in range(start,end+1):
		var file:=path.path_join("%04d.jpg"%page)
		if FileAccess.file_exists(file): continue
		var id:=(page-1)*100+1
		var digits:=Wardrobe.decode(id)
		var model_key:=digits[4]*10+digits[0]
		if model_key!=last_model:
			build_model(id)
			last_model=model_key
		edge.albedo_color=Color(Wardrobe.EDGE_COLORS[digits[3]])
		folios.first=id
		folios.queue_redraw()
		studio.render_target_update_mode=SubViewport.UPDATE_ONCE
		await process_frame
		await RenderingServer.frame_post_draw
		var frame:=studio.get_texture().get_image()
		var temp:=file+".tmp"
		if frame.is_empty() or frame.get_size()!=SIZE or frame.save_jpg(temp,.91)!=OK or DirAccess.rename_absolute(temp,file)!=OK:
			printerr("Rendering or saving failed at ",file)
			quit(1)
			return
		rendered+=1
		if rendered%25==0 or rendered==1:
			print("Page %04d, %d rendered in %.1f s" % [page,rendered,(Time.get_ticks_msec()-started)/1000.])
	print("PASS wardrobe pages %d to %d, rendered %d in %.1f s" % [start,end,rendered,(Time.get_ticks_msec()-started)/1000.])
	tailor.free()
	quit()

func setup()->void:
	studio.size=SIZE
	studio.own_world_3d=true
	studio.msaa_3d=Viewport.MSAA_2X
	root.add_child(studio)
	studio.add_child(lighting)
	studio.add_child(group)
	studio.add_child(folios)
	folios.size=SIZE
	var camera:=Camera3D.new()
	lighting.add_child(camera)
	camera.look_at_from_position(Vector3(0,0,-10),Vector3.ZERO)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=10.*STEP
	camera.current=true
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#2f3d41")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#e6d9c8")
	env.ambient_light_energy=.53
	world.environment=env
	lighting.add_child(world)
	for info in [[Vector3(-32,149,0),Color("#fff0da"),.91],[Vector3(-35,8,0),Color("#e3ebff"),.52]]:
		var lamp:=DirectionalLight3D.new()
		lighting.add_child(lamp)
		lamp.rotation_degrees=info[0]
		lamp.light_color=info[1]
		lamp.light_energy=info[2]
	var ground:=FlatLand.new()
	tailor.build("布市",ground,0)
	for slot in 100:
		materials.append(Wardrobe.dyed_cloth(slot%10,slot/10))

# Rigid parts of the fitting-room figure are grouped by mesh and material.
# All 100 slots share the same camera, pose, cut, edging and belt on a page.
func build_model(id:int)->void:
	for batch in group.get_children(): batch.free()
	var figure:=tailor.make_resident(3,"行商",id)
	var actor:Node3D=figure.actor
	var layers:Dictionary={}
	collect(actor,Transform3D.IDENTITY,layers)
	var initial_edge:=Wardrobe.solid(Color(Wardrobe.EDGE_COLORS[Wardrobe.decode(id)[3]]))
	edge=initial_edge.duplicate()
	for item:Dictionary in layers.values():
		var mat:Material=item.material
		var cloth:=mat is ShaderMaterial and (mat as ShaderMaterial).shader==Wardrobe.SHADER
		if cloth:
			for slot in 100: add_batch(item,materials[slot],slot,1)
		else:
			add_batch(item,edge if mat==initial_edge else mat,0,100)
	actor.free()

func collect(node:Node3D,world:Transform3D,layers:Dictionary)->void:
	var xform:=world*node.transform
	if node is MeshInstance3D and node.visible:
		var part:=node as MeshInstance3D
		var key:="%d/%d" % [part.mesh.get_instance_id(),part.material_override.get_instance_id()]
		if not layers.has(key):
			layers[key]={"mesh":part.mesh,"material":part.material_override,"poses":[]}
		layers[key].poses.append(xform)
	for child in node.get_children():
		if child is Node3D and child.visible: collect(child,xform,layers)

func add_batch(item:Dictionary,mat:Material,start:int,count:int)->void:
	var mesh:=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.mesh=item.mesh
	mesh.instance_count=count*item.poses.size()
	var index:=0
	for slot in range(start,start+count):
		var origin:=Vector3((4.5-slot%10)*STEP*SIZE.x/SIZE.y,(4.5-slot/10)*STEP-.77,0)
		var pose:=Transform3D(Basis(Vector3.UP,.14),origin)
		for local:Transform3D in item.poses:
			mesh.set_instance_transform(index,pose*local)
			index+=1
	var batch:=MultiMeshInstance3D.new()
	batch.multimesh=mesh
	batch.material_override=mat
	group.add_child(batch)
