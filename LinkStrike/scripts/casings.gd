class_name Casings
extends Node2D
## Ejected shells: fall, bounce on the world, then fade. Drawn in code.

const MAX := 70
var _list: Array = []      # [pos, vel, angle, spin, age, is_shell]


static func eject(parent: Node, pos: Vector2, facing: int, carry: Vector2, shell: bool) -> void:
	var n := parent.get_node_or_null("Casings") as Casings
	if n == null:
		n = Casings.new()
		n.name = "Casings"
		parent.add_child(n)
	while n._list.size() >= maxi(int(MAX * SaveData.fx()), 12):
		n._list.pop_front()
	var vel := Vector2(-facing * randf_range(60.0, 170.0), randf_range(-320.0, -180.0)) + carry * 0.5
	n._list.append([pos, vel, randf() * TAU, randf_range(-20.0, 20.0), 0.0, shell])


func _physics_process(delta: float) -> void:
	if _list.is_empty():
		return
	var space := get_world_2d().direct_space_state
	var dirty := false
	for i in range(_list.size() - 1, -1, -1):
		var c: Array = _list[i]
		c[4] += delta
		if c[4] > 3.0:
			_list.remove_at(i)
			dirty = true
			continue
		var v: Vector2 = c[1]
		dirty = dirty or v != Vector2.ZERO or c[4] > 2.0
		if v == Vector2.ZERO:
			continue
		v.y += 1500.0 * delta
		var next: Vector2 = c[0] + v * delta
		var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(c[0], next, 1))
		if hit.is_empty():
			c[0] = next
			c[2] += c[3] * delta
		else:
			var normal: Vector2 = hit["normal"]
			c[0] = hit["position"] + normal
			v = v.bounce(normal) * 0.4
			c[3] *= 0.5
			if v.length() < 60.0 and normal.y < -0.5:
				v = Vector2.ZERO
				c[2] = 0.0
		c[1] = v
	if dirty:
		queue_redraw()


func _draw() -> void:
	for c in _list:
		var a := clampf(3.0 - c[4], 0.0, 1.0)
		var shell: bool = c[5]
		draw_set_transform(c[0], c[2])
		draw_rect(Rect2(-3.5, -1.5, 7, 3), Color(Color("#b83a30") if shell else Color("#c89a3c"), a))
		draw_rect(Rect2(1.5, -1.5, 2, 3), Color(Color("#f3d27a"), a))
