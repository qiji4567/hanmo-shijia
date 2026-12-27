extends SceneTree

const Wardrobe = preload("res://atlas/wardrobe.gd")
var failed := false

func check(ok:bool,message:String) -> void:
	if not ok:
		failed=true
		printerr(message)

func _initialize() -> void: call_deferred("run")

func run() -> void:
	for number in range(1,Wardrobe.TOTAL+1):
		if Wardrobe.encode(Wardrobe.decode(number))!=number:
			check(false,"衣样编号冲突 "+str(number))
			break
	var town=preload("res://atlas/townsfolk.gd").new()
	var ground=preload("res://atlas/district_land.gd").new()
	root.add_child(town)
	ground.build(190,100.)
	town.build("柳溪村",ground,0)
	var bar:=HBoxContainer.new()
	root.add_child(bar)
	var panel=preload("res://atlas/wardrobe_panel.gd").new()
	root.add_child(panel)
	panel.setup(bar,town,ThemeDB.fallback_font)
	bar.get_child(0).pressed.emit()
	check(panel.visible and panel.resident.item_count==town.people.size(),"衣坊未显示聚落居民")
	panel.select_resident(1)
	for id in [1,2,11,101,1001,10001,100000]:
		panel.show_outfit(id)
		check(panel.preview.get_meta("outfit")==id,"试穿失败")
		var digits:=Wardrobe.decode(id)
		for i in digits.size(): check(panel.selectors[i].selected==digits[i],"衣样选择与预览不一致")
	check(town.people[1][0]!=panel.preview,"试衣必须独立于街上居民")
	check(Wardrobe.cloth_amp(9.)>Wardrobe.cloth_amp(1.2),"强风时衣摆幅度必须大于微风")
	town.set_wind(Vector2(7.4,.8))
	town.animate(1.4,10.)
	var figure:Array=town.people[0]
	var coat:MeshInstance3D
	for part in figure[0].get_node("Attire").find_children("*","MeshInstance3D",true,false):
		if part.material_override is ShaderMaterial:
			coat=part
			break
	check(coat!=null,"街上衣服必须使用可摆动的布料")
	var trousers:MeshInstance3D=figure[3][0].get_node_or_null("Trousers")
	check(trousers!=null and trousers.material_override is ShaderMaterial,"裤腿必须使用可摆动的布料")
	Wardrobe.drive_cloth(figure[0],figure[4],1.1,.4,.2,figure[3])
	check(is_equal_approx(float(coat.get_instance_shader_parameter("cloth_stride")),1.1),"走路时衣摆必须跟上步态")
	check(is_equal_approx(float(trousers.get_instance_shader_parameter("cloth_stride")),1.1),"走路时裤腿必须跟上步态")
	Wardrobe.drive_cloth(figure[0],figure[4],0.,.4,.7,figure[3])
	check(is_equal_approx(float(coat.get_instance_shader_parameter("cloth_stride")),0.) and is_equal_approx(float(coat.get_instance_shader_parameter("cloth_work")),.7),
		"干活时衣袖衣摆必须跟上动作")
	town.set_wet(.72)
	check(is_equal_approx(float((coat.material_override as ShaderMaterial).get_shader_parameter("wetness")),.72),"下雨后衣服必须变湿")
	panel.hide()
	check(panel.stage.render_target_update_mode==SubViewport.UPDATE_DISABLED,"隐藏后仍在渲染试衣")
	panel.free()
	bar.free()
	town.free()
	ground.free()
	if not failed: print("PASS 100000 wardrobe recipes, resident fitting and preview lifecycle")
	quit(1 if failed else 0)
