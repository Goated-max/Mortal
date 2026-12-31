class_name SafeAreaUtil
extends RefCounted
## Converts Android DisplayServer.get_display_safe_area() physical pixel insets
## into Godot canvas_items viewport units, with comfortable gesture-bar minimums.

const MIN_SIDE_MARGIN: float = 20.0
const MIN_TOP_MARGIN: float = 8.0
const MIN_BOTTOM_MARGIN: float = 16.0


static func get_canvas_insets(viewport: Viewport) -> Dictionary:
	var result := {
		"left": MIN_SIDE_MARGIN,
		"top": MIN_TOP_MARGIN,
		"right": MIN_SIDE_MARGIN,
		"bottom": MIN_BOTTOM_MARGIN,
	}
	if viewport == null:
		return result

	var win_size: Vector2i = DisplayServer.window_get_size()
	if win_size.x <= 0 or win_size.y <= 0:
		return result

	var safe_rect: Rect2i = DisplayServer.get_display_safe_area()
	if safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		return result

	var vp_size: Vector2 = viewport.get_visible_rect().size
	var scale_x: float = vp_size.x / float(win_size.x)
	var scale_y: float = vp_size.y / float(win_size.y)

	var left_px: float = maxf(0.0, float(safe_rect.position.x))
	var top_px: float = maxf(0.0, float(safe_rect.position.y))
	var right_px: float = maxf(0.0, float(win_size.x - (safe_rect.position.x + safe_rect.size.x)))
	var bottom_px: float = maxf(0.0, float(win_size.y - (safe_rect.position.y + safe_rect.size.y)))

	result["left"] = maxf(MIN_SIDE_MARGIN, left_px * scale_x)
	result["top"] = maxf(MIN_TOP_MARGIN, top_px * scale_y)
	result["right"] = maxf(MIN_SIDE_MARGIN, right_px * scale_x)
	result["bottom"] = maxf(MIN_BOTTOM_MARGIN, bottom_px * scale_y)
	return result
