extends Node2D

const COLS := 22
const ROWS := 12
const VIEW := 16
const TILE := 46
const ORIGIN := Vector2(28, 96)
const FIELD := Rect2(28, 96, 736, 552)
const MAP := Rect2(800, 169, 264, 144)
const STEP := 0.17
const HEARTS := 4
const EXIT := Vector2i(21, 5)
const PINS := [Vector2i(7, 1), Vector2i(14, 10)]
const START := [Vector2i(1, 4), Vector2i(1, 8)]
const STATIONARY := [Vector2i(5, 4), Vector2i(17, 6)]
const PATROL := [Vector2i(9, 5), Vector2i(10, 5), Vector2i(11, 5), Vector2i(12, 5), Vector2i(12, 6), Vector2i(11, 6), Vector2i(10, 6), Vector2i(9, 6)]
const INK := Color("#10191d")
const PANEL := Color("#1b2a30")
const TILE_A := Color("#233339")
const TILE_B := Color("#26373d")
const EDGE := Color("#40545b")
const TYPE := Color("#e5f1e9")
const DIM := Color("#a8bdb7")
const MINT := Color("#96f1cb")
const ICE := Color("#a8d3fd")
const AMBER := Color("#ffe090")
const RED := Color("#ff786b")

var astar := AStarGrid2D.new()
var walls: Array[Vector2i] = []
var crew: Array[Dictionary] = []
var threats: Array[Dictionary] = []
var locks := [false, false]
var selected := 0
var cam := 0
var beat := 0
var patrol_i := 0
var budget := 0.0
var advance := false
var outcome := ""
var signal_text := "Recover both relays, then reach the lift."
var pulses: Array[Vector2i] = []

func _ready() -> void:
	for y in [0, 2, 3, 7, 8, 10, 11]:
		walls.append(Vector2i(8, y))
	for y in [0, 1, 3, 4, 8, 9, 11]:
		walls.append(Vector2i(15, y))
	for cell in [Vector2i(3, 3), Vector2i(3, 4), Vector2i(4, 8), Vector2i(4, 9), Vector2i(10, 2), Vector2i(11, 2), Vector2i(12, 9), Vector2i(19, 4), Vector2i(19, 7)]:
		walls.append(cell)
	astar.region = Rect2i(0, 0, COLS, ROWS)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	for cell in walls:
		astar.set_point_solid(cell)
	for cell in STATIONARY:
		astar.set_point_solid(cell)
	reset()

func reset() -> void:
	crew.clear()
	for cell in START:
		var path: Array[Vector2i] = []
		crew.append({"cell": cell, "hp": HEARTS, "path": path, "out": false})
	threats = [
		{"at": START[0], "due": 3, "ready": 0},
		{"at": Vector2i(-1, -1), "due": 0, "ready": 2},
		{"at": Vector2i(-1, -1), "due": 0, "ready": 4}
	]
	locks = [false, false]
	selected = 0
	cam = 0
	beat = 0
	patrol_i = 0
	budget = 0.0
	advance = false
	outcome = ""
	signal_text = "Recover both relays, then reach the lift."
	pulses.clear()
	queue_redraw()

func is_running() -> bool:
	if not outcome.is_empty():
		return false
	if advance:
		return true
	for unit in crew:
		if not unit.path.is_empty():
			return true
	return false

func _process(delta: float) -> void:
	if not is_running():
		budget = 0.0
		return
	budget += delta
	while budget >= STEP and is_running():
		budget -= STEP
		tick()
	if not is_running():
		budget = 0.0
	queue_redraw()

func tick() -> void:
	beat += 1
	advance = false
	pulses.clear()
	for unit in crew:
		if not unit.path.is_empty():
			unit.cell = unit.path.pop_front()
		for i in range(PINS.size()):
			if not locks[i] and unit.cell == PINS[i]:
				locks[i] = true
				signal_text = "Relay %s recovered." % ("A" if i == 0 else "B")
		if unit.cell == EXIT and locks.all(func(flag: bool) -> bool: return flag):
			unit.out = true
			unit.path.clear()
			signal_text = "Operative aboard. Bring both to the lift."
	if beat % 3 == 0:
		patrol_i = (patrol_i + 1) % PATROL.size()
	var hit: Array[bool] = [false, false]
	for i in range(threats.size()):
		var t: Dictionary = threats[i]
		if t.due > 0 and t.due == beat:
			var danger := area(t.at)
			pulses.append_array(danger)
			for j in range(crew.size()):
				var unit := crew[j]
				if not hit[j] and not unit.out and unit.hp > 0 and danger.has(unit.cell):
					hit[j] = true
					unit.hp -= 1
					signal_text = "Pulse hit! Leave all marked cells before zero."
			t.due = 0
			t.ready = beat + 4
		if t.due == 0 and beat >= t.ready:
			var source: Vector2i = STATIONARY[i] if i < STATIONARY.size() else PATROL[patrol_i]
			var best := 8 if i < STATIONARY.size() else 6
			for unit in crew:
				var d: Vector2i = unit.cell - source
				var distance := absi(d.x) + absi(d.y)
				if not unit.out and unit.hp > 0 and distance < best:
					best = distance
					t.at = unit.cell
					t.due = beat + 3
	if crew.any(func(unit: Dictionary) -> bool: return unit.hp <= 0):
		outcome = "SIGNAL LOST"
	elif crew.all(func(unit: Dictionary) -> bool: return unit.out):
		outcome = "LIFT AWAY"
	if not outcome.is_empty():
		for unit in crew:
			unit.path.clear()

