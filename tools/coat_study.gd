extends SceneTree
## Same campaign, same individual, camera positioned from the animated skeleton.
var out:=OS.get_environment("HANMO_OUT")
var atlas
var d
func _initialize(): run.call_deferred()
func photo(label:String,member:Dictionary,center:Vector3,offset:Vector3,angle:=39.):
	var body:Node3D=member.body
	var aim:=body.to_global(center)
	d.camera.global_position=aim+body.global_basis*offset
	d.camera.look_at(aim)
	d.camera.fov=angle
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var result:=root.get_texture().get_image().save_png(out.path_join(label+".png"))
	assert(result==OK)
	print("Shot ",label," ",member.activity)
func study(member:Dictionary,label:String):
	var rig=member.rig
	var wolf:bool=rig.wolf
	var head:Vector3=rig.get_bone_global_pose(rig.HEAD).origin+Vector3(.084,-.019,0.)
	var ribs:Vector3=rig.get_bone_global_pose(rig.RIBS).origin
	await photo(label+"面部",member,head+Vector3.UP*.02,Vector3(.58,.13,.86),40.)
	await photo(label+"侧身",member,ribs+Vector3(-.03,.046,0),Vector3(.29,.18,1.13),34.)
	await photo(label,member,ribs+Vector3(.06,.038,0),Vector3(1.22,.31,2.08),38.)
func run():
	if out.is_empty(): out="res://docs/世界生态实录/11-毛发"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	atlas=load("res://atlas/atlas.tscn").instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.visit(0)
	d=atlas.district
	d.controls.hide()
	d.select_view(7)
	atlas.set_process(false)
	for i in 8: await process_frame
	var wild=d.nature.wildlife
	await study(wild.wolves[0],"灰狼")
	for i in 18: atlas._process(1./24.)
	await photo("狼眼",wild.wolves[0],wild.wolves[0].rig.get_bone_global_pose(4).origin+Vector3(.095,.0,0.),Vector3(.64,.12,.76))
	await study(wild.animals[0],"雄鹿")
	for i in range(1,wild.animals.size()):
		if wild.animals[i].rig.graze<.24:
			await study(wild.animals[i],"林鹿")
			break
	quit()
