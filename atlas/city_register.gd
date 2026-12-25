extends ColorRect

const Jobs = preload("res://atlas/city_jobs.gd")
const StreetMap = preload("res://atlas/city_street_map.gd")
const PAGE := 24
const PORTRAIT_PATH := "res://art/tang_portraits/age_%03d.jpg"
const QIN_PORTRAIT := "res://art/luoyang_qin_alan.png"
const SERVICES := {
	"market":"粮食、器用和布帛在这里装卸、称量、成交。",
	"workshop":"各家工匠在临街作坊加工器用，门前可以看见当班的人。",
	"food":"面坊磨麦筛粉，饼肆揉面成形、看火出饼。",
	"tea":"茶肆煎茶、奉盏，是行人歇脚饮茶的地方。",
	"office":"官署受理文书、登记簿籍。县城设县廷，郡治设郡府。",
	"guard":"巡吏在此点名交更，分班沿街巡查，夜班掌灯。",
	"school":"学师授课，抄书人校读、编卷。县、郡、州与京城各有学舍。",
	"music":"琴师、鼓师在乐舍调弦试音、排演宴乐。",
	"guesthouse":"成年宾客在曲巷客馆会客。门前有接待，内有账房和打扫客舍的雇工。"
}
var town
var street_map = StreetMap.new()
var title_label:=Label.new()
var area_label:=Label.new()
var tabs:=TabContainer.new()
var venues:=ItemList.new()
var venue_info:=Label.new()
var venue_crew:=OptionButton.new()
var roster:=ItemList.new()
var search_name:=LineEdit.new()
var query:=""
var matches:=PackedInt32Array()
var listings:Dictionary={}
var person_info:=Label.new()
var person_action:Button
var person_job:Button
var person_kin:Button
var person_portrait:Button
var portrait_dialog:AcceptDialog
var portrait_image:TextureRect
var portrait_caption:Label
var portrait_original:Button
var showing_original:=false
var person_page:=Label.new()
var previous:Button
var following:Button
var job_num:=SpinBox.new()
var job_trade:=OptionButton.new()
var job_info:=Label.new()
var selected_site:=0
var selected_person:=0
var current_page:=0
var tick:=0.

func label(parent:Container,node:Label)->void:
	node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(node)

func action(parent:Container,text:String,callback:Callable)->Button:
	var b:=Button.new()
	b.text=text
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func row(parent:Container)->HBoxContainer:
	var bar:=HBoxContainer.new()
	bar.add_theme_constant_override("separation",8)
	parent.add_child(bar)
	return bar

func page(caption:String)->VBoxContainer:
	var column:=VBoxContainer.new()
	column.name=caption
	column.add_theme_constant_override("separation",8)
	tabs.add_child(column)
	return column

