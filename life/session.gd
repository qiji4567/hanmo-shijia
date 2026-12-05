extends RefCounted
## One playable local scenario. Opening the roster or switching perspective costs no time.

const MODELS = {
	"river": preload("res://life/river.gd"),
	"estate": preload("res://life/estate.gd"),
	"road": preload("res://life/road_news.gd"),
	"coast": preload("res://life/coast.gd"),
}
const TITLES = {"river": "水边人家", "estate": "一家人的两本账", "road": "路上的消息", "coast": "海边渔家"}
const LOCATIONS = {"river": "河湾旧埠", "estate": "桑田乡", "road": "柳溪村 · 洛阳", "coast": "会稽海边"}

var kind := ""
var world_seed := 190
var scripted := true
var actor := ""
var model
var visited := {}

func begin(selected: String, seed_value: int, with_story: bool) -> void:
	visited.clear()
	kind = selected
	world_seed = seed_value
	scripted = with_story
	model = MODELS[kind].new()
	model.setup(world_seed, scripted)
	actor = ""

func take_role(id: String) -> bool:
	if model == null or (id != "" and not model.actors().has(id)):
		return false
	actor = id
	return true

func visit_story(destination: String) -> bool:
	if model == null or not MODELS.has(destination): return false
	if kind == destination: return true
	visited[kind] = {"actor": actor, "state": model.state}
	kind = destination
	model = MODELS[kind].new()
	model.setup(world_seed, scripted)
	actor = ""
	if visited.has(kind):
		var previous: Dictionary = visited[kind]
		model.state = previous.state
		actor = previous.actor
		visited.erase(kind)
	return true

func snapshot() -> Dictionary:
	return {"version": 2, "kind": kind, "seed": world_seed, "scripted": scripted,
		"actor": actor, "state": model.state.duplicate(true), "visited": visited.duplicate(true)}

func _restore_local(id: String, record: Dictionary, seed_value: int, with_story: bool):
	if not record.get("state") is Dictionary or not record.get("actor") is String:
		return null
	var restored = MODELS[id].new()
	restored.setup(seed_value, with_story)
	if not record.state.has_all(restored.state.keys()):
		return null
	restored.state = record.state.duplicate(true)
	if record.actor != "" and not restored.actors().has(record.actor):
		return null
	return restored

func restore(data: Dictionary) -> bool:
	if data.get("version") not in [1, 2] or not MODELS.has(data.get("kind")):
		return false
	if not data.get("seed") is int or not data.get("scripted") is bool:
		return false
	var locals: Variant = {} if data.version == 1 else data.get("visited")
	if not locals is Dictionary or locals.has(data.kind):
		return false
	var next = _restore_local(data.kind, data, data.seed, data.scripted)
	if next == null: return false
	var restored_places := {}
	for id in locals:
		if not MODELS.has(id) or not locals[id] is Dictionary: return false
		var local = _restore_local(id, locals[id], data.seed, data.scripted)
		if local == null: return false
		restored_places[id] = {"actor": locals[id].actor, "state": local.state}
	kind = data.kind
	world_seed = data.seed
	scripted = data.scripted
	actor = data.actor
	model = next
	visited = restored_places
	return true
