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
	panel.hide()
	check(panel.stage.render_target_update_mode==SubViewport.UPDATE_DISABLED,"隐藏后仍在渲染试衣")
	panel.free()
	bar.free()
	town.free()
	ground.free()
	if not failed: print("PASS 100000 wardrobe recipes, resident fitting and preview lifecycle")
	quit(1 if failed else 0)
