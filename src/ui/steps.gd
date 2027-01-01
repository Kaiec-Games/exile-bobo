class_name Steps
## Where the cross of a controller, the arrow keys and Tab go next. The engine looks for whatever is nearest by itself
## and then jumps over neighbours. Here left and right stay in a row, up and down go to the next one. Parts of a page
## that stand side by side carry the meta "side" (0, 1): up and down stay within one, left and right change over.
## Called at the moment of a step: right after building a page its parts are not in their places yet.

const SIDES := [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]

static func reachable(page: Control) -> Array:
	var now := page.get_viewport().gui_get_focus_owner()
	return page.find_children("*", "Control", true, false).filter(func(c: Control) -> bool:
		return c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and (c == now or not (c is BaseButton and c.disabled)))

static func link(page: Control) -> void:
	var parts := {-1: [], 0: [], 1: []}
	for c: Control in reachable(page):
		parts[_side(c, page)].append(c)
	for p: int in parts:
		parts[p] = _rows(parts[p])
	var order := []
	for p: int in parts:
		var rows: Array = parts[p]
		for i in rows.size():
			for k: int in rows[i].size():
				var c: Control = rows[i][k]
				order.append(c)
				var to := [c, c, c, c]
				if k > 0:
					to[0] = rows[i][k - 1]
				elif p == 1 and parts[0]:
					to[0] = _beside(c, parts[0])
				if k + 1 < rows[i].size():
					to[2] = rows[i][k + 1]
				elif p == 0 and parts[1]:
					to[2] = _beside(c, parts[1])
				if i > 0:
					to[1] = _nearest(c, rows[i - 1])
				elif p >= 0 and parts[-1]:
					to[1] = _nearest(c, parts[-1][-1])
				if i + 1 < rows.size():
					to[3] = _nearest(c, rows[i + 1])
				elif p < 0 and (parts[0] or parts[1]):
					to[3] = _nearest(c, (parts[0][0] if parts[0] else []) + (parts[1][0] if parts[1] else []))
				for s in 4:
					c.set_focus_neighbor(SIDES[s], c.get_path_to(to[s]))
	for i in order.size():
		var c: Control = order[i]
		c.focus_next = c.get_path_to(order[(i + 1) % order.size()])
		c.focus_previous = c.get_path_to(order[i - 1])

static func _side(c: Node, page: Node) -> int:
	while c != page:
		if c.has_meta("side"):
			return c.get_meta("side")
		c = c.get_parent()
	return -1

static func _middle(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

static func _rows(all: Array) -> Array:
	all.sort_custom(func(a: Control, b: Control) -> bool: return _middle(a).y < _middle(b).y)
	var rows := []
	for c: Control in all:
		if rows.is_empty() or _middle(c).y - _middle(rows[-1][0]).y > 20.0:
			rows.append([])
		rows[-1].append(c)
	for row: Array in rows:
		row.sort_custom(func(a: Control, b: Control) -> bool: return _middle(a).x < _middle(b).x)
	return rows

## The one above or below; a wide one counts over its whole width.
static func _nearest(c: Control, row: Array) -> Control:
	var x := _middle(c).x
	return _least(row, func(r: Rect2) -> float: return maxf(0.0, absf(r.get_center().x - x) - r.size.x * 0.5) + absf(r.get_center().x - x) * 0.01)

static func _beside(c: Control, rows: Array) -> Control:
	var at := _middle(c)
	var all := []
	for row: Array in rows:
		all.append_array(row)
	return _least(all, func(r: Rect2) -> float: return maxf(0.0, absf(r.get_center().y - at.y) - r.size.y * 0.5) * 100.0 + absf(r.get_center().x - at.x))

static func _least(all: Array, far: Callable) -> Control:
	var best: Control = all[0]
	for o: Control in all:
		if far.call(o.get_global_rect()) < far.call(best.get_global_rect()):
			best = o
	return best
