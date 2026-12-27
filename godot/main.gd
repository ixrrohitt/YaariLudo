extends Node2D
# Yaari Ludo (Godot): board, 3D dice, uchhalti goti. Local 2-4 players.
const S := 48.0
const ORG := Vector2(0, 230)
const COL := [Color("ff4d5e"), Color("1fc46b"), Color("ffc928"), Color("2fa8ff")]
const BASE := [Vector2(1,6),Vector2(2,6),Vector2(3,6),Vector2(4,6),Vector2(5,6),Vector2(6,5),Vector2(6,4),Vector2(6,3),Vector2(6,2),Vector2(6,1),Vector2(6,0),Vector2(7,0),Vector2(8,0)]
const SAFE := [0,8,13,21,26,34,39,47]

class Token extends Node2D:
	var col := Color.WHITE
	var pos := -1
	var walk := 0.0
	var lift := 0.0:
		set(v):
			lift = v
			queue_redraw()
	func _draw():
		draw_set_transform(Vector2(0, 14), 0, Vector2(1, 0.4))
		draw_circle(Vector2.ZERO, 17.0 - lift * 0.15, Color(0, 0, 0, 0.35))
		draw_set_transform(Vector2(0, -lift))
		var sw := sin(walk) * 6.0
		draw_line(Vector2(-4, 6), Vector2(-5 + sw, 16), Color("2b1f4a"), 6, true)
		draw_line(Vector2(4, 6), Vector2(5 - sw, 16), Color("2b1f4a"), 6, true)
		draw_circle(Vector2(0, 0), 12, col.darkened(0.35))
		draw_circle(Vector2(-1, -1), 10, col)
		draw_circle(Vector2(0, -15), 11, Color("ffd2a6"))
		draw_arc(Vector2(0, -17), 8, PI, TAU, 16, col, 8, true)
		for x in [-4, 4]:
			draw_circle(Vector2(x, -13), 2.2, Color("1b1030"))
			draw_circle(Vector2(x + 0.7, -14), 0.8, Color.WHITE)

class Dice extends Node2D:
	var value := 1
	var rot := Basis.IDENTITY
	const FACE := [Vector3(0,0,1), Vector3(1,0,0), Vector3(0,-1,0), Vector3(0,1,0), Vector3(-1,0,0), Vector3(0,0,-1)]
	const PIPS := [[4],[0,8],[0,4,8],[0,2,6,8],[0,2,4,6,8],[0,2,3,5,6,8]]
	func rest(v: int) -> Basis:
		var to := Basis(Quaternion(FACE[v - 1], Vector3(0, 0, 1))) if v != 6 else Basis(Vector3.UP, PI)
		return Basis.from_euler(Vector3(0.45, -0.5, 0)) * to
	func point(p: Vector3) -> Vector2:
		var q := rot * p
		return Vector2(q.x, q.y) * 62.0 * (1.0 + q.z * 0.1)
	func _draw():
		for i in 6:
			var n: Vector3 = FACE[i]
			var facing := (rot * n).z
			if facing <= 0.12:
				continue
			var a := Vector3(n.y, n.z, n.x)
			var b := n.cross(a)
			var pts := PackedVector2Array([point(n+a+b), point(n-a+b), point(n-a-b), point(n+a-b)])
			draw_colored_polygon(pts, Color("aab0c8").lerp(Color.WHITE, facing))
			pts.append(pts[0])
			draw_polyline(pts, Color("7d84a3"), 3, true)
			for k in PIPS[i]:
				var c: Vector3 = n + a * ((k % 3 - 1) * 0.55) + b * ((k / 3 - 1) * 0.55)
				var dot := PackedVector2Array()
				for t in 14:
					dot.append(point(c + (a * cos(t * TAU / 14) + b * sin(t * TAU / 14)) * 0.18))
				draw_colored_polygon(dot, Color("1a0f45"))

