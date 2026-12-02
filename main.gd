extends Control

var world = preload("res://world.gd").new()
var active_lane := 1
var selected := 0
var playing := false

var planning := false
var path: Array = []
var leader := 0
var ratio := 60
var rations := 2
var notice := ""

func draft() -> void:
	if not world.army.is_empty():
		world.log_text="已有军团在途，推进月份后继续行军。"
	elif world.owner[selected]!=world.player:
		world.log_text="先选择己方出发城，再点出征。"
	else:
		planning=true
		path=[selected]
		notice="依次点选相邻城池，己城可中转，最后选外城。"
	refresh()

func route_click(city: int) -> void:
	if path.has(city):
		path.resize(path.find(city)+1)
	elif world.owner[path.back()]!=world.player or not world.adjacent(path.back(),city):
		notice="先点已有路线撤回至该城，再选择相邻目的地。"
	else:
		path.append(city)
		notice=""
	refresh()

func dispatch() -> void:
	notice=world.dispatch(path,leader,ratio,rations)
	if notice.is_empty(): planning=false
	refresh()

func planner() -> void:
	var img:=TextureRect.new()
	var tex:=AtlasTexture.new()
	tex.atlas=preload("res://art/people.png")
	var width:=tex.atlas.get_width()/3.0
	tex.region=Rect2(leader*width,0,width,tex.atlas.get_height())
	img.texture=tex
	img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	place(img,16,493,160,250)
	var names:=PackedStringArray()
	for city in path: names.append(world.NAMES[city])
	label("军议　"+" → ".join(names),195,491,980,28)
	var force:=floori(world.soldiers[path[0]]*ratio/100.0)
	label("%s　%s　｜　出兵 %d　留守 %d　装粮 %d" % [world.LEADERS[leader],world.TALENTS[leader],force,world.soldiers[path[0]]-force,world.monthly_ration(force,leader)*rations],195,551,985,20)
	label(notice if notice else "按月行军，每月一段道路。",195,605,980,19)
	button("换将",192,675,122,func(): leader=(leader+1)%3; refresh())
	button("兵力 %d%%" % ratio,322,675,160,func(): ratio=40+(ratio-40+20)%60; refresh())
	button("粮 %d 个月" % rations,490,675,170,func(): rations=rations%3+1; refresh())
	button("发兵",688,675,165,dispatch)
	button("取消",867,675,140,func(): planning=false; refresh())


func _ready() -> void:
	var style := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei","SimHei","PingFang SC","Noto Sans CJK SC"])
	style.default_font = font
	theme = style
	refresh()

func place(node: Control, x: int, y: int, w: int, h: int) -> void:
	add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)

func label(value: String,x: int,y: int,w: int,pt: int) -> void:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size",pt)
	item.modulate = Color("#f3e3bf")
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(item,x,y,w,38)

func button(value: String,x: int,y: int,w: int,action: Callable) -> void:
	var item := Button.new()
	item.text = value
	item.add_theme_font_size_override("font_size",19)
	place(item,x,y,w,50)
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#203c36")
	skin.border_color = Color("#a88e5e")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(3)
	item.add_theme_stylebox_override("normal",skin)
	var hover := skin.duplicate()
	hover.bg_color = Color("#546448")
	item.add_theme_stylebox_override("hover",hover)
	item.pressed.connect(action)

func panel(y: int,h: int) -> void:
	var rect := ColorRect.new()
	rect.color = Color(0.07,0.13,0.12,0.95)
	place(rect,0,y,1200,h)

func begin(side: int) -> void:
	world = preload("res://world.gd").new()
	world.player = side
	selected = side
	playing = true
	refresh()

func select_city(city: int) -> void:
	if planning:
		route_click(city)
		return
	selected = city
	refresh()

func order(value: String) -> void:
	if value=="出征":
		draft()
		return
	world.act(value,selected)
	refresh()

func road(a: Vector2,b: Vector2, highlighted := false) -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array([a,b])
	line.width = 8 if highlighted else 4
	line.default_color = Color("#ffe197") if highlighted else Color("#c9a771")
	line.antialiased = true
	add_child(line)

func choose_lane(lane: int) -> void:
	active_lane = lane
	refresh()

func give_order(tactic: int) -> void:
	world.battle.clash(active_lane,tactic)
	refresh()

func retreat() -> void:
	world.battle.done = true
	world.battle.withdrawn = true
	refresh()

func return_from_battle() -> void:
	world.finish_battle()
	refresh()

