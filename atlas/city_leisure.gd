extends PanelContainer

const Jobs = preload("res://atlas/city_jobs.gd")
const EVENTS := {
	"market":["市口投壶","投三支矢。压准铜色刻度出手，两中便可取回赌彩。",2],
	"tea":["茶摊歇脚","买一盏热茶，向茶人打听另一处市井去处。",1],
	"music":["乐坊听曲","日中开场，听一段琴声。",2],
	"guesthouse":["曲巷夜话","入夜开门，饮一盏并与来客说话。",2]
}
const ROUND_SIZE:=3
const AIM_CENTRE:=.68
const AIM_WINDOW:=.10

var town
var purse:Dictionary={"coins":12}
var venues:Array[Dictionary]=[]
var picker:=OptionButton.new()
var shield:=Control.new()
var heading:=Label.new()
var detail:=Label.new()
var result:=Label.new()
var balance:=Label.new()
var go:=Button.new()
var join:=Button.new()
var follow:=Button.new()
var aim:=ProgressBar.new()
var mark:=ColorRect.new()
var sound:=AudioStreamPlayer3D.new()
var projectile:MeshInstance3D
var seconds:=0.
var attempts:=0
var hits:=0
var playing:=false
var flight:=0.
var hit_last:=false
var hint:Dictionary={}
var hour:=10.

func setup(district,font:Font)->void:
	town=district
	get_parent().add_child(shield)
	get_parent().move_child(shield,get_index())
	shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shield.mouse_filter=Control.MOUSE_FILTER_STOP
	shield.hide()
	for site:Dictionary in town.city_layout.sites:
		if EVENTS.has(site.id):
			venues.append(site)
			picker.add_item(EVENTS[site.id][0])
	if venues.is_empty():
		hide()
		return
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	offset_left=-358.
	offset_right=-18.
	offset_top=-195.
	theme=Theme.new()
	theme.default_font=font
	theme.default_font_size=16
	var paper:=StyleBoxFlat.new()
	paper.bg_color=Color("#211e1bef")
	paper.border_color=Color("#a38051")
	paper.set_border_width_all(1)
	paper.set_corner_radius_all(6)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]: paper.set_content_margin(side,15.)
	add_theme_stylebox_override("panel",paper)
	var rows:=VBoxContainer.new()
	rows.add_theme_constant_override("separation",8)
	add_child(rows)
	var top:=HBoxContainer.new()
	rows.add_child(top)
	heading.add_theme_font_size_override("font_size",23)
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top.add_child(heading)
	var close:=Button.new()
	close.text="返回  Esc"
	close.pressed.connect(close_menu)
	top.add_child(close)
	rows.add_child(picker)
	picker.item_selected.connect(func(_i:int): result.text=""; hint={}; refresh())
	for label in [balance,detail,result]:
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(label)
	result.modulate=Color("#f1cf98")
	aim.max_value=1.
	aim.step=0.
	aim.show_percentage=false
	aim.custom_minimum_size.y=22.
	rows.add_child(aim)
	mark.color=Color("#ebb56cb5")
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	aim.add_child(mark)
	mark.anchor_left=AIM_CENTRE-AIM_WINDOW
	mark.anchor_right=AIM_CENTRE+AIM_WINDOW
	mark.anchor_bottom=1.
	var buttons:=HBoxContainer.new()
	rows.add_child(buttons)
	for button in [go,join,follow]: buttons.add_child(button)
	go.text="到场所门前"
	go.pressed.connect(visit)
	join.pressed.connect(participate)
	follow.text="沿街去看看"
	follow.pressed.connect(func(): town.guide_to(hint); close_menu())
	sound.max_distance=19.
	sound.unit_size=4.
	sound.volume_db=-5.
	sound.finished.connect(func(): refresh())
	town.add_child(sound)
	var shaft:=CylinderMesh.new()
	shaft.top_radius=.007
	shaft.bottom_radius=.009
	shaft.height=.43
	projectile=MeshInstance3D.new()
	projectile.mesh=shaft
	var wood:=StandardMaterial3D.new()
	wood.albedo_color=Color("#c9a466")
	projectile.material_override=wood
	town.add_child(projectile)
	projectile.hide()
	hide()