var tokens := []
var order := [0, 1, 2, 3]
var cut := [false, false, false, false]
var turn := 0
var roll := 0
var sixes := 0
var busy := false
var over := false
var dice := Dice.new()
var label := Label.new()

func rot_cell(c: Vector2, n: int) -> Vector2:
	for i in n:
		c = Vector2(14 - c.y, c.x)
	return c
func mid(c: Vector2) -> Vector2:
	return ORG + (c + Vector2(0.5, 0.5)) * S
func glob(p: int, pos: int) -> int:
	return (order[p] * 13 + pos) % 52
func spot(p: int, pos: int, k: int) -> Vector2:
	var c: int = order[p]
	if pos < 0:
		return mid(rot_cell([Vector2(1.5,1.5),Vector2(3.5,1.5),Vector2(1.5,3.5),Vector2(3.5,3.5)][k], c))
	var at: Vector2
	if pos < 51:
		var g := glob(p, pos)
		at = mid(rot_cell(BASE[g % 13], g / 13))
	else:
		at = mid(rot_cell(Vector2(pos - 50, 7), c))
	return at + Vector2((k - 1.5) * 5, 0)

func _ready():
	RenderingServer.set_default_clear_color(Color("0a2f45"))
	add_child(dice)
	dice.position = Vector2(360, 1090)
	dice.rot = dice.rest(1)
	label.position = Vector2(0, 150)
	label.size = Vector2(720, 60)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 40)
	add_child(label)
	for n in [2, 3, 4]:
		var b := Button.new()
		b.text = "%d players" % n
		b.position = Vector2(30 + (n - 2) * 230, 50)
		b.size = Vector2(200, 80)
		b.add_theme_font_size_override("font_size", 30)
		b.pressed.connect(start.bind(n))
		add_child(b)
	start(4)

func start(n: int):
	if busy:
		return
	for t in tokens:
		for x in t:
			x.queue_free()
	tokens = []
	order = [0, 2] if n == 2 else range(n)
	cut = [false, false, false, false]
	turn = 0
	roll = 0
	sixes = 0
	over = false
	for p in n:
		var list := []
		for k in 4:
			var t := Token.new()
			t.col = COL[order[p]]
			t.position = spot(p, -1, k)
			add_child(t)
			list.append(t)
		tokens.append(list)
	say()

func say(extra := ""):
	var names := ["Laal", "Hara", "Peela", "Neela"]
	label.text = names[order[turn]] + " ki baari " + extra
	label.modulate = COL[order[turn]]

func _draw():
	var box := func(c: Vector2, w: float, color: Color):
		draw_rect(Rect2(ORG + c * S, Vector2(w, w) * S), color)
	box.call(Vector2.ZERO, 15, Color.WHITE)
	for n in 4:
		var o: Vector2 = [Vector2(0,0), Vector2(9,0), Vector2(9,9), Vector2(0,9)][n]
		box.call(o, 6, COL[n])
		box.call(o + Vector2(0.8, 0.8), 4.4, Color.WHITE)
		for i in range(1, 6):
			box.call(rot_cell(Vector2(i, 7), n), 1, COL[n])
	for g in 52:
		var c := rot_cell(BASE[g % 13], g / 13)
		if g % 13 == 0:
			box.call(c, 1, COL[g / 13])
		if g in SAFE:
			draw_circle(mid(c), 11, Color(0.3, 0.3, 0.45, 0.45))
		draw_rect(Rect2(ORG + c * S, Vector2(S, S)), Color("556080"), false, 1.5)
	var centre := mid(Vector2(7, 7))
	var cs := [Vector2(6,6), Vector2(9,6), Vector2(9,9), Vector2(6,9)]
	for n in 4:
		draw_colored_polygon(PackedVector2Array([ORG + cs[(n + 3) % 4] * S, ORG + cs[n] * S, centre]), COL[n])

func can(k: int) -> bool:
	var pos: int = tokens[turn][k].pos
	if pos < 0:
		return roll == 6
	return pos + roll <= 56

