extends PanelContainer

signal closed
signal source_requested(role: String)
signal field_requested
signal animal_requested(id: String)
signal layout_changed(beside: bool)
const Journal = preload("res://atlas/field_journal.gd")
const INK := Color("#26382e")
const SOFT_INK := Color("#50614f")
const CINNABAR := Color("#88442e")
const PAPER := Color("#f0e7d2")
const LIGHT := Color("#eee5cd")
var journal: Journal
var has_case := false
var in_field := false
var live_id := ""
var missing_sighting := ""
var live_card := {}
var selected := ""
var face := -1
var show_tracks := false
var show_old_page := false
var sidebar := VBoxContainer.new()
var page := VBoxContainer.new()
var page_scroll := ScrollContainer.new()
var side_scroll := ScrollContainer.new()
var back := Button.new()
var rail := VBoxContainer.new()
var browse := Button.new()
var beside_subject := false
var return_label := "收起手记"
var filter := LineEdit.new()
var serif := SystemFont.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	serif.font_names = PackedStringArray(["Songti SC","STSong","SimSun","Noto Serif CJK SC"])
	add_theme_stylebox_override("panel",paper(Color("#233c34"),20))
	var rows := VBoxContainer.new()
	add_child(rows)
	var head := HBoxContainer.new()
	rows.add_child(head)
	line(head,"万物手记",29,LIGHT)
	head.add_spacer(false)
	browse.text = "翻总册"
	browse.pressed.connect(open_register)
	head.add_child(browse)
	back.text = return_label
	back.pressed.connect(func(): closed.emit())
	head.add_child(back)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation",22)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(columns)
	rail.custom_minimum_size.x = 255
	columns.add_child(rail)
	if has_case: action(rail,"柳溪旧账 · 东畦缺粟",show_case)
	if not in_field: action(rail,"去当地察看生灵",func(): field_requested.emit())
	filter.placeholder_text = "按称呼、物种或地点查找"
	filter.clear_button_enabled = true
	filter.text_changed.connect(func(_query: String): fill_sidebar())
	rail.add_child(filter)
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_child(side_scroll)
	sidebar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_scroll.add_child(sidebar)
	var sheet := PanelContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.add_theme_stylebox_override("panel",paper(PAPER,28))
	columns.add_child(sheet)
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(page_scroll)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation",13)
	page_scroll.add_child(page)
	selected = live_id
	set_layout()
	if selected == "" and not has_case and not journal.notes.is_empty():
		selected = journal.notes.keys().back()
	refresh()
	back.grab_focus()

func set_layout() -> void:
	anchor_left = .57 if beside_subject else 0.
	offset_left = 0
	rail.visible = not beside_subject
	browse.visible = beside_subject
	layout_changed.emit(beside_subject)

func open_register() -> void:
	beside_subject = false
	set_layout()
	if has_case: show_case()
	else: refresh()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()

