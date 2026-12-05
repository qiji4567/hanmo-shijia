extends SceneTree

const Farms = preload("res://atlas/regional_farms.gd")
const Catalog = preload("res://atlas/settlement_catalog.gd")
const Weather := {"temp":24.,"wetness":.58,"precip":0.,"kind":0}

class Clear:
	func sample_at(_x: float,_z: float) -> Dictionary: return Weather
	func active() -> Array: return []

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var farms := Farms.new()
	var again := Farms.new()
	var stations := {}
	for city: Array in Catalog.CITIES:
		stations[city[0]] = {"position":Vector2.ZERO,"altitude":50.,"waterside":true}
	for model in [farms,again]:
		model.setup(Catalog.CITIES,stations,"柳溪村",190)
	var plots := 0
	var houses := 0
	var residents := 0
	var ids := {}
	for place: String in farms.fields:
		var house_count := farms.house_count(place)
		var plot_count := farms.plot_count(place)
		assert(plot_count >= house_count*2)
		houses += house_count
		plots += plot_count
		for i in house_count:
			var info := farms.house_info(place,i)
			assert(info == again.house_info(place,i))
			for member: Dictionary in info.members:
				assert(not ids.has(member.id))
				ids[member.id] = true
				residents += 1
				var morning := farms.worker_plot(place,member.id,9)
				if member.role == "农人":
					var field := farms.plot_view(place,morning)
					assert(morning in info.plot_indices and field.worker_id==member.id and field.household_index==i)
				else: assert(morning == -1)
	assert(farms.house_count("柳溪村")==0 and farms.house_count("洛阳")>farms.house_count("竹里村"))
	var climate := Clear.new()
	for h in range(24):
		farms.advance_hour(h,0,0,0,climate,climate)
	for place: String in farms.fields:
		for i in farms.plot_count(place):
			var planted := farms.plot_view(place,i)
			assert(planted.stage == "sown" and planted.seed == 6 and planted.worker_name in planted.last_work)
			assert(planted.house_consumed==3 and planted.house_shortage==0)
	# A named worker reaps their own strip. Seed, public dues and family income sum to the ears removed.
	var town := "洛阳"
	var plot: Dictionary = farms.fields[town]
	plot.stage = "ripe"
	plot.ripe = 120
	var seed0: int = plot.seed
	var home0: int = farms.house_info(town,0).grain
	var public0: int = farms.public_grain(town)
	assert(farms.work_shift(town,9.,1,2,0,Weather,0) == "收割入仓")
	assert(plot.seed-seed0 + farms.house_info(town,0).grain-home0 + farms.public_grain(town)-public0 == 120)
	assert(farms.house_info(town,0).crop_income==92 and farms.ledgers[town].crop_dues==22)
	var destination := "许县"
	var destination0 := farms.public_grain(destination)
	var withdrawn := farms.withdraw_grain(town,999999)
	assert(withdrawn==public0+22 and farms.public_grain(town)==0)
	farms.deposit_grain(destination,withdrawn)
	assert(farms.public_grain(destination)==destination0+withdrawn and farms.house_info(town,0).grain==home0+92)
	for h in range(24,24*9):
		farms.advance_hour(h,floori(h/24.),0,floori(h/24.),climate,climate)
	var save := farms.snapshot()
	assert(again.restore(save,9))
	assert(again.snapshot()==save)
	for model in [farms,again]:
		for h in range(24*9,24*14):
			model.advance_hour(h,floori(h/24.),0,floori(h/24.),climate,climate)
		# Retried hourly event cannot spend grain twice.
		var last := model.snapshot() as Dictionary
		model.advance_hour(24*14-1,13,0,13,climate,climate)
		assert(last==model.snapshot())
	assert(farms.snapshot()==again.snapshot())
	var bad := save.duplicate(true)
	bad.towns[town].pantries[0].grain += 1
	assert(not again.restore(bad,9) and farms.snapshot()==again.snapshot())
	# One old field and its common stock transfer once, even into an already-running model.
	var old := farms.fields.duplicate(true)
	assert(again.restore(old,14))
	assert(again.public_grain(town)==old[town].store)
	assert(again.plot_view(town,0).seed==old[town].seed and again.plot_view(town,1).seed==0)
	assert(again.house_info(town,0).grain==0 and again.ledgers[town].last_hour==-1)
	assert(farms.restore(again.snapshot(),14))
	# A discovered hamlet uses exactly its built courtyards and field strips.
	var hamlet := Farms.new()
	hamlet.setup([Catalog.CITIES[0]],stations,"",191,[1,3,2])
	assert(hamlet.house_count(town)==3 and hamlet.plot_count(town)==6)
	var person: Dictionary = hamlet.house_info(town,1).members[0]
	assert(hamlet.worker_plot(town,person.id,10)!=hamlet.worker_plot(town,person.id,15))
	print("PASS ",houses," registered farming homes, ",residents," named residents, ",plots,
		" plots, bounded family rations, harvest shares, freight debits, legacy balances and replay")
	quit()