func area(center: Vector2i) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for offset in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		var cell: Vector2i = center + offset
		if astar.region.has_point(cell):
			tiles.append(cell)
	return tiles

func issue(cell: Vector2i) -> void:
	var unit := crew[selected]
	if unit.out:
		signal_text = "That operative is already aboard."
	elif cell == unit.cell:
		unit.path.clear()
		signal_text = "Holding."
	elif astar.is_point_solid(cell):
		signal_text = "Blocked. Existing route unchanged."
	else:
		var path := astar.get_id_path(unit.cell, cell)
		if path.is_empty():
			signal_text = "No route. Existing route unchanged."
		else:
			path.pop_front()
			unit.path = path
			signal_text = "Route set. Each step advances the threats."

func key_action(code: int) -> void:
	if code == KEY_R:
		reset()
		return
	if code in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
		cam = clampi(cam + (-2 if code in [KEY_LEFT, KEY_A] else 2), 0, COLS - VIEW)
	if code in [KEY_1, KEY_2]:
		selected = 0 if code == KEY_1 else 1
	if outcome.is_empty():
		if code == KEY_SPACE:
			advance = true
		elif code == KEY_ESCAPE:
			for unit in crew:
				unit.path.clear()
			budget = 0.0
			advance = false
			signal_text = "All routes halted. Take your time."

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		key_action(event.keycode)
	elif event is InputEventMouseButton and event.pressed:
		var pos: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_LEFT and MAP.has_point(pos):
			cam = clampi(floori((pos.x - MAP.position.x) / 12.0) - (VIEW >> 1), 0, COLS - VIEW)
		elif FIELD.has_point(pos) and outcome.is_empty():
			var cell := Vector2i((pos - ORIGIN) / TILE) + Vector2i(cam, 0)
			if event.button_index == MOUSE_BUTTON_RIGHT:
				issue(cell)
			elif event.button_index == MOUSE_BUTTON_LEFT:
				for i in range(crew.size()):
					if crew[i].cell == cell and not crew[i].out:
						selected = i
						break
	queue_redraw()

func screen(cell: Vector2i) -> Vector2:
	return ORIGIN + Vector2(cell - Vector2i(cam, 0)) * TILE

func on_screen(cell: Vector2i) -> bool:
	return cell.x >= cam and cell.x < cam + VIEW

