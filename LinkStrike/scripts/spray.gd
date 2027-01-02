class_name Spray
extends Node2D
## A wall nozzle that sprays poison for a few seconds, warns, rests, and repeats.
## Timing comes from the map clock, so every phone on a hotspot sees the same thing.

const REST := 3.5
const WARN := 0.8
const ON := 3.0

var dir := 1.0              # 1 sprays down, -1 sprays up
var length := 500.0
var _hurt := 0.0


const NOZZLE := 92.0		 # height of the nozzle art; poison leaves from its tip
var _art: Texture2D


func _ready() -> void:
	z_index = 2
	_art = MapProp.load_tex("spray")


func _state() -> int:       # 0 resting, 1 warning, 2 spraying
	var t := fmod(float(Time.get_ticks_msec() - Shutter.epoch_ms) / 1000.0 + (0.0 if dir > 0.0 else 3.6), REST + WARN + ON)
	return 0 if t < REST else (1 if t < REST + WARN else 2)


func _width_at(k: float) -> float:
	return lerpf(30.0, 110.0 if dir > 0.0 else 210.0, k)


func _physics_process(delta: float) -> void:
	queue_redraw()
	_hurt -= delta
	if _state() != 2 or _hurt > 0.0 or NetGame.is_client():
		return
	_hurt = 0.3
	for f in get_tree().get_nodes_in_group("fighters"):
		var rel: Vector2 = f.global_position - global_position
		var k := rel.y * dir / length
		if f.alive and k > -0.05 and k < 1.0 and absf(rel.x) < _width_at(k):
			f.take_damage(5.0, global_position, Vector2(0, dir), null)


func _draw() -> void:
	var s := _state()
	if _art != null:					 # hangs from the ceiling; flipped to stand on the floor
		var w := NOZZLE * _art.get_width() / _art.get_height()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, dir))
		draw_texture_rect(_art, Rect2(-w * 0.5, 0.0, w, NOZZLE), false)
		draw_set_transform(Vector2.ZERO)
	if s > 0:
		draw_circle(Vector2(0, NOZZLE * dir), 6.0, Color("#8fe03a"))
	if s == 0:
		return
	var time := Time.get_ticks_msec() / 1000.0
	var reach := 0.18 if s == 1 else 1.0
	for i in (8 if s == 1 else 42):
		var k := fposmod(i * 0.137 + time * 1.4, 1.0) * reach
		var x := sin(i * 12.9) * _width_at(k)
		var at := Vector2(x, k * length * dir + NOZZLE * dir)
		draw_line(at, at + Vector2(x * 0.06, 16.0 * dir), Color(0.55, 0.92, 0.25, 0.75 * (1.0 - k * 0.5)), 4.0)
