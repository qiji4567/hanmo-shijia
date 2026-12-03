extends Control

signal closed
signal locate_requested(point:Vector2)

const DATA_PATH := "res://atlas/gbif_occurrences.json"
const Map = preload("res://atlas/occurrence_map.gd")
const KINGDOMS := ["植物","动物","真菌"]
const PAGE_SIZE := 7
var map := Map.new()
var query := LineEdit.new()
var kingdom := OptionButton.new()
var total := Label.new()
var cell_title := Label.new()
var list := ItemList.new()
var page_line := Label.new()
var detail := Label.new()
var previous := Button.new()
var next := Button.new()
var source := Button.new()
var dataset := Button.new()
var locate := Button.new()
var debounce := Timer.new()
var species:Array = []
var records:Array = []
var datasets:Array = []
var cells:Dictionary = {}
var selection:Array = []
var selected_record := -1
var page := 0

func label(parent:Container,caption:String,pixels:int) -> Label:
	var item := Label.new()
	item.text = caption
	item.add_theme_font_size_override("font_size",pixels)
	parent.add_child(item)
	return item

func button(parent:Container,item:Button,caption:String,action:Callable) -> Button:
	item.text = caption
	item.pressed.connect(action)
	parent.add_child(item)
	return item

func build(font:Font) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 16
	var bg := ColorRect.new()
	bg.color = Color("#132929")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var inset := MarginContainer.new()
	add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]: inset.add_theme_constant_override("margin_"+edge,18)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation",9)
	inset.add_child(rows)
	var title := HBoxContainer.new()
	rows.add_child(title)
	var headline := label(title,"物种记录",27)
	headline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(title,Button.new(),"返回生态分布",closed.emit)
	label(rows,"GBIF 现代观测按 1° 网格汇总。七处可游玩的生境观察点位于游戏生态分布图。",15).modulate=Color("#c5d4c5")
	var filters := HBoxContainer.new()
	rows.add_child(filters)
	query.placeholder_text = "检索中文名或学名"
	query.clear_button_enabled = true
	query.custom_minimum_size.x = 280
	query.text_changed.connect(func(_value): debounce.start())
	filters.add_child(query)
	for item in ["全部分类","植物","动物","真菌"]: kingdom.add_item(item)
	kingdom.item_selected.connect(func(_index): filter_records())
	filters.add_child(kingdom)
	total.add_theme_font_size_override("font_size",14)
	filters.add_child(total)
	var contents := HBoxContainer.new()
	contents.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation",14)
	rows.add_child(contents)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contents.add_child(left)
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map.view_font = font
	left.add_child(map)
	map.cell_picked.connect(pick_cell)
	var tools := HBoxContainer.new()
	left.add_child(tools)
	button(tools,Button.new(),"−",func(): map.zoom(1./1.5,map.size*.5))
	button(tools,Button.new(),"＋",func(): map.zoom(1.5,map.size*.5))
	button(tools,Button.new(),"显示全部结果",map.fit_bounds)
	for i in KINGDOMS.size():
		label(tools,"● "+str(KINGDOMS[i]),13).modulate=Map.INKS[i]
	label(tools,"点色为主要分类",12).modulate=Color("#adc0b5")
	var side := VBoxContainer.new()
	side.custom_minimum_size.x=318
	side.add_theme_constant_override("separation",8)
	contents.add_child(side)
	cell_title.add_theme_font_size_override("font_size",19)
	side.add_child(cell_title)
	list.custom_minimum_size=Vector2(310,198)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.fixed_column_width = 285
	list.item_selected.connect(select_row)
	side.add_child(list)
	var pages := HBoxContainer.new()
	side.add_child(pages)
	button(pages,previous,"上一页",func(): show_page(page-1))
	pages.add_child(page_line)
	page_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(pages,next,"下一页",func(): show_page(page+1))
	detail.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	detail.custom_minimum_size.y=110
	detail.add_theme_font_size_override("font_size",15)
	side.add_child(detail)
	var links:=HBoxContainer.new()
	side.add_child(links)
	button(links,source,"GBIF 原记录",open_source.bind(false))
	button(links,dataset,"来源数据集",open_source.bind(true))
	button(side,locate,"在游戏地图定位网格中心",func(): locate_requested.emit(Vector2(map.selected)+Vector2.ONE*.5))
	label(rows,"滚轮缩放 · 拖动平移 · 点击聚合圆点放大，再点选网格查看原始记录",13).modulate=Color("#c5d4c5")
	debounce.one_shot = true
	debounce.wait_time=.16
	add_child(debounce)
	debounce.timeout.connect(filter_records)
	load_catalogue()