func battle_screen() -> void:
	var b = world.battle
	var backdrop := TextureRect.new()
	backdrop.texture = preload("res://art/battle.png")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	place(backdrop,0,64,1200,430)
	panel(480,280)
	label("%s之战　·　第 %d / 5 轮" % [world.NAMES[b.target],b.round_no],420,12,720,23)
	var names := ["左翼","中军","右翼"]
	for i in 3:
		var title := "%s　%s　%s" % ["◆" if active_lane==i else "◇",names[i],"敌军主攻" if b.enemy_lane==i else "交战"]
		button(title,50+i*385,344,332,choose_lane.bind(i))
		var strip := ColorRect.new()
		strip.color=Color("#192c2a")
		place(strip,50+i*385,399,332,51)
		label("我 %d　敌 %d　阵地 %+d" % [b.friendly[i],b.hostile[i],b.control_points[i]],60+i*385,403,315,19)
	if b.done:
		label("占领城池" if b.won else ("主动撤军" if b.withdrawn else "攻势受挫"),32,496,700,34)
		label("%s　我方余兵 %d，敌方余兵 %d。" % [b.last_report,b.friendly_sum(),b.enemy_sum()],32,560,1100,22)
		button("收兵回图",32,672,230,return_from_battle)
		return
	label("调度%s" % names[active_lane],32,490,700,32)
	label("突击加大双方损耗；迎击克制敌军主攻；调兵从较强友翼抽调四成兵力。五轮后比较三路阵地。",32,552,1130,21)
	label(b.last_report,32,610,1100,19)
	button("集中突击",32,675,230,give_order.bind(0))
	button("列阵迎击",282,675,230,give_order.bind(1))
	button("调兵增援",532,675,230,give_order.bind(2))
	button("撤回余部",936,675,205,retreat)


func refresh() -> void:
	for item in get_children():
		remove_child(item)
		item.queue_free()
	var map := TextureRect.new()
	map.texture = preload("res://art/river.png")
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	place(map,0,0,1200,545)
	panel(0,64)
	label("汉末世家",28,8,300,34)
	panel(480,280)
	if not playing:
		label("群雄逐鹿",45,495,750,38)
		label("选择势力，从一城起家。经营粮田、招募部曲、培养家人，争夺道路相连的八城。",45,562,1100,22)
		button("三维全国地图",690,650,260,func(): get_tree().change_scene_to_file("res://atlas/atlas.tscn"))
		button("曹操　·　许县",45,650,260,begin.bind(0))
		button("袁术　·　汝南",330,650,260,begin.bind(1))
		return
	label("%s势力　　%d 年 %d 月" % [world.FACTIONS[world.player],190+int(world.month/12.0),1+world.month%12],750,14,445,22)
	if world.battle != null:
		battle_screen()
		return
	for edge in world.ROADS:
		road(world.POS[edge[0]],world.POS[edge[1]])
	var route: Array = path if planning else world.army.get("route",[])
	for i in range(1,route.size()):
		road(world.POS[route[i-1]],world.POS[route[i]],true)
	for i in world.owner.size():
		var side: int = world.owner[i]
		var holder: String = world.FACTIONS[side] if side >= 0 else "独立"
		button("%s · %s" % [world.NAMES[i],holder],int(world.POS[i].x)-71,int(world.POS[i].y)-25,142,select_city.bind(i))
	if planning:
		planner()
		return
	if world.finished():
		label("八城归一" if world.owner.count(world.player)==world.owner.size() else "城池尽失",45,500,1000,38)
		label(world.log_text,45,567,1100,22)
		button("重新选择势力",45,650,230,func(): playing=false; refresh())
		return
	label("%s　　粮 %d　　兵 %d　　田 %d" % [world.NAMES[selected],world.stores[selected],world.soldiers[selected],world.fields[selected]],30,490,1160,27)
	label("子女 %d 岁　 学业 %d　 %s　 %s　 孙辈 %d" % [world.child_age,world.training,"已任官" if world.appointed else "待任官","已婚" if world.married else "未婚",world.births],30,544,1150,20)
	label(world.log_text,30,598,1140,20)
	if not world.army.is_empty():
		var a: Dictionary=world.army
		label("%s军 · %s → %s　余粮 %d" % [world.LEADERS[a.leader],world.NAMES[a.route[a.step]],world.NAMES[a.route[a.step+1]],a.grain],30,426,1050,22)
	var options := ["垦田","募兵","出征","授业","任官","联姻","休养"]
	for i in options.size():
		button(options[i],30+164*i,675,148,order.bind(options[i]))





