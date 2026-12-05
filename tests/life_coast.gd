extends SceneTree

const Coast = preload("res://life/coast.gd")
const Catalog = preload("res://life/coast_catalog.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var catchable := {}
	var observation_only := {}
	var coast := Coast.new()
	for boat_id in Catalog.BOATS:
		var boat: Dictionary = Catalog.BOATS[boat_id]
		for ground_id in Catalog.GROUNDS:
			coast.setup(190, false)
			assert(coast.act("fisher", "boat_" + boat_id))
			var departure := "ground_" + str(ground_id)
			var before: Dictionary = coast.state.duplicate(true)
			assert(not coast.act("", departure))
			if ground_id not in boat.grounds:
				assert(not coast.actions("fisher").has(departure))
				assert(not coast.act("fisher", departure) and coast.state == before)
				continue
			assert(coast.act("fisher", departure))
			var residents := Catalog.species_at(ground_id)
			var has_catch := false
			for species_id in residents:
				var species: Dictionary = Catalog.SPECIES[species_id]
				assert(ground_id in species.grounds)
				if boat.gear in species.gears:
					catchable[species_id] = true
					has_catch = true
				elif species.gears.is_empty():
					assert(species.value == 0)
					observation_only[species_id] = true
			assert(has_catch)
			assert(coast.act("fisher", "observe"))
			assert(coast.state.hold.is_empty() and not coast.state.seen.is_empty())
			for species_id in coast.state.seen:
				assert(species_id in residents)
			# A separate trip gives each combination its full fishing time.
			coast.setup(190, false)
			coast.act("fisher", "boat_" + boat_id)
			coast.act("fisher", departure)
			var baskets := 0
			var landing_value := 0
			while coast.actions("fisher").has("fish"):
				assert(coast.act("fisher", "fish"))
				var previous := baskets
				baskets = 0
				landing_value = 0
				for species_id in coast.state.hold:
					var species: Dictionary = Catalog.SPECIES[species_id]
					assert(species_id in residents and boat.gear in species.gears)
					var count: int = coast.state.hold[species_id]
					baskets += count
					landing_value += count * int(species.value)
				assert(baskets > previous and baskets <= int(boat.capacity))
			if boat_id == "seineboat":
				assert(baskets == 5)
			assert(baskets > 0 and coast.act("fisher", "return"))
			var coin_before: int = coast.state.coin
			assert(coast.act("fisher", "sell"))
			assert(coast.state.coin == coin_before + landing_value)
			assert(coast.state.hold.is_empty() and not coast.act("fisher", "sell"))
	assert(not observation_only.is_empty())
	assert(catchable.size() + observation_only.size() == Catalog.SPECIES.size())
	# Read a sighting at sea, then spend the remaining tide gathering food.
	coast.setup(190, false)
	coast.act("fisher", "boat_raft")
	coast.act("fisher", "ground_flat")
	coast.act("fisher", "observe")
	var after_watch := coast.state.duplicate(true)
	assert(coast.act("fisher", "log"))
	for id in coast.state.seen:
		assert(str(Catalog.SPECIES[id].sign) in coast.describe("fisher"))
	assert(coast.act("fisher", "log_offshore"))
	assert(coast.act("fisher", "close_log") and coast.state == after_watch)
	coast.act("fisher", "fish")
	assert(not coast.act("fisher", "observe"))
	coast.act("fisher", "return")
	assert(coast.act("fisher", "keep") and coast.state.food == 2 and coast.state.coin == 0)
	# First-sale bonuses expire after the third day, including for new species.
	coast.setup(190, true)
	var paid_species := {}
	for day in range(1, 6):
		var boat_id := "netboat" if day > 3 else "raft"
		var ground_id := "bay" if day > 3 else "flat"
		coast.act("fisher", "boat_" + boat_id)
		coast.act("fisher", "ground_" + ground_id)
		while coast.actions("fisher").has("fish"):
			coast.act("fisher", "fish")
		var expected_coin: int = coast.state.coin
		for id in coast.state.hold:
			expected_coin += int(Catalog.SPECIES[id].value) * int(coast.state.hold[id])
			if day <= 3 and not paid_species.has(id):
				expected_coin += 1
				paid_species[id] = true
		coast.act("fisher", "return")
		assert(coast.act("fisher", "sell") and coast.state.coin == expected_coin)
	assert(coast.state.bonus_paid == paid_species)
	coast.setup(190, true)
	for turn in 30:
		assert(coast.act("", "advance"))
	assert(coast.state.day > 1 and not coast.state.seen.is_empty())
	print("PASS coastal boat ranges, fishing gear, habitat sightings, landing accounts and observer voyages")
	quit()
