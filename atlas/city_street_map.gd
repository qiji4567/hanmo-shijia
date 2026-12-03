extends Control

signal site_picked(id:String)

const INK := Color("#192c2c")
const PAPER := Color("#30423a")
const BLOCK_TINTS := [Color("#354c40"), Color("#394c41"), Color("#38483c")]
const LANE := Color("#9f8f69")
const AVENUE := Color("#c4ab79")
const WALL := Color("#d8c39a")
const HOUSE := Color("#a09375")
const SITE := Color("#ead39b")
const PLAYER := Color("#8fdfd1")
const TEXT := Color("#f4e9cb")
const BORDER := Color("#687662")
const GATE_NAMES := {"north":"北门","south":"南门","west":"西门","east":"东门"}

var _layout:Dictionary
var _font:Font
var _center := Vector2.ZERO
var _pixels_per_metre := 1.
var _mode := "city"
var _focus := Vector2.INF
var _caption := ""
var _player := Vector2.INF
var _drawn_player := Vector2.INF
var _press := Vector2.ZERO
var _dragged := false
var _held := false
var _label_rects:Array[Rect2] = []
var _label_hits:Array[Dictionary] = []

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_resize)
	_resize()

func configure(layout:Dictionary,font:Font) -> void:
	_layout = layout
	_font = font if font else ThemeDB.fallback_font
	_focus = Vector2.INF
	_caption = ""
	_player = Vector2.INF
	_drawn_player = Vector2.INF
	fit_city()

func set_focus(point:Vector2,caption:String) -> void:
	if point.is_equal_approx(_focus) and _caption == caption:
		return
	_focus = point
	_caption = caption
	if point.is_finite():
		fit_neighborhood()
	else:
		queue_redraw()

func set_player(point:Vector2) -> void:
	_player = point
	if point.is_finite() != _drawn_player.is_finite() or (point.is_finite() and point.distance_to(_drawn_player)*_pixels_per_metre >= .65):
		queue_redraw()

func _map_rect() -> Rect2:
	# Keep the compass and scale outside the fitted city bounds at small sizes.
	return Rect2(12.,16.,maxf(1.,size.x-24.),maxf(1.,size.y-50.))

func _city_scale() -> float:
	var rect := _map_rect()
	var bounds:Rect2 = _layout.bounds
	return maxf(.0001,minf(rect.size.x/bounds.size.x,rect.size.y/bounds.size.y))

func fit_city() -> void:
	_mode = "city"
	if not _layout.is_empty():
		var bounds:Rect2 = _layout.bounds
		_center = bounds.get_center()
		_pixels_per_metre = _city_scale()
	queue_redraw()

func fit_neighborhood() -> void:
	_mode = "neighborhood"
	if not _layout.is_empty():
		_center = _focus if _focus.is_finite() else (_player if _player.is_finite() else Vector2.ZERO)
		var rect := _map_rect()
		_pixels_per_metre = maxf(_city_scale(),minf(rect.size.x/210.,rect.size.y/175.))
	queue_redraw()

func _resize() -> void:
	match _mode:
		"city": fit_city()
		"neighborhood": fit_neighborhood()
		_: queue_redraw()

func _screen(world:Vector2) -> Vector2:
	return _map_rect().get_center()+(world-_center)*_pixels_per_metre

func _world(screen:Vector2) -> Vector2:
	return _center+(screen-_map_rect().get_center())/_pixels_per_metre

func _zoom(around:Vector2,factor:float) -> void:
	if _layout.is_empty():
		return
	var fixed := _world(around)
	_pixels_per_metre = clampf(_pixels_per_metre*factor,_city_scale()*.75,maxf(8.,_city_scale()*4.))
	_center += fixed-_world(around)
	_mode = "manual"
	queue_redraw()

func _gui_input(event:InputEvent) -> void:
	if _layout.is_empty():
		return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom(event.position, 1.28 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.28)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press = event.position
				_held = true
				_dragged = false
			else:
				if _held and not _dragged:
					_pick(event.position)
				_held = false
			accept_event()
	elif event is InputEventMouseMotion and _held:
		if not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_held = false
			return
		if _dragged or event.position.distance_to(_press)>3.:
			_center -= (event.relative if _dragged else event.position-_press)/_pixels_per_metre
			_dragged = true
			_mode = "manual"
			queue_redraw()
		accept_event()
	elif event is InputEventMagnifyGesture:
		_zoom(event.position,event.factor)
		accept_event()
	elif event is InputEventPanGesture:
		_center += event.delta*12./_pixels_per_metre
		_mode = "manual"
		queue_redraw()
		accept_event()