func setup(district,font:Font)->void:
	town=district
	color=Color("#101d1c")
	mouse_filter=Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme=Theme.new()
	theme.default_font=font
	theme.default_font_size=16
	var margin:=MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["margin_left","margin_right","margin_top","margin_bottom"]:
		margin.add_theme_constant_override(edge,28 if edge in ["margin_left","margin_right"] else 18)
	var book:=VBoxContainer.new()
	book.add_theme_constant_override("separation",9)
	margin.add_child(book)
	var head:=row(book)
	title_label.add_theme_font_size_override("font_size",26)
	title_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head.add_child(title_label)
	action(head,"返回街上  Esc",hide)
	label(book,area_label)
	area_label.modulate=Color("#d1be96")
	var body:=HBoxContainer.new()
	body.add_theme_constant_override("separation",18)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	book.add_child(body)
	var left:=VBoxContainer.new()
	left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio=1.2
	body.add_child(left)
	left.add_child(street_map)
	street_map.size_flags_vertical=Control.SIZE_EXPAND_FILL
	street_map.configure(town.city_layout,font)
	street_map.site_picked.connect(select_site_by_id)
	var map_controls:=row(left)
	action(map_controls,"看全城",street_map.fit_city)
	action(map_controls,"看街坊",street_map.fit_neighborhood)
	var keys:=Label.new()
	keys.text="拖动平移 · 滚轮缩放 · 点选场所"
	keys.add_theme_font_size_override("font_size",13)
	map_controls.add_child(keys)
	tabs.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_child(tabs)
	var places:=page("城中场所")
	venues.size_flags_vertical=Control.SIZE_EXPAND_FILL
	places.add_child(venues)
	for site in town.city_layout.sites: venues.add_item(site.name)
	venues.item_selected.connect(select_venue)
	label(places,venue_info)
	places.add_child(venue_crew)
	venue_crew.item_selected.connect(func(index:int): open_person(venue_crew.get_item_id(index)))
	var venue_buttons:=row(places)
	action(venue_buttons,"到门前",visit_venue)
	action(venue_buttons,"步行引路",guide_venue)
	var people:=page("居民名册")
	var filter_row:=row(people)
	search_name.placeholder_text="姓名、年龄、行当、性情…"
	search_name.clear_button_enabled=true
	search_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filter_row.add_child(search_name)
	search_name.text_submitted.connect(search_roster)
	search_name.text_changed.connect(func(value:String):if value.is_empty() and not query.is_empty(): search_roster(""))
	action(filter_row,"查找",func():search_roster(search_name.text))
	var pager:=row(people)
	previous=action(pager,"上一页",func():change_page(-1))
	pager.add_child(person_page)
	following=action(pager,"下一页",func():change_page(1))
	roster.size_flags_vertical=Control.SIZE_EXPAND_FILL
	people.add_child(roster)
	roster.item_selected.connect(func(index:int): select_person(roster.get_item_metadata(index)))
	label(people,person_info)
	var people_buttons:=row(people)
	person_action=action(people_buttons,"看此人当下在做什么",watch_person)
	person_job=action(people_buttons,"查此人岗位",func():show_job(town.townsfolk.resident_state(selected_person).job_id); tabs.current_tab=2)
	person_kin=action(people_buttons,"查看亲人",func():open_person(town.townsfolk.resident_state(selected_person).kin))
	person_portrait=action(people_buttons,"看照片",show_portrait)
	var jobs:=page("百业岗位")
	var intro:=Label.new()
	intro.text="全剧本岗位簿　·　%d 个基础行当，%d 种岗位配置"%[Jobs.TRADES.size(),Jobs.TOTAL]
	label(jobs,intro)
	for trade in Jobs.TRADES: job_trade.add_item(trade[0])
	jobs.add_child(job_trade)
	job_trade.item_selected.connect(func(index:int):show_job(1+index*4000))
	var find:=row(jobs)
	var number_label:=Label.new()
	number_label.text="岗位号"
	find.add_child(number_label)
	job_num.min_value=1
	job_num.max_value=Jobs.TOTAL
	job_num.rounded=true
	job_num.allow_greater=false
	find.add_child(job_num)
	job_num.value_changed.connect(func(v:float):show_job(roundi(v)))
	action(find,"另翻一页",func():show_job(randi_range(1,Jobs.TOTAL)))
	label(jobs,job_info)
	tabs.tab_changed.connect(change_tab)
	show_job(1)
	hide()

func change_tab(index:int)->void:
	if index==0: select_venue(selected_site)
	elif index==1: select_person(selected_person)

func open_book()->void:
	var layout:Dictionary=town.city_layout
	var extent:Vector2=layout.bounds.size
	title_label.text=town.town_name+" · 坊市与百业"
	var Census = preload("res://atlas/census.gd")
	var realm:Vector2 = Census.realm_span_km(town.town_rank, town.town_name)
	area_label.text="%s　｜　辖区　东西 %.0f 公里 × 南北 %.0f 公里　·　%s　｜　%s 东西 %.0f 米 × 南北 %.0f 米　｜　在籍 %s 人 / %s 户　｜　近景名册 %d 人" % [
		Census.nation_caption(town.town_name),
		realm.x, realm.y, Census.format_realm(Census.realm_km2(town.town_rank, town.town_name)),
		"城墙以内" if layout.walled else "聚落范围", extent.x, extent.y,
		Census.format_count(Census.people_at(town.town_rank)),Census.format_count(Census.households_at(town.town_rank)),
		town.townsfolk.population_size()]
	show()
	street_map.set_player(town.local_point())
	refresh_roster()
	if tabs.current_tab==1: select_person(selected_person)
	else: select_venue(selected_site)
	street_map.fit_city()

func _input(event:InputEvent)->void:
	if is_visible_in_tree() and event is InputEventKey and event.keycode==KEY_ESCAPE and event.pressed:
		get_viewport().set_input_as_handled()
		if portrait_dialog and portrait_dialog.visible:
			portrait_dialog.hide()
		else:
			hide()

