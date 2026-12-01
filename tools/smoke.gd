extends SceneTree

var game: Node2D
var view: SubViewport
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func mouse(pos: Vector2, button: int) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.position = pos
		e.pressed = pressed
		view.push_input(e, true)

func key(code: int) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = pressed
		view.push_input(e, true)

func click_tile(cell: Vector2i, button: int = MOUSE_BUTTON_RIGHT) -> void:
	check(game.on_screen(cell), "fixture target must be in view: %s" % str(cell))
	mouse(game.screen(cell) + Vector2(23, 23), button)

func goto_tile(index: int, cell: Vector2i) -> void:
	key(KEY_1 if index == 0 else KEY_2)
	mouse(Vector2(806 + cell.x * 12, 190), MOUSE_BUTTON_LEFT)
	click_tile(cell)

func idle(limit: int = 3800) -> void:
	var until := Time.get_ticks_msec() + limit
	while game.is_running() and Time.get_ticks_msec() < until:
		await process_frame
	check(not game.is_running(), "route/recovery hit frame limit")

func snapshot() -> Array:
	return [game.beat, game.patrol_i, game.crew[0].hp, game.crew[1].hp, game.threats.duplicate(true)]

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func run() -> void:
	view = SubViewport.new()
	view.size = Vector2i(1100, 700)
	root.add_child(view)
	game = load("res://main.tscn").instantiate()
	view.add_child(game)
	await process_frame
	var frozen := snapshot()
	click_tile(Vector2i(1, 8), MOUSE_BUTTON_LEFT)
	check(game.selected == 1, "mouse selects Kite")
	mouse(Vector2(1060, 195), MOUSE_BUTTON_LEFT)
	check(game.cam == 6, "minimap pans")
	await wait(0.55)
	check(snapshot() == frozen, "idle, selection and pan freeze countdown, patrol and HP")

	goto_tile(0, Vector2i(7, 1))
	check(game.crew[0].path.size() >= 8, "one right-click starts a long order")
	await wait(0.70)
	check(game.crew[0].path.size() > 0 and game.beat >= 3 and game.patrol_i != 0, "released click keeps running; patrol moves without more input")
	check(game.threats[0].due != 3 and game.crew[0].hp == 4, "initial telegraph resolves once; moving out evades")
	await idle()
	check(game.crew[0].cell == Vector2i(7, 1) and game.locks[0], "long order arrives and recovers first relay")
	frozen = snapshot()
	await wait(0.55)
	check(snapshot() == frozen, "clock freezes on arrival without more input")
	goto_tile(0, Vector2i(8, 2))
	await wait(0.40)
	check(snapshot() == frozen, "refused idle order cannot start time")
	goto_tile(0, Vector2i(14, 1))
	key(KEY_ESCAPE)
	await wait(0.40)
	check(snapshot() == frozen and game.crew[0].path.is_empty(), "cancelling before a step cannot leave time running")

	goto_tile(0, Vector2i(20, 5))
	goto_tile(1, Vector2i(14, 10))
	await idle(7000)
	print("Relays route: ", game.beat, " ", game.locks, " hp ", game.crew[0].hp, "/", game.crew[1].hp, " cells ", game.crew[0].cell, ",", game.crew[1].cell)
	check(game.locks[1] and game.outcome.is_empty(), "can recover both relays with both operatives alive")
	goto_tile(0, Vector2i(21, 5))
	goto_tile(1, Vector2i(21, 5))
	await idle(7000)
	check(game.outcome == "LIFT AWAY" and game.crew[0].out and game.crew[1].out, "both operatives board on a natural player route")
	frozen = snapshot()
	key(KEY_SPACE)
	await wait(0.40)
	check(snapshot() == frozen, "win is terminal until restart")

	key(KEY_R)
	check(game.beat == 0 and game.crew[0].hp == 4 and game.threats[0].due == 3 and not game.locks[0], "R resets route, countdown, relays and health")
	for i in range(3):
		key(KEY_SPACE)
		await idle()
	check(game.beat == 3 and game.crew[0].hp == 3, "three deliberate single beats while holding cause exactly one initial hit")
	await wait(0.40)
	check(game.beat == 3 and game.crew[0].hp == 3, "expired warning cannot hit again while stopped")
	for i in range(26):
		if not game.outcome.is_empty():
			break
		key(KEY_SPACE)
		await idle()
	check(game.outcome == "SIGNAL LOST" and game.crew[0].hp == 0, "hold through repeated warnings reaches loss")
	key(KEY_R)
	check(game.beat == 0 and game.outcome.is_empty() and game.crew[0].hp == 4 and not game.is_running(), "loss restarts to frozen deployment")
	print("Held Second routed smoke: ", "PASS" if failures == 0 else "FAIL (%d checks)" % failures)
	quit(0 if failures == 0 else 1)