func opened() -> bool:
	if cut[turn]:
		return true
	for p in tokens.size():
		if p != turn and tokens[p].filter(func(t): return t.pos >= 51).size() < 3:
			return false
	return true

func _unhandled_input(e):
	if not (e is InputEventMouseButton and e.pressed) or busy or over:
		return
	var at := get_global_mouse_position()
	if roll == 0:
		if at.distance_to(dice.position) < 140:
			throw()
		return
	for k in 4:
		if can(k) and at.distance_to(tokens[turn][k].position) < 40:
			move(k)
			return

func throw():
	busy = true
	var v := randi_range(1, 6)
	var from := dice.rot
	var to := dice.rest(v)
	var axis := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-0.5, 0.5)).normalized()
	var tw := create_tween()
	tw.tween_method(func(t: float):
		var e := 1.0 - pow(1.0 - t, 3)
		dice.rot = Basis(axis, (1.0 - e) * TAU * 3) * from.slerp(to, e).orthonormalized()
		var h: float = abs(sin(t * PI * 2.5)) * (1.0 - t) * 220.0
		dice.position = Vector2(360, 1090 - h)
		dice.queue_redraw()
	, 0.0, 1.0, 0.9)
	await tw.finished
	roll = v
	sixes = sixes + 1 if v == 6 else 0
	busy = false
	var moves := range(4).filter(can)
	if sixes == 3 or moves.is_empty():
		busy = true
		await get_tree().create_timer(0.6).timeout
		busy = false
		pass_turn()
	elif moves.size() == 1:
		move(moves[0])

func hop(t: Token, to: Vector2):
	var tw := create_tween().set_parallel()
	tw.tween_property(t, "position", to, 0.18)
	tw.tween_method(func(x: float):
		t.walk += 0.45
		t.lift = sin(x * PI) * 22.0
	, 0.0, 1.0, 0.18)
	await tw.finished

func move(k: int):
	busy = true
	var t: Token = tokens[turn][k]
	var target := 0 if t.pos < 0 else t.pos + roll
	if not opened() and t.pos >= 0 and target >= 51:
		target %= 51
	while t.pos != target:
		t.pos = 0 if t.pos < 0 else (t.pos + 1) % (57 if target > t.pos else 51)
		await hop(t, spot(turn, t.pos, k))
	t.walk = 0
	var land := create_tween()
	land.tween_property(t, "scale", Vector2(1.3, 0.7), 0.07)
	land.tween_property(t, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var killed := false
	if t.pos < 51 and glob(turn, t.pos) not in SAFE:
		for p in tokens.size():
			for j in 4:
				var v: Token = tokens[p][j]
				if p != turn and v.pos >= 0 and v.pos < 51 and glob(p, v.pos) == glob(turn, t.pos):
					killed = true
					v.pos = -1
					fly(v, spot(p, -1, j))
	if killed:
		cut[turn] = true
		Input.vibrate_handheld(120)
		await get_tree().create_timer(0.8).timeout
	busy = false
	if tokens[turn].all(func(x): return x.pos == 56):
		over = true
		say("- jeet gaya!")
	elif roll == 6 or killed or target == 56:
		roll = 0
		say("(phir se)")
	else:
		pass_turn()

func fly(v: Token, home: Vector2):
	var from := v.position
	var tw := create_tween()
	tw.tween_method(func(x: float):
		v.position = from.lerp(home, x)
		v.lift = sin(x * PI) * 180.0
		v.rotation = x * TAU * 2
	, 0.0, 1.0, 0.75).set_delay(0.1)

func pass_turn():
	roll = 0
	sixes = 0
	turn = (turn + 1) % tokens.size()
	say()

# test: godot --headless -- --auto
func _process(_d):
	if "--auto" not in OS.get_cmdline_user_args() or busy:
		return
	if over:
		print("GAME OVER")
		get_tree().quit()
	elif roll == 0:
		throw()
	else:
		var m := range(4).filter(can)
		if not m.is_empty():
			move(m.pick_random())