func select_venue(index:int)->void:
	if index<0 or index>=town.city_layout.sites.size(): return
	selected_site=index
	venues.select(index)
	var site:Dictionary=town.city_layout.sites[index]
	street_map.set_focus(site.entrance,site.name)
	var description:String=SERVICES.get(site.id,"")
	if site.id=="guesthouse":description+="　营业 "+Jobs.GUEST_HOURS_TEXT
	venue_info.text="%s　｜　%s　｜　距你 %.0f 米\n%s"%[site.name,town.neighborhood(site.entrance),town.local_point().distance_to(site.entrance),description]
	venue_crew.clear()
	venue_crew.add_item("查看此处的值勤名册",-2)
	venue_crew.set_item_disabled(0,true)
	for i in town.townsfolk.people.size():
		var worker:Dictionary=town.townsfolk.resident_state(i)
		if worker.facility_id==site.id:
			venue_crew.add_item("%s　%s　·　%s"%[worker.name,worker.role,worker.status],i)
	venue_crew.disabled=venue_crew.item_count<2
	venue_crew.select(0)

func select_site_by_id(id:String)->void:
	tabs.current_tab=0
	for i in town.city_layout.sites.size():
		if town.city_layout.sites[i].id==id:
			select_venue(i)
			return

func visit_venue()->void:
	hide()
	town.visit_frontage(town.city_layout.sites[selected_site])

func guide_venue()->void:
	hide()
	town.guide_to(town.city_layout.sites[selected_site])

func change_page(step:int)->void:
	current_page+=step
	refresh_roster()
	if roster.item_count:select_person(roster.get_item_metadata(0))

func listing(index:int)->Dictionary:
	if not listings.has(index):
		listings[index]=town.townsfolk.resident_listing(index)
	return listings[index]

func search_roster(value:String)->void:
	query=value.strip_edges()
	matches.clear()
	if not query.is_empty():
		var age_term:=query.trim_suffix("岁").strip_edges()
		var age_query:=query.ends_with("岁") and age_term.is_valid_int()
		for i in town.townsfolk.population_size():
			var p:=listing(i)
			if age_query:
				if p.age==int(age_term): matches.append(i)
				continue
			var life:String=p.stage_of_life
			var child:=" 未成年" if p.age<18 else ""
			var single:=" 单身" if p.relation in ["未娶","未嫁","独居","丧偶","守寡"] else ""
			var official:=" 官员" if p.role in ["郡守","县令","州牧","京县令","乡啬夫"] else ""
			var person_text:="%s %s %s %s %d岁 %s %s %s%s%s%s"%[
				p.name,p.role,p.workplace,p.sex,p.age,p.relation,life,p.personality,child,single,official]
			if query in person_text or query==str(i+1):
				matches.append(i)
	current_page=0
	refresh_roster()
	if roster.item_count:select_person(roster.get_item_metadata(0))

func result_count()->int:
	return town.townsfolk.population_size() if query.is_empty() else matches.size()

func refresh_roster()->void:
	var total:=result_count()
	current_page=clampi(current_page,0,maxi(0,ceili(total/float(PAGE))-1))
	roster.clear()
	for slot in range(current_page*PAGE,mini((current_page+1)*PAGE,total)):
		var i:=slot if query.is_empty() else matches[slot]
		var person:=listing(i)
		var n:=roster.add_item("%04d  %s  %s%d岁  %s  %s"%[i+1,person.name,person.sex,person.age,person.role,person.relation])
		roster.set_item_metadata(n,i)
	previous.disabled=current_page==0
	following.disabled=(current_page+1)*PAGE>=total
	person_page.text="%d / %d 页"%[current_page+1,ceili(total/float(PAGE))]
	if total==0: person_page.text="未找到居民"
	person_info.visible=total>0
	person_action.get_parent().visible=total>0

func open_person(index:int)->void:
	if index<0 or index>=town.townsfolk.population_size(): return
	query=""
	search_name.text=""
	current_page=index/PAGE
	refresh_roster()
	tabs.current_tab=1
	select_person(index)

func select_person(index:int)->void:
	var person:Dictionary=town.townsfolk.resident_state(index)
	if person.is_empty():return
	selected_person=index
	var local_index:=(index if query.is_empty() else matches.find(index))-current_page*PAGE
	if local_index>=0 and local_index<roster.item_count: roster.select(local_index)
	var pos:Vector3=person.position
	street_map.set_focus(Vector2(pos.x,pos.z),person.name)
	update_person(person)

