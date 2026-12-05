extends SceneTree

const Atlas = preload("res://atlas/atlas.tscn")
const Archive = preload("res://atlas/atlas_save.gd")
const Journal = preload("res://atlas/field_journal.gd")
const Other = preload("res://atlas/other_life_stories.gd")
const Deer = preload("res://atlas/local_deer_stories.gd")
const Market = preload("res://atlas/market_stories.gd")
const Places = preload("res://atlas/settlement_catalog.gd")

func _initialize() -> void: call_deferred("run")

func button(panel: Node, words: String) -> Button:
	for item in panel.find_children("*","Button",true,false):
		if item.is_visible_in_tree() and item.text == words: return item
	return null

func inspect_seller(atlas) -> Dictionary:
	var subject: Dictionary = atlas.district.observed_people().filter(func(p): return p.species=="摊主")[0]
	atlas.district.inspect_observation(subject)
	return subject

func run() -> void:
	var titles := {}
	var names := {}
	var replies := {}
	for site: Array in Places.CITIES:
		if site[0] == "柳溪村": continue
		var tale: Array = Market.TALES[site[0]]
		var voice: Array = Market.VOICES[site[0]]
		assert(tale.size()==10 and voice.size()==5 and Deer.TALES[site[0]][2].size()==5)
		assert(not titles.has(tale[0]) and not names.has(voice[0]) and not replies.has(voice[4]))
		titles[tale[0]] = true
		names[voice[0]] = true
		replies[voice[4]] = true
	assert(titles.size()==29)
	var atlas = Atlas.instantiate()
	root.add_child(atlas)
	atlas.automatic = false
	atlas.visit(0)
	atlas.district.select_view(1)
	atlas._process(.1)
	assert(atlas.district.market_speech.visible and Market.VOICES["洛阳"][1] in atlas.district.market_speech.text)
	var subject: Dictionary = inspect_seller(atlas)
	var note: Dictionary = atlas.journal.notes[subject.id]
	assert(note.title==Market.TALES["洛阳"][0] and note.name==Market.VOICES["洛阳"][0] and note.labels.size()==5)
	button(atlas.journal_panel,"约好明日开市再来").pressed.emit()
	assert(note.market_visit.due==1 and note.market_visit.reply.is_empty())
	assert(button(atlas.journal_panel,"听上回的后话")==null)
	atlas.close_journal()
	atlas.return_to_map()
	var path := "user://market_return_%d.save" % OS.get_process_id()
	var archive := Archive.new(path)
	assert(archive.save_atlas(atlas))
	atlas.regenerate()
	assert(archive.load_atlas(atlas))
	atlas.advance_time(24.)
	atlas.visit(1)
	var second: Dictionary = inspect_seller(atlas)
	assert(second.id != subject.id and not atlas.journal.notes[second.id].has("market_visit"))
	atlas.close_journal()
	atlas.return_to_map()
	atlas.visit(0)
	inspect_seller(atlas)
	button(atlas.journal_panel,"听上回的后话").pressed.emit()
	var result: Dictionary = atlas.journal.notes[subject.id].market_visit
	assert(result.reply==Market.VOICES["洛阳"][4] and result.hour==34)
	atlas.close_journal()
	atlas.return_to_map()
	assert(archive.save_atlas(atlas) and archive.load_atlas(atlas))
	assert(atlas.journal.notes[subject.id].market_visit==result)
	atlas.visit(atlas.scenario.cities.find(atlas.roads.sites["河津镇"]))
	atlas.district.select_view(1)
	atlas._process(.1)
	atlas.district.flask_button.pressed.emit()
	assert("细碎的豆子" in atlas.district.market_speech.text)
	inspect_seller(atlas)
	button(atlas.journal_panel,"约好明日开市再来").pressed.emit()
	atlas.close_journal()
	atlas.return_to_map()
	atlas.advance_time(24.)
	atlas.visit(atlas.scenario.cities.find(atlas.roads.sites["河津镇"]))
	atlas.district.select_view(1)
	atlas._process(.1)
	inspect_seller(atlas)
	button(atlas.journal_panel,"听上回的后话").pressed.emit()
	atlas.close_journal()
	atlas._process(.1)
	atlas.district.flask_button.pressed.emit()
	assert("低低的陶壁声" in atlas.district.market_speech.text)
	# Reopening an old occupation page after the update preserves the player's transcription.
	var book := Journal.new()
	var previous := subject.duplicate()
	previous.erase("market_town")
	var card := book.encounter(previous,10)
	book.examine(previous.id,2,card)
	book.examine(previous.id,3,card)
	book.record_choice(previous.id,1)
	book.encounter(subject,34)
	var upgraded: Dictionary = book.notes[subject.id]
	assert(card.lenses[2].text in upgraded.old_page and card.readings[1].label in upgraded.old_page)
	assert(upgraded.seen.is_empty() and upgraded.choice == -1 and upgraded.title==note.title)
	assert(Journal.new().restore(book.snapshot()))
	atlas.free()
	for suffix in ["",".bak"]: DirAccess.remove_absolute(path+suffix)
	print("PASS distinct local tales, live market speech, return appointment, reload and old notebook margins")
	quit()
