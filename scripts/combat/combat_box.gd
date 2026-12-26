class_name CombatBox
extends RefCounted
## Pure 2.5D axis-aligned box helpers on the X/Y fighting plane (Z = 0).
## Avoids Area3D/PhysicsServer overhead for deterministic, zero-cost hit checks.


static func make_rect(origin_x: float, origin_y: float, facing: float, offset: Vector2, size: Vector2) -> Rect2:
	var center_x: float = origin_x + offset.x * facing
	var center_y: float = origin_y + offset.y
	return Rect2(center_x - size.x * 0.5, center_y - size.y * 0.5, size.x, size.y)


static func overlaps(a: Rect2, b: Rect2) -> bool:
	return a.intersects(b)


static func midpoint(a: Rect2, b: Rect2) -> Vector2:
	var clipped: Rect2 = a.intersection(b)
	if clipped.size.x > 0.0 and clipped.size.y > 0.0:
		return clipped.get_center()
	return (a.get_center() + b.get_center()) * 0.5
