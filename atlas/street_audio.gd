extends Node3D

const Synthesis = preload("res://atlas/weather_synthesis.gd")
const WeatherFx = preload("res://atlas/ground_weather.gd")

var foot := AudioStreamPlayer.new()
var cloth := AudioStreamPlayer.new()
var hoof := AudioStreamPlayer.new()
var market := AudioStreamPlayer.new()
var night := AudioStreamPlayer.new()
var step_clock := 0.

func _ready() -> void:
	for channel in [foot, cloth, hoof, market, night]:
		channel.volume_db = -80.
		add_child(channel)

func _exit_tree() -> void:
	silence()

func silence() -> void:
	for channel in [foot, cloth, hoof, market, night]:
		if channel != null:
			channel.stop()
			channel.volume_db = -80.

func present(dt:float, walking:bool, running:bool, riding:bool, market_near:bool, night_time:bool, close:float) -> void:
	if not WeatherFx.sound_enabled or not is_visible_in_tree() or close < .04:
		silence()
		return
	step_clock += dt
	var gait := .42 if riding else (.28 if running else .46)
	var pulse := .55 + .45 * absf(sin(step_clock * TAU / gait))
	mix(foot, "footstep", (.22 if walking and not riding else 0.) * close * pulse, dt, 1.12 if running else 1.)
	mix(cloth, "cloth", (.10 if walking or riding else .03) * close, dt)
	mix(hoof, "hoof", (.34 if riding else 0.) * close * pulse, dt, 1.04)
	mix(market, "market", (.16 if market_near and not night_time else .04 if market_near else 0.) * close, dt)
	mix(night, "night", (.18 if night_time else 0.) * close, dt)

func mix(channel:AudioStreamPlayer, label:String, gain:float, dt:float, pitch:=1.) -> void:
	if channel.stream == null and gain > .002:
		channel.stream = Synthesis.stream(label)
	if channel.stream == null: return
	if not channel.playing:
		if gain <= .002: return
		channel.play()
	channel.pitch_scale = pitch
	var level := lerpf(db_to_linear(channel.volume_db), gain, 1. - exp(-dt * 3.1))
	channel.volume_db = linear_to_db(maxf(.0001, level))
	if gain <= .002 and level <= .001:
		channel.stop()