func nearby_index()->int:
	if not town.on_foot: return -1
	var chosen:=-1
	var distance:=6.0
	for i in venues.size():
		var metres:float=town.local_point().distance_to(venues[i].entrance)
		if metres<distance:
			distance=metres
			chosen=i
	return chosen

func open_menu(index:=-1)->void:
	if venues.is_empty(): return
	if index<0: index=nearby_index()
	if index>=0: picker.select(index)
	result.text=""
	hint={}
	shield.show()
	show()
	refresh()

func close_menu()->void:
	if playing:
		playing=false
		projectile.hide()
		flight=0.
	shield.hide()
	hide()

func _input(event:InputEvent)->void:
	if not is_visible_in_tree() or not (event is InputEventKey) or not event.pressed or event.echo: return
	if event.keycode==KEY_ESCAPE:
		close_menu()
		get_viewport().set_input_as_handled()
	elif event.keycode==KEY_SPACE and playing:
		throw_arrow()
		get_viewport().set_input_as_handled()

func is_open(site:Dictionary)->bool:
	match site.id:
		"market": return hour>=7. and hour<19.
		"tea": return hour>=8. and hour<19.
		"music": return hour>=12. and hour<19.
		"guesthouse": return Jobs.guesthouse_open(hour)
	return false

func refresh()->void:
	if venues.is_empty(): return
	var site:=venues[picker.selected]
	var event:Array=EVENTS[site.id]
	var at_venue:=nearby_index()==picker.selected
	var hours:String={"market":"07:00–19:00","tea":"08:00–19:00","music":"12:00–19:00","guesthouse":Jobs.GUEST_HOURS_TEXT}[site.id]
	heading.text=event[0]
	balance.text="钱囊 %d 文　·　%s"%[purse.coins,hours]
	detail.text=event[1] if at_venue else "%s　距此 %.0f 米\n%s"%[site.name,town.local_point().distance_to(site.entrance),event[1]]
	if not is_open(site): detail.text+="\n此时歇业。"
	picker.disabled=playing
	go.visible=not at_venue
	join.visible=at_venue
	join.disabled=(flight>0. if playing else (not is_open(site) or purse.coins<event[2] or (site.id=="music" and sound.playing)))
	var call_to_action:String={"market":"开一局","tea":"买茶","music":"听一曲","guesthouse":"进馆"}[site.id]
	join.text="出手  Space" if playing else "%s  %d 文"%[call_to_action,event[2]]
	aim.visible=playing
	follow.visible=not hint.is_empty()

func visit()->void:
	town.visit_frontage(venues[picker.selected])
	close_menu()

func participate()->void:
	if playing:
		throw_arrow()
		return
	var site:=venues[picker.selected]
	if nearby_index()!=picker.selected or not is_open(site): return
	var price:int=EVENTS[site.id][2]
	if purse.coins<price or (site.id=="music" and sound.playing): return
	purse.coins-=price
	hint={}
	match site.id:
		"market":
			playing=true
			attempts=0
			hits=0
			seconds=0.
			aim.value=0.
			var at:=preload("res://atlas/city_workstations.gd").world(site,target_local(site))
			var facing:Vector2=at-town.local_point()
			if facing.length()<1.6:
				var outward:=Vector2(sin(site.angle),cos(site.angle))
				var line:=at+outward*2.65
				town.start_walk(town.townsfolk.world_point(line))
				facing=at-line
			town.heading=atan2(-facing.x,-facing.y)
			town.elevation=-atan2(.65,facing.length())
			town.refresh_camera()
			result.text="第一支矢。等游标进铜色格再出手。"
		"music":
			var stage:Vector2=site.building
			sound.position=town.townsfolk.world_point(stage)+Vector3.UP
			if sound.stream==null: sound.stream=make_tune()
			sound.play()
			result.text="琴师拨弦起调。离开菜单后仍可在门前听完。"
		"tea", "guesthouse":
			var destination:="music" if site.id=="guesthouse" or hour>=12. else "market"
			for other:Dictionary in venues:
				if other.id==destination: hint=other
			if hint.is_empty(): hint=venues[0]
			result.text="客人说，%s今日有人来。%s"%[hint.name,"不妨到门前看看。" if is_open(hint) else "看准时辰再去，眼下还歇着。"]
	refresh()