func paper(color: Color, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: box.set_content_margin(side,margin)
	return box

func line(parent: Container, words: String, font_size := 0, tint := INK) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_color_override("font_color",tint)
	if font_size > 0: label.add_theme_font_size_override("font_size",font_size)
	if font_size >= 24: label.add_theme_font_override("font",serif)
	if parent is VBoxContainer:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing",5)
	parent.add_child(label)
	return label

func action(parent: Container, words: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.add_theme_color_override("font_disabled_color",Color("#3b493c"))
	var pressed_style := paper(Color("#c2c5ae"),5)
	pressed_style.set_corner_radius_all(3)
	button.add_theme_stylebox_override("disabled",pressed_style)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func clear(parent: Container) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func fill_sidebar() -> void:
	clear(sidebar)
	var ids: Array = journal.notes.keys()
	var query := filter.text.strip_edges()
	ids.reverse()
	for id in ids:
		var note: Dictionary = journal.notes[id]
		var name_text := display_name(note)
		if not query.is_empty() and not query in (name_text+" "+note.species+" "+note.place+" "+note.title): continue
		var btn := action(sidebar,"%s　%d/5" % [name_text,note.seen.size()],turn_to.bind(id))
		btn.tooltip_text = note.place + " · " + note.title
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.disabled = selected == id
		btn.add_theme_color_override("font_disabled_color",INK)
	if sidebar.get_child_count() == 0:
		line(sidebar,"手记尚无条目" if ids.is_empty() else "没有相符的条目",0,LIGHT)

func display_name(note: Dictionary) -> String:
	if note.kind == "person": return note.name
	return "%s · %s%d" % [note.title,note.species,int(note.index)+1]

func stamp(hour: int) -> String:
	return "第%d日 %02d时" % [1+floori(hour/24.0),posmod(hour,24)]

func turn_to(id: String) -> void:
	selected = id
	face = -1
	show_tracks = false
	show_old_page = false
	refresh()

func show_case() -> void:
	beside_subject = false
	set_layout()
	turn_to("")

func refresh() -> void:
	fill_sidebar()
	clear(page)
	page_scroll.scroll_vertical = 0
	if selected != "":
		show_note()
	elif has_case:
		case_page()
	else:
		line(page,"第一张空页", 30, INK)
		line(page,"到林缘看一只鹿，或在水边认一丛芦。见过的生灵与落下的批注，都收在这里。")

func show_note() -> void:
	var note: Dictionary = journal.notes[selected]
	var onsite := selected == live_id
	var identity := str(note.species) if note.kind == "person" else "%s · 第%d号" % [note.species, int(note.index)+1]
	line(page,"%s　 /　 %s" % [note.place,identity],0,SOFT_INK)
	line(page,note.title,32)
	if selected == missing_sighting:
		line(page,"这次回到%s，沿旧址寻了一遍，未找到它的新踪迹。" % note.place,0,CINNABAR)
	elif not onsite and note.kind == "animal" and str(note.id).begins_with("country/"):
		action(page,"回郊野寻访",func(): animal_requested.emit(selected))
	elif not onsite and note.kind == "animal" and str(note.id).begins_with("district/"):
		action(page,"回%s寻访" % str(note.place).get_slice(" · ",0),func(): animal_requested.emit(selected))
	if note.name != "" and note.name != note.title:
		line(page,note.name,19,CINNABAR)
	line(page, "%s　%s　%s" % ["本次所见" if onsite else "上次所见",stamp(note.hour),note.activity],0,SOFT_INK)
	if note.visits.size() > 1:
		var earlier := PackedStringArray()
		for i in note.visits.size() - 1:
			var visit: Dictionary = note.visits[i]
			earlier.append("%s，%s，%s" % [stamp(visit.hour),visit.place,visit.activity])
		line(page,"前次所见　"+"　/　".join(earlier),0,SOFT_INK)
	line(page,note.lead,21)
	var market: Dictionary = live_card.get("market",{}) if onsite else {}
	if note.has("market_visit"):
		var visit: Dictionary = note.market_visit
		if not visit.reply.is_empty():
			line(page,"再逢　%s" % stamp(visit.hour),0,CINNABAR)
			line(page,"「%s」" % visit.reply,20)
		elif market.get("open",false) and market.day >= visit.due:
			action(page,"听上回的后话",speak_at_market)
		else:
			line(page,"与%s有约。第%d日起，开市时再来找这位摊主。" % [note.name,visit.due+1],0,CINNABAR)
	elif market.get("open",false):
		action(page,"约好明日开市再来",speak_at_market)
	if not note.get("life_events",[]).is_empty():
		var events: Array = note.life_events
		var recent: Dictionary = events.back()
		line(page,"最近行迹　%s　%s" % [stamp(recent.hour),recent.text],0,CINNABAR)
		if events.size() > 1:
			action(page,"收起此前行迹" if show_tracks else "翻看此前行迹",func():
				show_tracks = not show_tracks
				refresh())
			if show_tracks:
				for i in range(events.size()-2,-1,-1):
					line(page,"%s　%s" % [stamp(events[i].hour),events[i].text])
	if note.has("old_page"):
		action(page,"合上旧页" if show_old_page else "翻开原先抄下的旧页",func():
			show_old_page = not show_old_page
			refresh())
		if show_old_page: line(page,note.old_page)
	page.add_child(HSeparator.new())
	var faces := HFlowContainer.new()
	page.add_child(faces)
	for i in 5:
		var marker := " · 已记" if note.seen.has(i) else ""
		if has_case and Journal.SOURCE_FACES.get(note.role,-1) == i and not note.seen.has(i): marker = " · 夹页"
		var b := action(faces,note.labels[i]+marker,read_face.bind(i))
		b.disabled = (not onsite and not note.seen.has(i)) or face == i
	if face >= 0 and note.seen.has(face):
		var observation: Dictionary = note.seen[face]
		line(page,"%s　·　%s" % [note.labels[face],stamp(observation.hour)],0,CINNABAR)
		line(page,observation.text,20)
		if has_case and face == Journal.SOURCE_FACES.get(note.role,-1):
			line(page,Journal.SOURCES[note.role][1],19,CINNABAR)
			line(page,Journal.SOURCES[note.role][2])
			action(page,"将这页与东畦旧账对读",show_case)
	elif onsite:
		var hint := "选一面细看。"
		if has_case and note.role in Journal.ROLES:
			hint += "翻到「%s」，还夹着一条东畦旧账的旁证。" % note.labels[Journal.SOURCE_FACES[note.role]]
		line(page,hint,0,SOFT_INK)
	else:
		line(page,"可重读已记的观察。回到生灵身边，能续写空下的几面。",0,SOFT_INK)
	if note.seen.size() < 2:
		line(page,"已记 %d/5 面，读过两面便可落笔。" % note.seen.size(),0,SOFT_INK)
		return
	line(page,"我的批注",22,CINNABAR)
	var choices := HFlowContainer.new()
	page.add_child(choices)
	for i in note.readings.size():
		var b := action(choices,note.readings[i].label,choose.bind(i))
		b.disabled = note.choice == i
	if note.choice >= 0:
		if note.seen.size() == 5:
			line(page,note.readings[note.choice].text,19)
		else:
			line(page,"初记“%s”。余下 %d 面可供复核。" % [note.readings[note.choice].label,5-note.seen.size()],0,SOFT_INK)
	else:
		line(page,"挑一句写入手记，日后翻页仍能改笔。",0,SOFT_INK)

func read_face(i: int) -> void:
	if selected == live_id:
		journal.examine(selected,i,live_card)
	face = i
	refresh()

func speak_at_market() -> void:
	if selected != live_id: return
	journal.visit_market(selected,live_card)
	refresh()

func choose(value: int) -> void:
	journal.record_choice(selected,value)
	refresh()

func case_page() -> void:
	line(page,"柳溪村　 /　 何家田簿夹页",0,SOFT_INK)
	line(page,"东畦少了两行粟",32)
	line(page,"“沿沟两行，鹿耗。”",24,CINNABAR)
	line(page,"抄账的人给“鹿”字补过一回墨。“两行”底下却没填斗数。是有人数过地里的禾茬，还是有人看见鹿把它吃了？")
	page.add_child(HSeparator.new())
	for role in Journal.ROLES:
		var source: Array = Journal.SOURCES[role]
		var note := journal.source_note(role)
		var row := HBoxContainer.new()
		page.add_child(row)
		line(row,source[1],18,CINNABAR)
		row.add_spacer(false)
		if note.is_empty():
			action(row,source[0],func(): source_requested.emit(role))
		else:
			action(row,"翻原页",open_source_page.bind(note.id))
			line(page,source[2])
	line(page,"田簿副本 · 损耗一栏",21)
	var choices := HFlowContainer.new()
	page.add_child(choices)
	for i in Journal.VERDICTS.size():
		if journal.can_rule(i):
			var b := action(choices,Journal.VERDICTS[i][0],rule.bind(i))
			b.disabled = journal.verdict == i
	if journal.verdict >= 0:
		line(page,Journal.VERDICTS[journal.verdict][1],19)
		if journal.previous_verdict >= 0:
			line(page,"改笔前记作“%s”。" % Journal.VERDICTS[journal.previous_verdict][0],0,SOFT_INK)
	else:
		line(page,"蹄印可供照录。三处旁证齐了，可以重新归账。",0,SOFT_INK)

func open_source_page(id: String) -> void:
	selected = id
	face = Journal.SOURCE_FACES[journal.notes[id].role]
	refresh()

func rule(value: int) -> void:
	journal.rule(value)
	refresh()
