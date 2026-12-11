extends VBoxContainer

signal site_requested(site: Dictionary)
signal village_requested
signal wait_requested
signal stop_requested

const Profile = preload("res://atlas/terrain_profile.gd")
const LEVELS := ["", "轻", "中", "重"]
const ACCOUNTS := {
	"locust":"飞蝗在河湖滩地和田野之间成群活动，经过的禾苗留下缺叶和秃梢。到田边可看蝗群。",
	"pests":"田间虫害从一块块受害的禾苗显出来。到田畦可看叶色与周围不同的作物。",
	"flood":"持续来水使河道涨满。水漫过低岸，沿河的低田和渡口先受影响。",
	"drought":"雨水补给赶不上水分散失，田土越来越干，禾苗和井水接连受到影响。",
	"snowstorm":"持续降雪使积雪加厚。田埂和道路埋进雪里，重灾时驿站会暂缓发车。",
	"quake":"地下岩层错动，震动传到地面。主震过后，可以到聚落看地裂及震后遗痕。",
	"landslide":"坡上的岩土失稳，沿坡向下滑动。上方留下裸露坡面，石土堆在坡脚。"
}

var picker := OptionButton.new()
var details := Label.new()
var date := Label.new()
var village_button := Button.new()
var profile := Profile.new()
var visit_button := Button.new()
var map_button := Button.new()
var wait_button := Button.new()
var message := Label.new()
var records: Array[Dictionary] = []
var origin: Vector2
var origin_description := ""
var relief
var current_hour := 0
var chosen_id := ""
var waiting := false

func _ready() -> void:
	add_theme_constant_override("separation",10)
	var bar := HFlowContainer.new()
	add_child(bar)
	bar.add_child(date)
	bar.add_child(wait_button)
	wait_button.text = "候下一份灾报（至多三日）"
	wait_button.tooltip_text = "推进全世界的时钟，新灾发生便停，也可中途停下。"
	wait_button.pressed.connect(func():
		if waiting: stop_requested.emit()
		else: wait_requested.emit())
	bar.add_child(village_button)
	village_button.text = "柳溪有物资待抢护"
	village_button.pressed.connect(village_requested.emit)
	village_button.hide()
	add_child(message)
	message.hide()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(picker)
	picker.item_selected.connect(select_record)
	add_child(profile)
	add_child(details)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_theme_constant_override("line_spacing",4)
	visit_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	visit_button.text = "前往受灾现场"
	visit_button.pressed.connect(visit_selected)
	var actions := HBoxContainer.new()
	add_child(actions)
	actions.add_child(visit_button)
	actions.add_child(map_button)
	map_button.text = "舆图定位"
	map_button.pressed.connect(func():
		var index := picker.selected - 1
		if index >= 0 and index < records.size():
			site_requested.emit({"position":records[index].position, "show_area":true}))

static func stamp(hour: int) -> String:
	return "第 %d 日 %02d 时" % [1 + floori((hour + 10) / 24.), posmod(hour + 10,24)]

static func stage(event: Dictionary, hour: int) -> String:
	if hour >= event.end: return "已过"
	if event.kind == "quake" and hour > event.start: return "震后"
	return "受灾中"

func refresh(source, point: Vector2, location: String, hour: int, active: Array, history: Array, nearby: Array) -> void:
	relief = source
	origin = point
	current_hour = hour
	date.text = "%s　各地现有 %d 起灾情　" % [stamp(hour), active.size()]
	records.clear()
	records.append_array(active)
	records.append_array(history)
	picker.clear()
	var landform: Dictionary = preload("res://atlas/regional_hazards.gd").landscape(relief,point)
	picker.add_item("此地地势 · %s · %s" % [location,landform.terrain])
	var lines := PackedStringArray()
	for e in nearby:
		lines.append("%s · %s（%s）" % [e.place,e.name,stage(e,hour)])
	origin_description = "%s，周边地势高差约 %d 米。" % [landform.terrain,roundi(landform.relief_m)]
	if lines.is_empty():
		origin_description += "此地暂无灾报。" + ("可候报，查看各地随后发生的灾情。" if records.is_empty() else "展开地点栏可查各地现况和已经过去的灾情。")
	else:
		origin_description += "\n波及此地的灾情　" + "、".join(lines)
	var selected := 0
	for i in records.size():
		var e := records[i]
		picker.add_item("%s　%s · %s　%s" % [stage(e,hour),e.place,e.name,stamp(e.start)])
		if e.id == chosen_id: selected = i + 1
	picker.select(selected)
	select_record(selected)

func select_record(index: int) -> void:
	if index <= 0 or index > records.size():
		chosen_id = ""
		profile.sample_ground(relief, origin)
		details.text = origin_description
		visit_button.hide()
		map_button.hide()
		return
	var e := records[index-1]
	chosen_id = e.id
	profile.sample_ground(relief, e.position)
	var course := "始于" + stamp(e.start)
	if current_hour >= e.end: course += "，" + stamp(e.end) + "结束"
	elif e.kind == "quake" and current_hour > e.start: course += "，当地正在处置震后影响"
	details.text = "%s · %s　%s度灾情　%s\n%s\n%s%s" % [e.place,e.name,LEVELS[e.severity],e.terrain,course,e.trigger,ACCOUNTS[e.kind]]
	visit_button.visible = current_hour < e.end
	map_button.show()

func visit_selected() -> void:
	var index := picker.selected - 1
	if index >= 0 and index < records.size():
		var e := records[index]
		if current_hour < e.end:
			site_requested.emit({"town":e.place,"hazard":e.kind})

func show_wait_state(running: bool, feedback: String) -> void:
	waiting = running
	picker.disabled = running
	village_button.disabled = running
	visit_button.disabled = running
	map_button.disabled = running
	wait_button.text = "停止候报" if running else "候下一份灾报（至多三日）"
	message.text = feedback
	message.visible = not feedback.is_empty()