func update_person(p:Dictionary)->void:
	person_info.text="%s　%s · %d 岁 · %s\n%s　｜　%s\n%s　·　住处 %s\n性情　%s"%[
		p.name,p.sex,p.age,p.relation,p.role,p.action,p.workplace,p.home,p.personality]
	if p.job_id>0: person_info.text+="\n%s　｜　%s　·　%d / %d 批"%[p.status,p.shift,p.quantity,p.target]
	else: person_info.text+="\n%s　｜　出门时段 %s"%[p.status,p.shift]
	person_job.visible=p.job_id>0
	person_kin.visible=p.kin>=0
	person_action.text="查看住处" if p.status=="休息" else "到现场看此人"

func show_portrait()->void:
	if not person_portrait.is_visible_in_tree(): return
	var person:Dictionary=town.townsfolk.resident_state(selected_person)
	if person.is_empty(): return
	if not portrait_dialog:
		portrait_dialog=AcceptDialog.new()
		portrait_dialog.ok_button_text="返回名册"
		portrait_dialog.theme=theme
		portrait_dialog.transient=true
		portrait_dialog.exclusive=true
		add_child(portrait_dialog)
		var column:=VBoxContainer.new()
		column.add_theme_constant_override("separation",8)
		portrait_dialog.add_child(column)
		portrait_image=TextureRect.new()
		portrait_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		portrait_image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		column.add_child(portrait_image)
		portrait_caption=Label.new()
		portrait_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		portrait_caption.add_theme_font_size_override("font_size",14)
		column.add_child(portrait_caption)
		portrait_original=portrait_dialog.add_button("专属立绘",true,"original")
		portrait_dialog.custom_action.connect(func(_id:StringName):
			showing_original=not showing_original
			update_portrait(town.townsfolk.resident_state(selected_person)))
	showing_original=false
	update_portrait(person)
	portrait_dialog.size=Vector2i.ZERO
	portrait_dialog.popup_centered()

func update_portrait(person:Dictionary)->void:
	var special:bool=town.town_name=="洛阳" and person.name=="秦阿兰" and person.facility_id=="music"
	portrait_original.visible=special and ResourceLoader.exists(QIN_PORTRAIT)
	portrait_original.text="同龄参考照" if showing_original else "专属立绘"
	portrait_dialog.title="%s · %s · %d 岁"%[person.name,person.sex,person.age]
	var photo:Texture2D
	if showing_original and portrait_original.visible:
		photo=load(QIN_PORTRAIT)
		portrait_caption.text="秦阿兰专属立绘 · 洛阳乐坊"
	else:
		var path:=PORTRAIT_PATH%person.age
		if ResourceLoader.exists(path):
			var plate:Texture2D=load(path)
			if plate:
				var half:=plate.get_width()*.5
				var tile:=AtlasTexture.new()
				tile.atlas=plate
				tile.region=Rect2(half*person.variant,0.,half,plate.get_height())
				tile.filter_clip=true
				photo=tile
		portrait_caption.text="AI 生成的唐风参考照 · %s · %d 岁"%[person.sex,person.age] if photo else "同龄参考照暂未收录"
	portrait_image.texture=photo
	var viewport_size:=get_viewport_rect().size
	var ratio:=float(photo.get_width())/photo.get_height() if photo else .889
	var height:=minf(620.,minf(viewport_size.y*.74,viewport_size.x*.82/ratio))
	portrait_image.custom_minimum_size=Vector2(height*ratio,height)

func watch_person()->void:
	hide()
	town.observe_resident(selected_person)

func show_job(id:int)->void:
	var job:Dictionary=Jobs.describe(id)
	if job.is_empty(): return
	job_num.set_value_no_signal(id)
	job_trade.select(job.trade_index)
	job_info.text="第 %06d 号　%s\n\n场所　%s\n产品或服务　%s\n工序　%s\n职分　%s\n班次　%s\n班产目标　%d 批"%[
		id,job.title,job.workplace,job.product,job.action,job.responsibility,job.shift,job.target]

func _process(dt:float)->void:
	if not visible or tabs.current_tab!=1 or roster.item_count==0:return
	tick-=dt
	if tick<=0:
		tick=.45
		var p:Dictionary=town.townsfolk.resident_state(selected_person)
		if not p.is_empty(): update_person(p)
