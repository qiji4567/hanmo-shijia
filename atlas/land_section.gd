extends Control

# A geological cross-section. All stages share one sea level and one bedrock
# profile, so the player can follow the same ridge and the sediment it sheds.
const STAGES := ["浅海", "地壳抬升", "山体风化", "河口堆积", "草木成土"]
const NOTES := [
	"海面下也有地壳。剖面左侧是一道海底岩脊，右侧是较深的海床。",
	"漫长的地质年代里，构造运动使岩层隆起。岩脊高过海面，露出的部分成为陆地。",
	"水沿裂隙渗入，温度变化与流水使岩石破碎。雨水沿坡汇集，把岩屑和沙粒带向低处。",
	"河水进入浅海后散开、减速，一部分泥沙留下。反复堆积的沙层逐渐露出水面，岸线向外推进。",
	"稳固的地面长出草木。根系固住沙土，残枝落叶分解，矿物颗粒与有机质一起形成表土。"
]
var stage := 0
var caption := Label.new()

func _ready() -> void:
	custom_minimum_size = Vector2(0, 224)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)
	caption.position = Vector2(14, 8)
	caption.modulate = Color("#f3eedc")
	set_stage(stage)

func set_stage(value: int) -> void:
	stage = clampi(value, 0, STAGES.size() - 1)
	caption.text = STAGES[stage]
	queue_redraw()

func rock_surface(x: float) -> float:
	var ridge := exp(-pow((x - .25) / .35, 2))
	var fold := .023 * sin(x * TAU * 3.0) * ridge
	var uplift := .54 if stage >= 1 else 0.0
	var wear := .10 if stage >= 2 else 0.0
	return .77 - (.16 + uplift - wear) * ridge + fold

func sediment_surface(x: float) -> float:
	var rock := rock_surface(x)
	if stage < 3: return rock
	# Sediment fills the shallows up to a gently sloping delta surface.
	var delta := .40 + .12 * (x - .46)
	var shoal := smoothstep(.34, .53, x) * (1.0 - smoothstep(.63, .88, x))
	return lerpf(rock, minf(rock, delta), shoal)

func _draw() -> void:
	var waterline := .49
	draw_rect(Rect2(Vector2.ZERO, size), Color("#344e55"))
	draw_rect(Rect2(0, waterline * size.y, size.x, size.y * (1. - waterline)), Color("#507d86"))
	var ridge := PackedVector2Array()
	var bank := PackedVector2Array()
	for i in 97:
		var x := i / 96.
		ridge.append(Vector2(x, rock_surface(x)) * size)
		bank.append(Vector2(x, sediment_surface(x)) * size)
	var bottom := PackedVector2Array([Vector2(size.x, size.y), Vector2(0, size.y)])
	var deposit := bank.duplicate()
	deposit.append_array(bottom)
	draw_colored_polygon(deposit, Color("#c6a778"))
	var bed := ridge.duplicate()
	bed.append_array(bottom)
	draw_colored_polygon(bed, Color("#8e7965"))
	for depth in [.10, .21]:
		var seam := PackedVector2Array()
		for p in ridge:
			seam.append(Vector2(p.x, minf(size.y - 1., p.y + depth * size.y)))
		draw_polyline(seam, Color("#aa9983"), 2., true)
	draw_polyline(bank, Color("#dec59b"), 2., true)
	var font := get_theme_default_font()
	draw_string(font, size * Vector2(.24,.84), "基岩", HORIZONTAL_ALIGNMENT_LEFT, -1., 15, Color("#f2e5cc"))
	if stage >= 3:
		draw_string(font, size * Vector2(.59,.60), "沉积层", HORIZONTAL_ALIGNMENT_LEFT, -1., 15, Color("#463c2d"))
	if stage == 4:
		for i in range(1, bank.size()):
			if bank[i - 1].y < size.y * (waterline - .025) and bank[i].y < size.y * (waterline - .025):
				draw_line(bank[i - 1], bank[i], Color("#86a066"), 4., true)
	draw_string(font, Vector2(size.x - 69., waterline * size.y - 5.), "海面", HORIZONTAL_ALIGNMENT_RIGHT, 56., 14, Color("#c8e9e8"))