func load_catalogue() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
	if data is Dictionary and data.get("version")==1 and data.get("grid_degrees")==1:
		species = data.species
		records = data.records
		datasets = data.datasets
	filter_records()
	if records.is_empty():
		total.text="本地观测数据未载入"

func filter_records() -> void:
	var phrase := query.text.strip_edges().to_lower()
	var matches := PackedByteArray()
	matches.resize(species.size())
	for i in species.size():
		var s:Array = species[i]
		if kingdom.selected>0 and int(s[3])!=kingdom.selected-1: continue
		if not phrase.is_empty() and not (phrase in str(s[1]).to_lower() or phrase in str(s[2]).to_lower()): continue
		matches[i]=1
	cells = {}
	var species_seen := {}
	var count := 0
	var sample_cell:=Vector2i.ZERO
	var largest:=0
	for i in records.size():
		var row:Array = records[i]
		var taxon := int(row[2])
		if matches[taxon]==0: continue
		var cell := Vector2i(floori(row[0]),floori(row[1]))
		if not cells.has(cell): cells[cell]={"indices":[],"totals":Vector3i.ZERO}
		var entry:Dictionary=cells[cell]
		entry.indices.append(i)
		if entry.indices.size()>largest:
			largest=entry.indices.size()
			sample_cell=cell
		var counts:Vector3i=entry.totals
		counts[int(species[taxon][3])]+=1
		entry.totals=counts
		species_seen[taxon]=true
		count+=1
	total.text="%d 个物种  ·  %d 条 CC0 记录  ·  %d 个网格" % [species_seen.size(),count,cells.size()]
	map.set_values(cells)
	if count>0:
		pick_cell(sample_cell,cells[sample_cell].indices)
	else:
		selection=[]
		cell_title.text="没有匹配的记录"
		detail.text="可更换分类或检索词。"
		show_page(0)

func pick_cell(cell:Vector2i,indices:Array) -> void:
	selection=indices
	map.selected=cell
	cell_title.text="东经 %.1f°  北纬 %.1f°" % [cell.x+.5,cell.y+.5]
	show_page(0)

func show_page(value:int) -> void:
	var page_count:=maxi(1,ceili(float(selection.size())/PAGE_SIZE))
	page=clampi(value,0,page_count-1)
	list.clear()
	selected_record=-1
	for index in selection.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE):
		var spec:Array=species[int(records[index][2])]
		var name_text:=str(spec[2]) if not str(spec[2]).is_empty() else str(spec[1])
		var idx:=list.add_item(name_text)
		list.set_item_tooltip(idx,str(spec[1])+"  ·  GBIF "+str(int(records[index][3])))
	page_line.text="%d / %d　共 %d 条" % [page+1,page_count,selection.size()] if not selection.is_empty() else "0 条"
	previous.disabled=page==0
	next.disabled=page+1>=page_count
	source.disabled=list.item_count==0
	dataset.disabled=source.disabled
	locate.disabled=source.disabled
	if list.item_count:
		list.select(0)
		select_row(0)

func select_row(index:int) -> void:
	if index<0 or page*PAGE_SIZE+index>=selection.size(): return
	selected_record=int(selection[page*PAGE_SIZE+index])
	var row:Array=records[selected_record]
	var taxon:Array=species[int(row[2])]
	detail.text="%s\n%s · 物种键 %d\nGBIF 记录 %d\n数据集 %s" % [taxon[1],KINGDOMS[int(taxon[3])],int(taxon[0]),int(row[3]),datasets[int(row[4])]]

func open_source(collection:bool) -> void:
	if selected_record<0: return
	var record:Array=records[selected_record]
	var address:="dataset/"+str(datasets[int(record[4])]) if collection else "occurrence/"+str(int(record[3]))
	OS.shell_open("https://www.gbif.org/"+address)