func label(pos: Vector2, value: String, size: int = 16, color: Color = TYPE) -> void:
	draw_string(ThemeDB.fallback_font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _draw() -> void:
	if crew.is_empty():
		return
	draw_rect(Rect2(0, 0, 1100, 700), INK)
	draw_rect(Rect2(28, 27, 6, 48), MINT)
	label(Vector2(49, 63), "HELD SECOND", 36)
	label(Vector2(365, 58), "RECOVERY UNIT  /  TIME-GATED TACTICS", 15, DIM)
	draw_rect(Rect2(778, 96, 310, 552), PANEL)
	label(Vector2(800, 129), "%s   /   BEAT %02d" % ["RUNNING" if is_running() else "FROZEN", beat], 20, AMBER if is_running() else MINT)
	label(Vector2(800, 152), "Click map or use A/D to pan", 14, DIM)
	for y in ROWS:
		for x in range(cam, cam + VIEW):
			var cell := Vector2i(x, y)
			var p := screen(cell)
			draw_rect(Rect2(p, Vector2.ONE * (TILE - 1)), TILE_A if (x + y) % 2 == 0 else TILE_B)
			if walls.has(cell):
				draw_rect(Rect2(p + Vector2(3, 3), Vector2(39, 39)), EDGE)
				draw_line(p + Vector2(7, 38), p + Vector2(37, 8), TILE_A, 2)
				draw_line(p + Vector2(19, 38), p + Vector2(37, 20), TILE_A, 2)
	for tile in pulses:
		if on_screen(tile):
			draw_rect(Rect2(screen(tile) + Vector2.ONE * 3, Vector2.ONE * 39), Color(RED, 0.30))
	var warning: Dictionary = {}
	for t in threats:
		if t.due > beat:
			for tile in area(t.at):
				if on_screen(tile):
					warning[tile] = mini(warning.get(tile, t.due - beat), t.due - beat)
	for tile in warning:
		var p := screen(tile)
		draw_rect(Rect2(p + Vector2.ONE * 2, Vector2.ONE * 41), Color(RED, 0.26))
		draw_rect(Rect2(p + Vector2.ONE * 3, Vector2.ONE * 39), RED, false, 1.7)
		label(p + Vector2(5, 14), str(warning[tile]), 13, RED)
	for i in range(PINS.size()):
		if on_screen(PINS[i]):
			var p := screen(PINS[i]) + Vector2(23, 23)
			var c := MINT if locks[i] else AMBER
			draw_arc(p, 15, 0, TAU, 6, c, 2, true)
			label(p + Vector2(-5, 5), ["A", "B"][i], 15, c)
	if on_screen(EXIT):
		var p := screen(EXIT)
		draw_rect(Rect2(p + Vector2.ONE * 5, Vector2.ONE * 35), MINT, false, 3)
		label(p + Vector2(9, 28), "LIFT", 12, MINT)
	for cell in STATIONARY + [PATROL[patrol_i]]:
		if on_screen(cell):
			var p := screen(cell) + Vector2(23, 23)
			draw_colored_polygon(PackedVector2Array([p + Vector2.UP * 12, p + Vector2.RIGHT * 12, p + Vector2.DOWN * 12, p + Vector2.LEFT * 12]), RED)
			draw_circle(p, 4, INK)
	for i in range(crew.size()):
		var unit := crew[i]
		var c := MINT if i == 0 else ICE
		for cell in unit.path:
			if on_screen(cell):
				draw_circle(screen(cell) + Vector2(23, 23), 3, c)
		if not unit.out and on_screen(unit.cell):
			var overlap: bool = crew[1 - i].cell == unit.cell and not crew[1 - i].out
			var p := screen(unit.cell) + Vector2(23 + ((-8 if i == 0 else 8) if overlap else 0), 25)
			var radius := 8.0 if overlap else 13.0
			draw_circle(p, radius, c)
			if i == selected:
				draw_arc(p, radius + 3, 0, TAU, 20, TYPE, 2, true)
			label(p + Vector2(-4, 5), str(i + 1), 14, INK)
	draw_rect(FIELD, EDGE, false, 1)
	draw_minimap()
	draw_status()
	label(Vector2(28, 681), "FIELD LOG   /   " + signal_text, 16, DIM)
	if not outcome.is_empty():
		draw_rect(Rect2(120, 279, 550, 154), INK)
		draw_rect(Rect2(120, 279, 550, 154), MINT if outcome == "LIFT AWAY" else RED, false, 2)
		label(Vector2(151, 342), outcome, 34)
		label(Vector2(151, 392), "Press R to run the recovery again.", 19, DIM)

func draw_minimap() -> void:
	draw_rect(MAP, INK)
	for cell in walls:
		draw_rect(Rect2(MAP.position + Vector2(cell) * 12, Vector2(11, 11)), EDGE)
	for i in range(PINS.size()):
		draw_rect(Rect2(MAP.position + Vector2(PINS[i]) * 12 + Vector2.ONE * 2, Vector2(8, 8)), MINT if locks[i] else AMBER)
	draw_rect(Rect2(MAP.position + Vector2(EXIT) * 12 + Vector2.ONE * 2, Vector2(8, 8)), MINT, false, 2)
	for t in threats:
		if t.due > beat:
			for cell in area(t.at):
				draw_rect(Rect2(MAP.position + Vector2(cell) * 12 + Vector2.ONE * 1, Vector2(10, 10)), Color(RED, 0.42))
	for cell in STATIONARY + [PATROL[patrol_i]]:
		draw_circle(MAP.position + Vector2(cell) * 12 + Vector2(6, 6), 3, RED)
	for i in range(crew.size()):
		if not crew[i].out:
			draw_circle(MAP.position + Vector2(crew[i].cell) * 12 + Vector2(4 + 4 * i, 6), 3, MINT if i == 0 else ICE)
	draw_rect(Rect2(MAP.position + Vector2(cam * 12, 0), Vector2(VIEW * 12, ROWS * 12)), DIM, false, 1)

func draw_status() -> void:
	draw_line(Vector2(800, 334), Vector2(1066, 334), EDGE, 1)
	for i in range(crew.size()):
		var unit := crew[i]
		var y := 360 + i * 31
		var call_sign: String = ["01  WREN", "02  KITE"][i]
		var color := MINT if i == 0 else ICE
		label(Vector2(800, y), (">  " if i == selected else "    ") + call_sign, 17, color)
		if unit.out:
			label(Vector2(972, y), "ABOARD", 14, color)
		else:
			for point in HEARTS:
				draw_rect(Rect2(Vector2(978 + point * 20, y - 13), Vector2(13, 12)), color if point < unit.hp else EDGE)
	label(Vector2(800, 429), "RELAYS   %s A    %s B" % ["+" if locks[0] else "·", "+" if locks[1] else "·"], 17, AMBER)
	draw_line(Vector2(800, 450), Vector2(1066, 450), EDGE, 1)
	label(Vector2(800, 477), "WHAT YOU DO", 14, MINT)
	label(Vector2(800, 502), "Click / 1–2     select operative", 16)
	label(Vector2(800, 526), "Right-click     move to tile", 16)
	label(Vector2(800, 550), "Space             advance one beat", 16)
	label(Vector2(800, 574), "Esc                 halt all routes", 16)
	label(Vector2(800, 598), "R                    restart", 16)
	label(Vector2(800, 629), "RED CELLS HIT AT ZERO", 14, RED)
