extends VBoxContainer

signal selected(index: int)
signal plot_selected
signal work_requested
signal day_requested
signal wait_requested
signal visit_requested
signal village_requested

const PHASE_NAMES := {"fallow":"整地待播","sown":"已播种","growing":"青苗","heading":"抽穗灌浆","ripe":"熟穗待割","stubble":"收后留茬"}
var picker := OptionButton.new()
var plot_picker := OptionButton.new()
var plotted_place := ""
var field_title := Label.new()
var stages := RichTextLabel.new()
var reading := Label.new()
var ledger := Label.new()
var calendar := Label.new()
var progress := Label.new()
var work_button: Button
var day_button: Button
var wait_button: Button
var village_button: Button

func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(picker)
	picker.item_selected.connect(selected.emit)
	add_child(plot_picker)
	plot_picker.item_selected.connect(func(_i): plot_selected.emit())
	for item: Label in [field_title, reading, ledger, calendar]:
		add_child(item)
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item.add_theme_constant_override("line_spacing", 3)
	stages.bbcode_enabled = true
	stages.fit_content = true
	stages.scroll_active = false
	add_child(stages)
	move_child(stages, field_title.get_index()+1)
	field_title.add_theme_font_size_override("font_size", 23)
	field_title.modulate = Color("#e7c88a")
	var row := HFlowContainer.new()
	add_child(row)
	work_button = button(row, "下田", work_requested.emit)
	work_button.tooltip_text = "做完这项田间活，世界经过一小时。"
	day_button = button(row, "过一日", day_requested.emit)
	wait_button = button(row, "等到下一次田相变化", wait_requested.emit)
	button(row, "到田边", visit_requested.emit)
	village_button = button(row, "管理柳溪农田", village_requested.emit)
	progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(progress)

func button(parent: Container, title: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = title
	parent.add_child(b)
	b.pressed.connect(callback)
	return b

func populate(cities: Array, index: int) -> void:
	for city in cities: picker.add_item(city[0])
	picker.select(index)

func choose_plots(book, place: String) -> void:
	plot_picker.visible = book.fields.has(place)
	if plotted_place == place: return
	plotted_place = place
	plot_picker.clear()
	if not plot_picker.visible: return
	for i in book.plot_count(place):
		var f: Dictionary = book.plot_view(place,i)
		plot_picker.add_item("%s · %s" % [f.plot_name,f.worker_name])
	plot_picker.select(0)

func show_field(site: Dictionary, f: Dictionary, w: Dictionary, season: int, season_day: int, action: String, local: bool) -> void:
	var crop: String = f.crop
	var rice := crop == "稻"
	field_title.text = "%s · %s" % [picker.get_item_text(picker.selected), "水稻田" if rice else "旱作粟田"]
	var steps := PackedStringArray()
	for phase: String in PHASE_NAMES:
		var title: String = f.label if phase == f.stage else PHASE_NAMES[phase]
		steps.append("[color=#f4d387][b]【%s】[/b][/color]" % title if phase == f.stage else title)
	stages.text = "  →  ".join(steps)
	var sky: String = ["晴","多云","雨","雾","雪"][w.kind]
	if season == 3:
		sky = "%s · %s%s" % [w.season_label, sky, "，地上有积雪" if w.snow > .12 else ""]
	var note: String = f.last_work
	if note.is_empty(): note = "家仓的陈粮供春夏食用，种仓留着上秋拣出的饱粒。"
	reading.text = "%s季第 %d 天　%s，%.0f°C　｜　田间水分 %d%%\n%s" % [
		["春","夏","秋","冬"][season], season_day+1, sky, w.temp, roundi(f.water*100.), note]
	if f.has("crew"): reading.text += "\n" + str(f.crew)
	if f.stage in ["sown","growing","heading"]:
		reading.text += "　已长 %d 日。" % f.days
	if f.has("ripe_heat") and f.last_sow>=0:
		reading.text += "　积温 %.0f 度日，成熟需 %.0f 度日。" % [f.heat,f.ripe_heat]
	if local:
		ledger.text = "柳溪全村 %d 畦，已播 %d 畦　·　种谷 %d 份，待收 %d 份，公仓 %d 份\n历次实收 %d 份，其中留种 %d 份，送入家仓 %d 份，送入公仓 %d 份。" % [
			f.plots,f.planted,f.seed,f.ripe,f.store,f.harvested,f.to_seed,f.to_homes,f.to_public]
	else:
		var names := PackedStringArray()
		for member: Dictionary in f.members: names.append("%s（%d岁）" % [member.name,member.age])
		ledger.text = "%s　%s\n本户口粮 %d 份，累计供食 %d 人日，缺口 %d 人日　·　当地公仓 %d 份\n%s种谷 %d 份，待收 %d 份，历次实收 %d 份" % [
			f.household_name, "、".join(names), f.house_grain,f.house_consumed,f.house_shortage,f.public_grain,
			f.plot_name,f.seed,f.ripe,f.harvested]
		ledger.text += "　·　渠内蓄水 %d%%" % roundi(f.channel*100.)
	var growing := "春整畦播粟　夏看墒引水　秋割穗脱粒、扬净入仓" if not rice else "春整田播稻　夏引水养苗、抽穗灌浆　秋割稻晒谷、留种入仓"
	if site.double: growing = "春播早稻　夏收早谷、水热足时再播一茬　秋收晚稻，留足来年种谷"
	if site.zone == "cold": growing += "。春寒耽搁播种的田，可在初夏补播"
	var winter_note: String = {"cold":"寒地冬歇，低温遇降水可落雪，融雪回补土壤。","cool":"凉冬仍须修沟护仓，遇冷可有霜雪。","warm":"低地入凉季，许多树仍留着绿叶，冷暖随天气变化。"}[site.zone]
	var food := "稻谷脱壳成米，可煮饭。留种的稻谷单独存放。" if rice else "粟脱壳得到小米，可煮粥。饱满的种谷单独存放，明春再播。"
	calendar.text = "%s。\n%s\n%s" % [growing, winter_note, food]
	work_button.visible = not local
	work_button.text = "候农时" if action.is_empty() else action
	work_button.disabled = action.is_empty()
	village_button.visible = local

func waiting(running: bool, message: String) -> void:
	wait_button.text = "停止等候" if running else "等到下一次田相变化"
	picker.disabled = running
	plot_picker.disabled = running
	day_button.disabled = running
	if running: work_button.disabled = true
	progress.text = message