func _pick(pixel:Vector2) -> void:
	var closest := ""
	var best := 9.
	for site in _layout.sites:
		var distance := _screen(site.entrance).distance_to(pixel)
		if distance<best:
			closest = site.id
			best = distance
	if closest.is_empty():
		for hit in _label_hits:
			if hit.rect.has_point(pixel):
				closest = hit.id
				break
	if not closest.is_empty():
		site_picked.emit(closest)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	if _layout.is_empty() or size.x<24. or size.y<32.:
		return
	if not _font:
		_font = ThemeDB.fallback_font
	_label_rects.clear()
	_label_hits.clear()
	var scale_area := Rect2(4.,size.y-29.,105.,26.)
	var compass_area := Rect2(size.x-35.,3.,33.,43.)
	_label_rects.append(scale_area)
	_label_rects.append(compass_area)
	var visible_area := Rect2(_world(Vector2.ZERO),size/_pixels_per_metre).grow(2./_pixels_per_metre)
	var bounds:Rect2 = _layout.bounds
	var city := Rect2(_screen(bounds.position),bounds.size*_pixels_per_metre)
	draw_rect(city,PAPER)
	for i in _layout.blocks.size():
		var block:Rect2 = _layout.blocks[i]
		if visible_area.intersects(block):
			var rect := Rect2(_screen(block.position),block.size*_pixels_per_metre)
			draw_rect(rect,BLOCK_TINTS[i%3])
			if minf(rect.size.x,rect.size.y)>21.:
				_draw_ward_hatching(rect)
	if _layout.walled and visible_area.intersects(Rect2(-65.,-46.,130.,94.)):
		_draw_inner_quarter()
	if 14.*_pixels_per_metre >= 1.1:
		for lot in _layout.lots:
			if visible_area.has_point(lot.building):
				_building(lot,HOUSE)
	var lanes := PackedVector2Array()
	var avenues := PackedVector2Array()
	for road in _layout.roads:
		var a:Vector2 = road.a
		var b:Vector2 = road.b
		if not Rect2(a,Vector2.ZERO).expand(b).grow(5.).intersects(visible_area):
			continue
		var marks:PackedVector2Array = avenues if road.width>=8. else lanes
		marks.append(_screen(a))
		marks.append(_screen(b))
	if not lanes.is_empty():
		draw_multiline(lanes,LANE,maxf(.7,6.*_pixels_per_metre),true)
	if not avenues.is_empty():
		draw_multiline(avenues,AVENUE,maxf(1.2,8.*_pixels_per_metre),true)
	for street in _layout.streets:
		draw_line(_screen(street.a),_screen(street.b),AVENUE.lightened(.08),maxf(1.2,6.*_pixels_per_metre),true)
	if _layout.walled:
		_draw_wall(bounds)
	for site in _layout.sites:
		if visible_area.has_point(site.building):
			_building(site,SITE)
		var p := _screen(site.entrance)
		draw_circle(p,3.8,INK,true,-1.,true)
		draw_circle(p,2.4,SITE,true,-1.,true)
	_drawn_player = _player
	if _player.is_finite():
		var p := _screen(_player)
		draw_circle(p,6.,INK,true,-1.,true)
		draw_circle(p,4.,PLAYER,true,-1.,true)
	if _focus.is_finite():
		var p := _screen(_focus)
		draw_arc(p,7.2,0.,TAU,28,Color("#edb875"),1.6,true)
		var id := ""
		for site in _layout.sites:
			if _caption == site.name:
				id = site.id
				break
		_label(p,_caption,id)
	if _player.is_finite():
		_label(_screen(_player),"所在位置","",PLAYER)
	for site in _layout.sites:
		if site.name != _caption:
			_label(_screen(site.entrance),site.name,site.id)
	if _layout.walled:
		for side in GATE_NAMES:
			_label(_screen(_layout.gates[side]),GATE_NAMES[side],"",WALL)
	for quarter in _layout.quarters:
		var offset := Vector2(0.,18.) if _mode=="city" else Vector2(0.,27.)
		_label(_screen(quarter.center)+offset,quarter.name,"",Color("#aecbb3"))
	if _pixels_per_metre>.24:
		for street in _layout.streets:
			var anchor := Geometry2D.get_closest_point_to_segment(_center,street.a,street.b)
			_label(_screen(anchor),street.name,"",Color("#d1bb8b"))
	_draw_scale(scale_area)
	_draw_compass(compass_area)
	draw_rect(Rect2(Vector2.ONE*.5,size-Vector2.ONE),BORDER,false,1.)

func _draw_ward_hatching(rect:Rect2) -> void:
	# A single hatch denotes a residential block. Only the surveyed frontage
	# lots get individually drawn roofs. Keep the pattern stable under panning.
	var step_m := maxf(9.,11./_pixels_per_metre)
	var step := step_m*_pixels_per_metre
	var u := step
	while u < rect.size.x+rect.size.y:
		var start := Vector2(maxf(0.,u-rect.size.y),minf(u,rect.size.y))
		var end := Vector2(minf(u,rect.size.x),maxf(0.,u-rect.size.x))
		draw_line(rect.position+start,rect.position+end,Color("#78907935"),1.,true)
		u += step

