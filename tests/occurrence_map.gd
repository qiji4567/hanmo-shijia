extends SceneTree

const Sites = preload("res://atlas/field_sites.gd")
var failed := false
func check(ok:bool,message:String):
	if not ok:
		failed=true
		printerr(message)

func _initialize():
	call_deferred("run")

func run() -> void:
	var a=preload("res://atlas/atlas.tscn").instantiate()
	root.add_child(a)
	a.toggle_habitats()
	var launch=a.habitat_key.get_child(-1)
	check(launch.text=="物种记录","Missing habitat layer entry")
	launch.pressed.emit()
	var panel=a.occurrence_panel
	await process_frame
	await process_frame
	check(panel.records.size()>1000 and panel.species.size()>1000,"Offline catalogue did not load")
	check(panel.map.scale_px>6. and panel.map.clusters.size()<=panel.map.MAX_PINS,"Unexpected observation map detail budget")
	var first_size:float = panel.map.scale_px
	var chosen:Vector2i
	var biggest := 0
	for cell:Vector2i in panel.cells:
		var count:int=panel.cells[cell].indices.size()
		if count>biggest:
			biggest=count
			chosen=cell
	var geo:=Vector2(chosen)+Vector2.ONE*.5
	panel.map.centre=geo
	panel.map.scale_px=90.
	panel.map.rebuild()
	panel.map.choose_at(panel.map.project_point(geo))
	check(panel.map.selected==chosen and panel.list.item_count==panel.PAGE_SIZE,"Map pick did not populate the paged records")
	check(panel.detail.text.contains("GBIF 记录") and not panel.locate.disabled,"Selected record lacks provenance or location")
	var first:int=panel.selected_record
	panel.next.pressed.emit()
	check(panel.page==1 and panel.selected_record!=first,"Record pagination failed")
	panel.locate.pressed.emit()
	check(not panel.visible and a.coordinates(Vector2(a.focus.x,a.focus.z)).distance_to(geo)<.001,"Atlas failed to locate the grid centre")
	a.show_occurrences()
	panel.kingdom.select(3)
	panel.filter_records()
	for cell in panel.cells:
		for i in panel.cells[cell].indices:
			check(int(panel.species[int(panel.records[i][2])][3])==2,"Kingdom filter leaked foreign taxa")
	panel.kingdom.select(0)
	var taxon:Array=panel.species[int(panel.records[first][2])]
	panel.query.text=str(taxon[1]).to_upper()
	panel.filter_records()
	check(not panel.cells.is_empty(),"Scientific name query should ignore case")
	panel.query.text="__unmatched__"
	panel.filter_records()
	check(panel.cells.is_empty() and panel.locate.disabled and panel.source.disabled,"Empty filter retained old selection")
	panel.query.text=""
	panel.filter_records()
	check(is_equal_approx(panel.map.scale_px,first_size),"Reset failed to fit all records")
	var escape:=InputEventKey.new()
	escape.pressed=true
	escape.keycode=KEY_ESCAPE
	a._input(escape)
	check(not panel.visible and a.showing_habitats and a.field_picker.item_count==Sites.REGIONS.size()+1,"Closing modern records should restore playable habitat sites")
	if not failed: print("PASS offline GBIF map, filtering, aggregation, provenance, pagination and atlas location")
	quit(int(failed))