func throw_arrow()->void:
	if not playing or flight>0.: return
	attempts+=1
	hit_last=absf(aim.value-AIM_CENTRE)<=AIM_WINDOW
	flight=.55
	projectile.show()
	refresh()

static func target_local(site:Dictionary)->Vector2:
	return Vector2(.85,site.size.y*.5+.51)

func update(dt:float,local_hour:float)->void:
	var old_hour:=floori(hour)
	hour=local_hour
	if not visible: return
	if old_hour!=floori(hour): refresh()
	if not playing: return
	if flight>0.:
		flight=maxf(0.,flight-dt)
		var site:=venues[picker.selected]
		var pot:=preload("res://atlas/city_workstations.gd").world(site,target_local(site))
		var from:Vector3=town.walker.position+Vector3.UP*1.33
		var to:Vector3=town.townsfolk.world_point(pot)+Vector3.UP*(.82 if hit_last else .22)
		if not hit_last: to+=Vector3(cos(site.angle),0.,-sin(site.angle))*.68
		var fraction:=1.-flight/.55
		projectile.position=from.lerp(to,fraction)+Vector3.UP*(sin(fraction*PI)*.48)
		var tangent:=to-from+Vector3.UP*cos(fraction*PI)*PI*.48
		if tangent.length_squared()>.001: projectile.quaternion=Quaternion(Vector3.UP,tangent.normalized())
		if flight==0.:
			projectile.hide()
			finish_throw()
	else:
		seconds+=dt
		aim.value=.5-.5*cos(seconds*(4.1+attempts*.73))

func finish_throw()->void:
	if hit_last: hits+=1
	var outcome:="入壶" if hit_last else "落在壶外"
	if attempts<ROUND_SIZE:
		result.text="%s。已投 %d / %d，中 %d。"%[outcome,attempts,ROUND_SIZE,hits]
	else:
		playing=false
		var prize:=3 if hits==2 else (5 if hits==3 else 0)
		purse.coins+=prize
		result.text="%s。三矢中 %d 矢。%s"%[outcome,hits,"取彩 %d 文。"%prize if prize>0 else "这局未取到彩。"]
	refresh()

static func make_tune()->AudioStreamWAV:
	const RATE:=16000
	const NOTES:=[57,60,62,64,67,64,62,60,57,55,57,60,62,60,57,55,52,55,57]
	const BEAT:=.50
	var count:=ceili((NOTES.size()*BEAT+1.2)*RATE)
	var samples:=PackedFloat32Array()
	samples.resize(count)
	for i in NOTES.size():
		var hz:=440.*pow(2.,(NOTES[i]-69)/12.)
		var offset:=floori(i*BEAT*RATE)
		for frame in mini(int(RATE*1.15),count-offset):
			var t:=float(frame)/RATE
			var angle:=TAU*hz*t
			var envelope:=minf(1.,t*520.)*exp(-5.8*t)
			samples[offset+frame]+=(sin(angle)+.32*sin(angle*2.003)+.13*sin(angle*3.01))*envelope*.29
	var pcm:=PackedByteArray()
	pcm.resize(count*2)
	for i in count: pcm.encode_s16(i*2,roundi(clampf(samples[i],-1.,1.)*32767.))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=RATE
	stream.data=pcm
	return stream
