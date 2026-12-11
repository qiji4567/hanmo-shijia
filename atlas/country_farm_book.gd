extends VBoxContainer

signal work_requested(cell: Vector2i, index: int)
const Crop = preload("res://atlas/field_crop.gd")
const Geography = preload("res://atlas/map_geography.gd")
var picker := OptionButton.new()
var account := Label.new()
var work := Button.new()
var cart := Button.new()
var current: Dictionary = {}
var country

func build(scene) -> void:
	country = scene
	var row := HBoxContainer.new()
	add_child(row)
	row.add_child(picker)
	row.add_child(work)
	cart.text = "看送粮驴车"
	row.add_child(cart)
	cart.pressed.connect(locate_cart)
	var close := Button.new()
	close.text = "合上田簿"
	row.add_child(close)
	close.pressed.connect(hide)
	add_child(account)
	picker.item_selected.connect(select_plot)
	work.pressed.connect(func():
		if not current.is_empty(): work_requested.emit(current.cell,picker.selected))
	hide()

func open(site: Dictionary) -> void:
	if site.is_empty(): return
	current = site
	picker.clear()
	for i in site.book.plot_count(site.place):
		var f: Dictionary = site.book.plot_view(site.place,i)
		picker.add_item("%s · %s" % [f.plot_name,f.worker_name])
	show()
	select_plot(0)

func select_plot(index: int) -> void:
	if current.is_empty(): return
	picker.select(index)
	var key: Vector2i = current.cell-country.land.grid_offset
	if country.tiles.has(key):
		var parcel: Dictionary = country.tiles[key][0].parcels[index]
		country.look_at_site(Vector2(key)*country.CELL+Vector2(parcel.center),30.,-.7,.34)
	refresh()

func locate_cart() -> void:
	if current.is_empty() or country.transport.rural_haul==null: return
	for wagon: Dictionary in country.transport.rural_haul.party_points(current.point,24.,country.world_hour):
		if wagon.cell!=current.cell: continue
		country.look_at_site(country.land.from_map(wagon.point),8.,-.8,.2)
		country.view_radius = 8.
		country.move_camera()
		return

func refresh() -> void:
	if not visible or current.is_empty(): return
	var index := picker.selected
	var place: String = current.place
	var book = current.book
	var f: Dictionary = book.plot_view(place,index)
	var hour := Geography.local_hour(country.world_hour,Geography.longitude(current.point.x))
	var day := floori(country.world_hour/24.)
	var w: Dictionary = country.weather
	var season: int = country.last_season
	var action: String = book.task(place,season,day,country.season_day,w,index)
	var assigned: int = book.worker_plot(place,f.worker_id,country.world_hour)
	var phase: String = book.shift(place,hour,season,w,assigned)
	work.disabled = phase!="field" or assigned!=index or action.is_empty()
	work.text = "候农时" if work.disabled else action
	var members := PackedStringArray()
	for m: Dictionary in f.members: members.append("%s（%d岁）" % [m.name,m.age])
	var duty: String = Crop.shift_note(phase,action if not action.is_empty() else Crop.work(f))
	if phase=="field" and assigned>=0 and assigned!=index:
		duty = "正在料理"+str(book.plot_view(place,assigned).plot_name)
	account.text = "%s　%d 户 · %d 畦　当地 %02d 时\n%s　%s\n%s · %s，%s。%s\n种谷 %d 份　待收 %d 份　家仓 %d 份　公仓 %d 份　累计实收 %d 份" % [
		current.title,f.house_count,f.plots,floori(hour),f.household_name,"、".join(members),
		f.worker_name,duty,Crop.describe(Crop.state(f)),f.last_work,
		f.seed,f.ripe,f.house_grain,f.public_grain,f.harvested]
	if f.last_sow>=0: account.text += "　积温 %.0f / %.0f 度日" % [f.heat,f.ripe_heat]
	var traffic := ""
	if country.transport.rural_haul!=null: traffic = country.transport.rural_haul.status(current.cell)
	cart.visible = not traffic.is_empty()
	if cart.visible: account.text += "\n"+traffic
