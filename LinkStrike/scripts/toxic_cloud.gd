class_name ToxicCloud
extends Node2D
## Poison left behind by a toxic barrel.

const RADIUS := 150.0
const LIFE := 5.0
var _t := 0.0
var _hurt := 0.0


static func spawn(parent: Node, pos: Vector2) -> void:
	var c := ToxicCloud.new()
	c.position = pos
	c.z_index = 3
	parent.add_child(c)


func _physics_process(delta: float) -> void:
	_t += delta
	_hurt -= delta
	if _t > LIFE:
		queue_free()
		return
	if _hurt <= 0.0:
		_hurt = 0.4
		if not NetGame.is_client():
			for f in get_tree().get_nodes_in_group("fighters"):
				if f.alive and f.global_position.distance_to(global_position) < RADIUS:
					f.take_damage(6.0, global_position, Vector2.UP, null)
	queue_redraw()


func _draw() -> void:
	var fade := clampf(LIFE - _t, 0.0, 1.0) * clampf(_t * 3.0, 0.0, 1.0)
	for i in 9:
		var a := TAU * i / 9.0 + _t * 0.5
		var at := Vector2.from_angle(a) * RADIUS * (0.55 + 0.1 * sin(_t * 2.0 + i))
		draw_circle(at, 55.0, Color(0.45, 0.85, 0.2, 0.2 * fade))
	draw_circle(Vector2.ZERO, RADIUS * 0.7, Color(0.45, 0.85, 0.2, 0.22 * fade))
