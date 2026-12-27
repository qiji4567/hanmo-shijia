extends SceneTree
## Run with --headless --script tools/herd_census.gd.
## Set HANMO_HERD_CSV to a destination filename for the annual town records.
const Journal = preload("res://atlas/field_journal.gd")
const Pop = preload("res://atlas/herbivore_population.gd")
const Places = preload("res://atlas/settlement_catalog.gd")
const SEED := 190
const YEARS := 10

func census(pop: Dictionary, daily: Array[int]) -> Dictionary:
	var counts := {"live":0,"born":pop.animals.size()-Pop.RULES.deer.founders,
		"被狼捕食":0,"病亡":0,"衰老":0,"缺食衰竭":0,"thin":0,"M":0,"F":0}
	# Reconstruct daily counts from the persistent vital records. Index zero
	# holds the opening balance, followed by each day's net change.
	var delta: Array[int] = []
	delta.resize(Pop.YEAR+1)
	var start: int = pop.day-Pop.YEAR
	for member: Dictionary in pop.animals:
		delta[maxi(0,member.born-start)] += 1
		if member.alive:
			counts.live += 1
			if member.condition<60: counts.thin += 1
			if Pop.stage(pop,member)=="成年": counts[member.sex] += 1
		else:
			delta[maxi(0,member.died-start)] -= 1
			counts[member.cause] += 1
	for i in range(1,delta.size()):
		delta[i] += delta[i-1]
		daily[i-1] += delta[i]
	assert(delta[-1]==counts.live)
	counts.low = delta.slice(1).min()
	counts.high = delta.slice(1).max()
	return counts

func _initialize() -> void:
	var path := OS.get_environment("HANMO_HERD_CSV")
	var csv: FileAccess
	if not path.is_empty():
		csv = FileAccess.open(path,FileAccess.WRITE)
		if csv==null:
			printerr("无法写入 ",path," ",error_string(FileAccess.get_open_error()))
			quit(1)
			return
		csv.store_line("年,已过天数,地点,栖息地,年末存活,累计出生,累计被狼捕食,累计病亡,累计衰老,累计缺食死亡,年末虚弱,累计幼狼离巢,年末狼窝储食(%),年末草叶余量(%),成年雄鹿,成年雌鹿,年内单日最少,年内单日最多")
	var journal := Journal.new()
	for site in Places.CITIES: journal.herd_for(site[0],SEED,0)
	print("种子 %d，%d 地，初始鹿 %d 只，每年 %d 天，离线推演" % [
		SEED,Places.CITIES.size(),Places.CITIES.size()*Pop.RULES.deer.founders,Pop.YEAR])
	for year in range(1,YEARS+1):
		var day := year*Pop.YEAR
		journal.advance_herds(day)
		var totals := {"live":0,"born":0,"被狼捕食":0,"病亡":0,"衰老":0,"缺食衰竭":0}
		var daily: Array[int] = []
		daily.resize(Pop.YEAR)
		var local_low := 99999
		var local_high := 0
		var extinct := 0
		for town: String in journal.deer_populations:
			var pop: Dictionary = journal.deer_populations[town]
			var state: Dictionary = pop.range_state
			var row := census(pop,daily)
			for key in totals: totals[key] += row[key]
			if row.live==0: extinct += 1
			local_low = mini(local_low,row.low)
			local_high = maxi(local_high,row.high)
			if csv:
				csv.store_csv_line(PackedStringArray([year,day,town,state.habitat,row.live,row.born,
					row["被狼捕食"],row["病亡"],row["衰老"],row["缺食衰竭"],row.thin,state.dispersed,
					state.reserves,state.food,row.M,row.F,row.low,row.high]))
		var snapshot := journal.snapshot()
		var bytes := var_to_bytes(snapshot)
		journal = Journal.new()
		if not journal.restore(bytes_to_var(bytes),day*24) or journal.snapshot()!=snapshot:
			printerr("第 %d 年手记还原不一致" % year)
			quit(1)
			return
		print("第 %d 年　年末存活 %d，累计出生 %d、狼捕 %d、病亡 %d、老死 %d、缺食死亡 %d，灭绝 %d 地，单日单地 %d–%d，全境 %d–%d，手记 %d 字节，还原一致" % [
			year,totals.live,totals.born,totals["被狼捕食"],totals["病亡"],totals["衰老"],totals["缺食衰竭"],
			extinct,local_low,local_high,daily.min(),daily.max(),bytes.size()])
	if csv: csv.close()
	quit()
