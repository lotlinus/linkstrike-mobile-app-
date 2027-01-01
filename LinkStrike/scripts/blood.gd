class_name Blood
extends Node2D
## Blood made of ready-drawn sprites (art/fx/blood.png, 4x4 cells: floor, wall, drop, pool).
## A splat is placed once and never redrawn; a fixed pool of sprites is reused, oldest first.

const SHEET := preload("res://art/fx/blood.png")
const CELL := 64.0
const FRESH := Color("#a80f18")
const DARK := Color("#560509")
const GRAVITY := 1500.0
const MAX_DROPS := 90
const MAX_DECALS := 80
const SPLATS_PER_FRAME := 3
const VIEW := 1100.0            # ignore hits far outside the camera

var _drops: Array = []          # [pos, vel, size, age, colour]
var _decals: Array[Sprite2D] = []
var _next := 0
var _budget := SPLATS_PER_FRAME
var _floor: Node2D


func _ready() -> void:
	_floor = Node2D.new()
	add_child(_floor)


static func _fx(parent: Node) -> Blood:
	var n := parent.get_node_or_null("BloodFX") as Blood
	if n == null:
		n = Blood.new()
		n.name = "BloodFX"
		n.z_index = -5
		parent.add_child(n)
	return n


func _seen(pos: Vector2) -> bool:
	var cam := get_viewport().get_camera_2d()
	return cam == null or cam.get_screen_center_position().distance_to(pos) < VIEW


static func hit(parent: Node, pos: Vector2, dir: Vector2, amount: float) -> void:
	if not SaveData.blood or parent == null:
		return
	var fx := _fx(parent)
	if fx._seen(pos):
		fx._spray(pos, dir, clampi(int(amount * 0.2 * SaveData.fx()) + 2, 2, 9), 0.45, 150.0, 520.0)


static func burst(parent: Node, pos: Vector2, dir: Vector2) -> void:
	if not SaveData.blood or parent == null:
		return
	var fx := _fx(parent)
	if fx._seen(pos):
		fx._spray(pos, Vector2.UP, int(12.0 * SaveData.fx()) + 4, 1.6, 120.0, 440.0)
		fx._spray(pos, dir, int(8.0 * SaveData.fx()) + 2, 0.5, 220.0, 580.0)


## A pool that spreads on the floor under a body.
static func pool(parent: Node, pos: Vector2) -> void:
	if not SaveData.blood or parent == null:
		return
	var fx := _fx(parent)
	var res := fx.get_world_2d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters2D.create(pos, pos + Vector2(0, 70), 1))
	if res.is_empty():
		return
	var normal: Vector2 = res["normal"]
	var s := fx._splat(res["position"], normal.angle() + PI * 0.5, 3, 60.0, DARK.lerp(FRESH, 0.35))
	var full := s.scale
	s.scale = full * 0.2
	s.create_tween().tween_property(s, "scale", full, 2.5)


func _splat(pos: Vector2, angle: float, row: int, width: float, col: Color) -> Sprite2D:
	var s: Sprite2D
	if _decals.size() < maxi(int(MAX_DECALS * SaveData.fx()), 24):
		s = Sprite2D.new()
		s.texture = SHEET
		s.region_enabled = true
		_floor.add_child(s)
		_decals.append(s)
	else:
		_next = (_next + 1) % _decals.size()
		s = _decals[_next]
		_floor.move_child(s, -1)
	s.region_rect = Rect2(randi() % 4 * CELL, row * CELL, CELL, CELL)
	s.position = pos
	s.rotation = angle
	s.scale = Vector2.ONE * (width / CELL)
	s.flip_h = randf() < 0.5
	s.modulate = Color(col, 0.92)
	return s


func _spray(pos: Vector2, dir: Vector2, count: int, spread: float, vmin: float, vmax: float) -> void:
	var base := dir.angle() if dir.length() > 0.01 else -PI * 0.5
	for i in count:
		if _drops.size() >= MAX_DROPS:
			_drops.pop_front()
		var v := Vector2.from_angle(base + randf_range(-spread, spread)) * randf_range(vmin, vmax)
		_drops.append([pos, v, 2.5 + 5.0 * randf() * randf(), 0.0, FRESH.lerp(DARK, randf() * 0.6)])


func _physics_process(delta: float) -> void:
	_budget = SPLATS_PER_FRAME
	if _drops.is_empty():
		return
	var space := get_world_2d().direct_space_state
	for i in range(_drops.size() - 1, -1, -1):
		var d: Array = _drops[i]
		d[3] += delta
		var v: Vector2 = d[1]
		v.y += GRAVITY * delta
		d[1] = v
		var next: Vector2 = d[0] + v * delta
		var res := space.intersect_ray(PhysicsRayQueryParameters2D.create(d[0], next, 1))
		if not res.is_empty():
			if _budget > 0:
				_budget -= 1
				var normal: Vector2 = res["normal"]
				var wall := absf(normal.x) > 0.7
				# wall splats stay upright so their drips run downwards
				_splat(res["position"], 0.0 if wall else normal.angle() + PI * 0.5, 1 if wall else 0,
					d[2] * randf_range(4.0, 6.5), d[4].darkened(0.1))
			_drops.remove_at(i)
		elif d[3] > 2.0:
			_drops.remove_at(i)
		else:
			d[0] = next
	queue_redraw()


func _draw() -> void:
	for d in _drops:
		var v: Vector2 = d[1]
		var size: float = d[2]
		draw_set_transform(d[0], v.angle(), Vector2(1.0 + minf(v.length() / 500.0, 1.2), 1.0))
		draw_texture_rect_region(SHEET, Rect2(-size * 0.5, -size * 0.5, size, size), Rect2(0, 2 * CELL, CELL, CELL), d[4])