func _draw_inner_quarter() -> void:
	# The original market, gate approach, administrative hall and the sixteen
	# courtyard houses occupy the historic core reserved by CityLayout.CORE.
	var lane_starts := PackedVector2Array()
	for x in [-35.,35.]:
		lane_starts.append(_screen(Vector2(x,-42.)))
		lane_starts.append(_screen(Vector2(x,42.)))
	for z in [-20.,27.]:
		lane_starts.append(_screen(Vector2(-61.5,z)))
		lane_starts.append(_screen(Vector2(61.5,z)))
	draw_multiline(lane_starts,LANE,maxf(.75,3.5*_pixels_per_metre),true)
	draw_line(_screen(Vector2(0,-28.)),_screen(Vector2(0,45.)),AVENUE,maxf(1.1,8.*_pixels_per_metre),true)
	_building({"building":Vector2(0,-32),"size":Vector2(19.,7.2)},SITE)
	if _pixels_per_metre>=.12:
		for x in [-51.,-24.,24.,51.]:
			for z in [-32.,-12.,16.,35.]:
				_building({"building":Vector2(x,z),"size":Vector2(8.,5.)},HOUSE)

func _draw_wall(bounds:Rect2) -> void:
	var thickness := clampf(3.7*_pixels_per_metre,1.5,15.)
	for side in GATE_NAMES:
		var gate:Vector2 = _layout.gates[side]
		var horizontal:bool = side in ["north","south"]
		var axis := Vector2.RIGHT if horizontal else Vector2.DOWN
		var a := Vector2(bounds.position.x,gate.y) if horizontal else Vector2(gate.x,bounds.position.y)
		var b := Vector2(bounds.end.x,gate.y) if horizontal else Vector2(gate.x,bounds.end.y)
		var p := _screen(gate)
		var half_gap := maxf(2.2,4.5*_pixels_per_metre)
		draw_line(_screen(a),p-axis*half_gap,WALL,thickness,true)
		draw_line(p+axis*half_gap,_screen(b),WALL,thickness,true)
		var normal := axis.orthogonal()*maxf(2.,thickness*.7)
		for k in [-1.,1.]:
			var post:Vector2 = p+axis*half_gap*k
			draw_line(post-normal,post+normal,WALL,maxf(1.4,thickness*.65),true)

func _building(entry:Dictionary,color:Color) -> void:
	var span:Vector2 = entry.size*_pixels_per_metre
	draw_rect(Rect2(_screen(entry.building)-span*.5,span),color)
	if span.x>11. and span.y>5.:
		var middle := _screen(entry.building)
		draw_line(middle-Vector2(span.x*.30,0),middle+Vector2(span.x*.30,0),color.darkened(.28),1.,true)

func _label(p:Vector2,caption:String,id:String,color:Color=TEXT) -> void:
	if caption.is_empty() or not Rect2(Vector2.ZERO,size).has_point(p):
		return
	var font_size := 12
	var width := _font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var h := _font.get_height(font_size)
	var label_size := Vector2(width+8.,h+3.)
	for offset in [Vector2(7.,-h*.6),Vector2(-label_size.x-7.,-h*.6),
			Vector2(-label_size.x*.5,-h-9.),Vector2(-label_size.x*.5,7.)]:
		var box := Rect2(p+Vector2(offset),label_size)
		if not Rect2(Vector2(4,4),size-Vector2(8,8)).encloses(box):
			continue
		var overlaps := false
		for other in _label_rects:
			if box.grow(1.5).intersects(other):
				overlaps = true
				break
		if overlaps:
			continue
		_label_rects.append(box)
		if not id.is_empty():
			_label_hits.append({"rect":box,"id":id})
		draw_rect(box,Color("#1c302eeb"))
		draw_string(_font,box.position+Vector2(4.,_font.get_ascent(font_size)+1.),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)
		return

func _draw_scale(area:Rect2) -> void:
	var available := minf(75.,size.x*.24)
	var target := available/_pixels_per_metre
	var unit := pow(10.,floorf(log(target)/log(10.)))
	var metres := unit*(5. if target>=5.*unit else (2. if target>=2.*unit else 1.))
	var width := metres*_pixels_per_metre
	var p := area.position+Vector2(7.,21.)
	draw_rect(Rect2(area.position,Vector2(maxf(width+15.,51.),area.size.y)),INK)
	var label := ("%d 公里" % roundi(metres/1000.)) if metres>=1000. else ("%d 米" % roundi(metres))
	draw_string(_font,p+Vector2(0,-5.),label,HORIZONTAL_ALIGNMENT_LEFT,-1,11,TEXT)
	draw_line(p,p+Vector2(width,0),WALL,1.4)
	for x in [0.,width*.5,width]:
		draw_line(p+Vector2(x,-3.),p+Vector2(x,1.),WALL,1.3)

func _draw_compass(area:Rect2) -> void:
	var p := area.position+Vector2(16.,20.)
	draw_string(_font,p+Vector2(-6.,-3.),"北",HORIZONTAL_ALIGNMENT_LEFT,-1,12,WALL)
	draw_colored_polygon(PackedVector2Array([p+Vector2(0.,0.),p+Vector2(-4.,13.),p+Vector2(0.,10.)]),WALL)
	draw_colored_polygon(PackedVector2Array([p+Vector2(0.,0.),p+Vector2(0.,10.),p+Vector2(4.,13.)]),LANE)
