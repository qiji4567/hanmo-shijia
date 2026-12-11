extends RefCounted
## A town's immutable register links each farm plot to its household and cultivator.
## Mutable stocks and receipts live in the agricultural ledger.
const SURNAMES := "赵陈孙李周吴郑王冯褚卫蒋沈韩杨朱秦许何吕施张孔曹严华陶姜谢邹柏窦苏潘葛范韦马"
const GIVEN := ["禾","绥","昭","安","宁","石","耘","青","兰","衡","良","平","茂","荻","节","容","修","义","蓉","川","秋","常","绣","朴","贞","仲","松","芸","恭","荇","俭","元"]

static func _draw(values: Array, rng: RandomNumberGenerator) -> Variant:
	return values.pop_at(rng.randi_range(0,values.size()-1))

static func register(place: String, rank: int, seed_number: int, plot_counts: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%s/%d/田户" % [place,seed_number]).hash()
	var family_names := []
	for character in SURNAMES: family_names.append(character)
	var homes := []
	var owners := []
	var cultivators := []
	var assignments := {}
	var count := plot_counts.size() if not plot_counts.is_empty() else 3+rank
	for i in count:
		if family_names.is_empty():
			for character in SURNAMES: family_names.append(character)
		var surname: String = _draw(family_names,rng)
		var given := GIVEN.duplicate()
		var people := []
		var indices := []
		var home_id := "%s/户%d" % [place,i+1]
		for j in 3:
			var dependent := "孩童" if rng.randi_range(0,1)==0 else "长者"
			var role := "农人" if j<2 else dependent
			var age := rng.randi_range(21,49) if j<2 else (rng.randi_range(4,13) if role=="孩童" else rng.randi_range(58,75))
			var id := "%s/人%d" % [home_id,j+1]
			people.append({"id":id,"name":surname+str(_draw(given,rng)),"role":role,"age":age})
			assignments[id] = []
		var plots := int(plot_counts[i]) if not plot_counts.is_empty() else (2 if i==0 else rng.randi_range(2,3))
		for j in plots:
			var plot := owners.size()
			var worker: Dictionary = people[j%2]
			indices.append(plot)
			owners.append(i)
			cultivators.append(worker)
			assignments[worker.id].append(plot)
		homes.append({"name":surname+"家","id":home_id,"members":people,"plot_indices":indices,
			"opening_grain":rng.randi_range(77,95),"opening_public":rng.randi_range(12,25)})
	return {"homes":homes,"owners":owners,"workers":cultivators,"assignments":assignments}
