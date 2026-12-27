extends SceneTree
## Optional HANMO_HERD_SHOTS captures the campaign panel after two months.
const Atlas = preload("res://atlas/atlas.tscn")
var out:=OS.get_environment("HANMO_HERD_SHOTS")

func _initialize() -> void: run.call_deferred()

func snap(label:String):
	if out.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out.path_join(label+".png"))==OK)

func run():
	var atlas=Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic=false
	atlas.visit(0)
	atlas.open_nature()
	var panel=atlas.nature_panel
	panel.tabs.current_tab = panel.tabs.get_tab_count()-1
	var ledger=panel.herd_ledger
	ledger.overview.button_pressed=true
	assert(ledger.ranges.visible and not ledger.roster.visible)
	var count:int = atlas.scenario.cities.size()
	assert(ledger.range_rows.size()==count and ("%d 只鹿" % (count*18)) in ledger.summary.text)
	if not out.is_empty(): DirAccess.make_dir_recursive_absolute(out)
	for m in 2:
		ledger.month_button.pressed.emit()
		while atlas.herd_wait_hour>=0: atlas.tick_herd_wait()
		await process_frame
	ledger.ranges.column_title_clicked.emit(8,MOUSE_BUTTON_LEFT)
	var last:=999
	var eaten:=0
	for row in ledger.range_rows:
		var kills:int=row.get_text(8).to_int()
		assert(kills<=last)
		last=kills
		eaten+=kills
	assert(eaten>0 and str(eaten)+" 只" in ledger.summary.text)
	print(ledger.summary.text)
	await snap("全境鹿群")
	var selected=ledger.range_rows[0]
	var town:String=selected.get_text(0)
	selected.select(0)
	ledger.ranges.item_activated.emit()
	await process_frame
	assert(ledger.shown_town==town and not ledger.overview.button_pressed)
	assert(ledger.roster.visible and "被捕食" in ledger.summary.text)
	await snap("个体手记")
	ledger.overview.button_pressed=true
	ledger.locations.item_selected.emit(ledger.locations.item_count-1)
	assert(ledger.shown_town=="" and ledger.roster.visible and not ledger.ranges.visible)
	atlas.close_nature()
	atlas.free()
	print("PASS ",count," settlement live census, 60 days, kill ranking, animal register and zebra switch")
	quit()
