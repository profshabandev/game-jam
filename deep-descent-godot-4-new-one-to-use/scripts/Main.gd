extends Node2D

# ─── Constants ────────────────────────────────────────────────────────────────
const W: int = 700
const H: int = 550
const GOAL_Y: float = 1800.0

# ─── State ────────────────────────────────────────────────────────────────────
enum GameState { MENU, PLAYING, WIN, DEAD }

var state: GameState = GameState.MENU
var level: int = 0
var score: int = 0
var hp: float = 100.0
var depth: int = 0
var camera_y: float = 0.0
var descending: bool = false
var time_acc: float = 0.0
var level_msg_timer: float = 0.0
var transitioning: bool = false

# ─── Entities ─────────────────────────────────────────────────────────────────
var player: Dictionary = {}
var enemies: Array = []
var bullets: Array = []
var particles: Array = []
var hazards: Array = []
var bg_stars: Array = []
var status_effects: Dictionary = {}
var keys: Dictionary = {}

# ─── UI nodes (built in _ready) ───────────────────────────────────────────────
var hp_label: Label = null
var level_label: Label = null
var score_label: Label = null
var depth_label: Label = null
var status_bar: HBoxContainer = null
var overlay: Control = null
var level_msg: Label = null
var ability_hint: Label = null

# ─── Audio ────────────────────────────────────────────────────────────────────
func play_sound(snd: String) -> void:
	var ap := AudioStreamPlayer.new()
	add_child(ap)
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.8
	ap.stream = gen
	ap.play()
	var pb := ap.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		ap.queue_free()
		return
	_fill_sound(pb, snd, gen.mix_rate)
	get_tree().create_timer(1.0).timeout.connect(ap.queue_free)

func _fill_sound(pb: AudioStreamGeneratorPlayback, snd: String, rate: float) -> void:
	var frames: int = pb.get_frames_available()
	for i in range(frames):
		var t: float = float(i) / rate
		var sample: float = 0.0
		match snd:
			"shoot":
				var freq := lerpf(880.0, 220.0, clampf(t / 0.1, 0.0, 1.0))
				sample = sign(sin(TAU * freq * t)) * clampf(1.0 - t / 0.12, 0.0, 1.0) * 0.22
			"hit":
				var freq := lerpf(200.0, 50.0, clampf(t / 0.15, 0.0, 1.0))
				sample = (fmod(t * freq, 1.0) * 2.0 - 1.0) * clampf(1.0 - t / 0.15, 0.0, 1.0) * 0.4
			"death":
				var freq := lerpf(440.0, 20.0, clampf(t / 0.8, 0.0, 1.0))
				sample = (fmod(t * freq, 1.0) * 2.0 - 1.0) * clampf(1.0 - t / 0.8, 0.0, 1.0) * 0.5
			"level":
				var freqs: Array = [523.0, 659.0, 784.0]
				for fi in range(3):
					var st: float = fi * 0.12
					if t >= st and t < st + 0.3:
						sample += sin(TAU * float(freqs[fi]) * (t - st)) * clampf(1.0 - (t - st) / 0.3, 0.0, 1.0) * 0.3
			"fahhh":
				var frac := clampf(t / 0.7, 0.0, 1.0)
				var freq: float
				if frac < 0.3:
					freq = 80.0
				elif frac < 0.7:
					freq = lerpf(80.0, 400.0, (frac - 0.3) / 0.4)
				else:
					freq = lerpf(400.0, 60.0, (frac - 0.7) / 0.3)
				var gain := clampf(t / 0.1, 0.0, 1.0) * clampf(1.0 - (t - 0.5) / 0.3, 0.0, 1.0) * 0.55
				sample = (fmod(t * freq, 1.0) * 2.0 - 1.0) * gain
			"enemyhit":
				var freq := lerpf(300.0, 100.0, clampf(t / 0.1, 0.0, 1.0))
				sample = sin(TAU * freq * t) * clampf(1.0 - t / 0.1, 0.0, 1.0) * 0.18
			"split":
				var freq := lerpf(440.0, 880.0, clampf(t / 0.1, 0.0, 1.0))
				sample = sign(sin(TAU * freq * t)) * clampf(1.0 - t / 0.2, 0.0, 1.0) * 0.35
			"laser":
				var freq := lerpf(1200.0, 100.0, clampf(t / 0.35, 0.0, 1.0))
				sample = sign(sin(TAU * freq * t)) * clampf(1.0 - t / 0.35, 0.0, 1.0) * 0.3
			"burn":
				var freq: float = 150.0 + sin(t * 80.0) * 40.0
				sample = (fmod(t * freq, 1.0) * 2.0 - 1.0) * clampf(1.0 - t / 0.2, 0.0, 1.0) * 0.25
			_:
				sample = sin(TAU * 440.0 * t) * clampf(1.0 - t / 0.2, 0.0, 1.0) * 0.2
		pb.push_frame(Vector2(sample, sample))

# ─── Ready / UI Build ─────────────────────────────────────────────────────────
func _ready() -> void:
	_build_ui()
	_show_menu()

func _build_ui() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "UILayer"
	add_child(ui_layer)

	# HUD top bar
	var hud := HBoxContainer.new()
	hud.name = "HUD"
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hud.offset_bottom = 36.0
	hud.alignment = BoxContainer.ALIGNMENT_CENTER
	ui_layer.add_child(hud)

	hp_label    = _make_hud_label(hud, "HP: ",    "100")
	level_label = _make_hud_label(hud, "LEVEL: ", "1/15")
	depth_label = _make_hud_label(hud, "DEPTH: ", "0m")
	score_label = _make_hud_label(hud, "SCORE: ", "0")

	# Status bar
	status_bar = HBoxContainer.new()
	status_bar.name = "StatusBar"
	status_bar.offset_top = 40.0
	status_bar.offset_bottom = 62.0
	status_bar.offset_right = float(W)
	status_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	ui_layer.add_child(status_bar)

	# Level message
	level_msg = Label.new()
	level_msg.name = "LevelMsg"
	level_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_msg.set_position(Vector2(float(W) / 2.0 - 150.0, float(H) / 2.0 - 40.0))
	level_msg.set_size(Vector2(300.0, 80.0))
	level_msg.modulate.a = 0.0
	level_msg.add_theme_font_size_override("font_size", 22)
	level_msg.add_theme_color_override("font_color", Color.YELLOW)
	ui_layer.add_child(level_msg)

	# Ability hint bottom
	ability_hint = Label.new()
	ability_hint.name = "AbilityHint"
	ability_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ability_hint.set_position(Vector2(0.0, float(H) - 28.0))
	ability_hint.set_size(Vector2(float(W), 22.0))
	ability_hint.add_theme_font_size_override("font_size", 10)
	ability_hint.add_theme_color_override("font_color", Color(1.0, 0.53, 0.0))
	ui_layer.add_child(ability_hint)

	# Overlay panel
	overlay = Control.new()
	overlay.name = "Overlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_layer.add_child(overlay)

	var bg_rect := ColorRect.new()
	bg_rect.color = Color(0.0, 0.0, 0.0, 0.88)
	bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(bg_rect)

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay.add_child(vbox)

	var title_lbl := Label.new()
	title_lbl.name = "Title"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 46)
	title_lbl.add_theme_color_override("font_color", Color.CYAN)
	vbox.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.name = "Sub"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 14)
	sub_lbl.add_theme_color_override("font_color", Color(1.0, 0.0, 1.0))
	vbox.add_child(sub_lbl)

	var desc_lbl := Label.new()
	desc_lbl.name = "Desc"
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.add_theme_font_size_override("font_size", 11)
	desc_lbl.add_theme_color_override("font_color", Color(0.67, 0.67, 0.67))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.custom_minimum_size = Vector2(520.0, 0.0)
	vbox.add_child(desc_lbl)

	var btn := Button.new()
	btn.name = "StartBtn"
	btn.custom_minimum_size = Vector2(200.0, 46.0)
	btn.add_theme_font_size_override("font_size", 16)
	btn.pressed.connect(_on_start_pressed)
	vbox.add_child(btn)

	overlay.visible = true

func _make_hud_label(parent: HBoxContainer, prefix: String, init_val: String) -> Label:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(140.0, 28.0)
	parent.add_child(panel)
	var hbox := HBoxContainer.new()
	panel.add_child(hbox)
	var lbl_pre := Label.new()
	lbl_pre.text = prefix
	lbl_pre.add_theme_font_size_override("font_size", 11)
	hbox.add_child(lbl_pre)
	var lbl_val := Label.new()
	lbl_val.text = init_val
	lbl_val.add_theme_font_size_override("font_size", 11)
	lbl_val.add_theme_color_override("font_color", Color.WHITE)
	hbox.add_child(lbl_val)
	return lbl_val

func _show_menu() -> void:
	overlay.visible = true
	var vbox: VBoxContainer = overlay.get_node("VBox")
	(vbox.get_node("Title") as Label).text = "DEEP DESCENT"
	(vbox.get_node("Sub") as Label).text = "— F A H H H —"
	(vbox.get_node("Desc") as Label).text = (
		"You are a lone diver descending into the abyss.\n"
		+ "15 LEVELS — each species has a DEADLY UNIQUE ABILITY:\n\n"
		+ "LV2 BARRACUDA — Ink Spray: inverts your controls\n"
		+ "LV3 MORAY EEL — Laser stuns + splits into 3 on death\n"
		+ "LV4 STINGRAY — Pulse wave: freezes your movement\n"
		+ "LV5 SHARK — Bullet charge dash straight at you\n"
		+ "LV7 ANGLERFISH — Lure: magnetically pulls you in\n"
		+ "LV8 VENT WORM — Acid pool: burns HP continuously\n"
		+ "LV10 ZOMBIE FISH — Reanimates with half HP once\n"
		+ "LV11 CRYSTAL DRAKE — Reflects your bullets back\n"
		+ "LV13 LAVA WYRM — Fire wall: massive damage zones\n"
		+ "LV15 VOID ENTITY — Curses + reverses your gravity\n\n"
		+ "WARNING: All enemies relentlessly hunt and kill you.\n\n"
		+ "WASD / Arrow Keys = Move    Space = Shoot"
	)
	(vbox.get_node("StartBtn") as Button).text = "DESCEND"

func _on_start_pressed() -> void:
	overlay.visible = false
	_init_game()

func _init_game() -> void:
	level = 0
	score = 0
	hp = 100.0
	depth = 0
	state = GameState.PLAYING
	keys = {}
	_start_level()

func _start_level() -> void:
	var ld: Dictionary = GameData.LEVEL_DATA[level]
	player = {
		"x": float(W) / 2.0 - 15.0, "y": 80.0,
		"w": 30.0, "h": 40.0,
		"vx": 0.0, "vy": 0.0,
		"shoot_cool": 0, "invincible": 0, "facing": 1
	}
	enemies.clear()
	bullets.clear()
	particles.clear()
	hazards.clear()
	status_effects.clear()
	camera_y = 0.0
	descending = false
	transitioning = false
	time_acc = 0.0
	_update_status_bar()

	bg_stars.clear()
	for _i in range(90):
		bg_stars.append({
			"x": randf() * float(W),
			"y": randf() * 2000.0,
			"s": randf() * 2.0 + 0.5,
			"a": randf()
		})

	for i in range(int(ld["count"])):
		_spawn_enemy(ld, i)

	_show_level_msg(str(ld["name"]) + "\n" + str(ld["species"]))
	ability_hint.text = str(ld["hint"])
	play_sound("fahhh")
	_update_ui()

func _get_enemy_size(shape: String) -> Dictionary:
	var sizes: Dictionary = {
		"jelly":  {"w": 36, "h": 28}, "fish":   {"w": 40, "h": 20},
		"eel":    {"w": 50, "h": 18}, "ray":    {"w": 48, "h": 22},
		"shark":  {"w": 52, "h": 24}, "squid":  {"w": 40, "h": 45},
		"angler": {"w": 44, "h": 36}, "worm":   {"w": 46, "h": 18},
		"zombie": {"w": 38, "h": 38}, "drake":  {"w": 44, "h": 36},
		"leech":  {"w": 34, "h": 30}, "wyrm":   {"w": 56, "h": 24},
		"horror": {"w": 52, "h": 52}, "void":   {"w": 60, "h": 60}
	}
	return sizes.get(shape, {"w": 38, "h": 30})

func _spawn_enemy(ld: Dictionary, idx: int, ox: Variant = null, oy: Variant = null, is_clone: bool = false) -> void:
	var sz: Dictionary = _get_enemy_size(str(ld["shape"]))
	var side: bool = randf() < 0.5
	var ex: float = float(ox) if ox != null else (randf() * 200.0 if side else float(W) - 200.0 + randf() * 200.0)
	var ey: float = float(oy) if oy != null else 200.0 + float(idx) * (1400.0 / float(ld["count"])) + randf() * 80.0
	var base_hp: int = int(ld["hp"])
	var clone_hp: int = int(ceil(float(base_hp) * 0.5))
	enemies.append({
		"x": ex, "y": ey,
		"w": float(sz["w"]), "h": float(sz["h"]),
		"hp": clone_hp if is_clone else base_hp,
		"max_hp": clone_hp if is_clone else base_hp,
		"vx": 0.0, "vy": 0.0,
		"shoot_cool": randf() * 120.0,
		"ability_cool": 100.0 + randf() * 120.0,
		"aggro_range": 340.0 + float(level) * 20.0,
		"shape": str(ld["shape"]),
		"color": ld["color"],
		"speed": float(ld["spd"]) + (0.3 if is_clone else 0.0),
		"dmg": float(ld["dmg"]),
		"score_val": int(ceil(float(ld["score"]) * 0.5)) if is_clone else int(ld["score"]),
		"wobble": randf() * TAU,
		"phase": randf() * TAU,
		"ability": str(ld["ability"]),
		"reanimated": is_clone,
		"swallow_count": 0,
		"charge_timer": 0,
		"charge_dir": Vector2.ZERO,
		"laser_active": 0,
		"laser_target": Vector2.ZERO,
		"has_laser_target": false,
		"scale": 0.65 if is_clone else 1.0,
	})

# ─── Status Effects ───────────────────────────────────────────────────────────
func _apply_status(key: String, dur: int, val: Variant = null) -> void:
	status_effects[key] = {"timer": dur, "value": val}
	_update_status_bar()

func _tick_statuses() -> void:
	var changed := false
	var to_remove: Array = []
	for k in status_effects:
		status_effects[k]["timer"] = int(status_effects[k]["timer"]) - 1
		if int(status_effects[k]["timer"]) <= 0:
			to_remove.append(k)
			changed = true
	for k in to_remove:
		status_effects.erase(k)
	if changed:
		_update_status_bar()

func _has(k: String) -> bool:
	return status_effects.has(k)

func _update_status_bar() -> void:
	if status_bar == null:
		return
	for child in status_bar.get_children():
		child.queue_free()
	var label_map: Dictionary = {
		"invert":     "CONTROLS INVERTED",
		"stunned":    "STUNNED",
		"frozen":     "MOVEMENT FROZEN",
		"burning":    "BURNING",
		"blinded":    "BLINDED",
		"pulled":     "BEING PULLED",
		"drained":    "HP DRAIN",
		"grabbed":    "GRABBED",
		"cursed":     "CURSED",
		"gravReverse":"GRAVITY REVERSED"
	}
	var color_map: Dictionary = {
		"invert":     Color.YELLOW,
		"stunned":    Color(0.5, 1.0, 1.0),
		"frozen":     Color(0.5, 1.0, 1.0),
		"burning":    Color(1.0, 0.5, 0.0),
		"blinded":    Color(0.5, 1.0, 1.0),
		"pulled":     Color.YELLOW,
		"drained":    Color(1.0, 0.5, 0.0),
		"grabbed":    Color(0.5, 1.0, 1.0),
		"cursed":     Color(1.0, 0.0, 1.0),
		"gravReverse":Color(1.0, 0.0, 1.0)
	}
	for k in status_effects:
		var lbl := Label.new()
		lbl.text = label_map.get(k, k.to_upper())
		var fcol: Color = color_map.get(k, Color.WHITE)
		lbl.add_theme_color_override("font_color", fcol)
		lbl.add_theme_font_size_override("font_size", 10)
		status_bar.add_child(lbl)

func _update_ui() -> void:
	if hp_label == null:
		return
	hp_label.text    = str(maxi(0, int(hp)))
	level_label.text = str(level + 1) + "/15"
	score_label.text = str(score)
	depth_label.text = str(depth) + "m"

func _show_level_msg(txt: String) -> void:
	if level_msg == null:
		return
	level_msg.text = txt
	level_msg.modulate.a = 1.0
	level_msg_timer = 2.6

func _show_overlay_result(is_win: bool) -> void:
	if overlay == null:
		return
	overlay.visible = true
	var vbox: VBoxContainer = overlay.get_node("VBox")
	var title := vbox.get_node("Title") as Label
	var sub   := vbox.get_node("Sub")   as Label
	var desc  := vbox.get_node("Desc")  as Label
	var btn   := vbox.get_node("StartBtn") as Button
	var ld: Dictionary = GameData.LEVEL_DATA[level]
	if is_win:
		title.text = "VICTORY"
		title.add_theme_color_override("font_color", Color(0.0, 1.0, 0.0))
		sub.text  = "YOU REACHED THE CORE"
		desc.text = "Final Score: %d\nDepth: %dm\n\nYou survived every species, every ability,\nevery ink spray, laser, acid pool and void curse." % [score, depth]
		btn.text  = "PLAY AGAIN"
	else:
		title.text = "DEAD"
		title.add_theme_color_override("font_color", Color(1.0, 0.27, 0.27))
		sub.text  = "CONSUMED BY THE DEEP"
		desc.text = "Level %d — %s\nScore: %d\nDepth: %dm" % [level + 1, str(ld["species"]), score, depth]
		btn.text  = "TRY AGAIN"

# ─── Input ────────────────────────────────────────────────────────────────────
func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ev := event as InputEventKey
		keys[ev.physical_keycode] = ev.pressed

func _is_key(codes: Array) -> bool:
	for c in codes:
		if keys.get(c, false):
			return true
	return false

# ─── Main Process ─────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	time_acc += delta

	if level_msg_timer > 0.0:
		level_msg_timer -= delta
		if level_msg != null:
			level_msg.modulate.a = clampf(level_msg_timer / 0.4, 0.0, 1.0)

	if state == GameState.PLAYING:
		_game_update()

	queue_redraw()

func _game_update() -> void:
	_tick_statuses()
	_update_player_movement()
	_update_enemies()
	_update_bullets()
	_check_collisions()
	_update_hazards()
	_update_particles()
	_check_goal()
	_update_ui()

func _update_particles() -> void:
	var alive: Array = []
	for p in particles:
		p["x"] = float(p["x"]) + float(p["vx"])
		p["y"] = float(p["y"]) + float(p["vy"])
		p["r"] = float(p["r"]) * 0.93
		p["life"] = float(p["life"]) - 1.0
		if float(p["life"]) > 0.0:
			alive.append(p)
	particles = alive

func _check_goal() -> void:
	if player.is_empty() or transitioning:
		return
	if float(player["y"]) >= GOAL_Y and not descending:
		descending = true
		transitioning = true
		if level >= 14:
			state = GameState.WIN
			play_sound("level")
			get_tree().create_timer(0.4).timeout.connect(func(): _show_overlay_result(true))
		else:
			level += 1
			play_sound("level")
			get_tree().create_timer(0.7).timeout.connect(func():
				transitioning = false
				_start_level()
			)

# ─── Player ───────────────────────────────────────────────────────────────────
func _update_player_movement() -> void:
	if player.is_empty():
		return

	var spd: float = 0.9 if _has("grabbed") else (0.0 if _has("frozen") else 3.5)
	var inv: bool = _has("invert")
	var grav: bool = _has("gravReverse")

	player["vx"] = 0.0

	if not _has("stunned") and not _has("frozen"):
		if _is_key([KEY_A, KEY_LEFT]):
			player["vx"] = spd if inv else -spd
			player["facing"] = 1 if inv else -1
		if _is_key([KEY_D, KEY_RIGHT]):
			player["vx"] = -spd if inv else spd
			player["facing"] = -1 if inv else 1
		if _is_key([KEY_W, KEY_UP]):
			player["vy"] = spd * 0.9 if grav else -spd * 0.9
		elif _is_key([KEY_S, KEY_DOWN]):
			player["vy"] = -spd * 0.9 if grav else spd * 0.9
		else:
			player["vy"] = float(player["vy"]) * 0.82
	else:
		player["vy"] = float(player["vy"]) * 0.85

	# Anglerfish pull
	if _has("pulled"):
		var src_val: Variant = status_effects["pulled"]["value"]
		if src_val != null:
			var src := src_val as Vector2
			var dx: float = src.x - float(player["x"])
			var dy: float = src.y - float(player["y"])
			var d: float = maxf(sqrt(dx * dx + dy * dy), 1.0)
			player["x"] = float(player["x"]) + dx / d * 2.8
			player["y"] = float(player["y"]) + dy / d * 2.8

	player["x"] = float(player["x"]) + float(player["vx"])
	player["y"] = float(player["y"]) + float(player["vy"])
	player["x"] = clampf(float(player["x"]), 0.0, float(W) - float(player["w"]))
	player["y"] = clampf(float(player["y"]), camera_y, camera_y + float(H) - float(player["h"]))

	var tc: float = float(player["y"]) - float(H) * 0.35
	camera_y += (tc - camera_y) * 0.1
	camera_y = maxf(0.0, camera_y)
	depth = int(camera_y / 10.0)

	player["shoot_cool"] = maxi(0, int(player["shoot_cool"]) - 1)
	player["invincible"]  = maxi(0, int(player["invincible"])  - 1)

	if _is_key([KEY_SPACE]) and int(player["shoot_cool"]) <= 0 and not _has("stunned"):
		var dir: int = -1 if _has("invert") else 1
		var facing: int = int(player["facing"])
		bullets.append({
			"x": float(player["x"]) + (float(player["w"]) if dir > 0 else 0.0),
			"y": float(player["y"]) + float(player["h"]) / 2.0,
			"vx": 12.0 * float(dir) * float(facing),
			"vy": 0.0,
			"owner": "player",
			"life": 45.0,
			"color": Color.CYAN,
			"dmg": 1.0,
			"type": "player_shot",
		})
		player["shoot_cool"] = 12
		play_sound("shoot")

# ─── Enemies ──────────────────────────────────────────────────────────────────
func _update_enemies() -> void:
	if player.is_empty():
		return
	var ld: Dictionary = GameData.LEVEL_DATA[level]
	var to_add: Array = []

	for e in enemies:
		if int(e["hp"]) <= 0:
			continue
		var dx: float = float(player["x"]) - float(e["x"])
		var dy: float = float(player["y"]) - float(e["y"])
		var dist: float = maxf(sqrt(dx * dx + dy * dy), 1.0)
		e["wobble"] = float(e["wobble"]) + 0.05

		if int(e["charge_timer"]) > 0:
			var cd := e["charge_dir"] as Vector2
			e["x"] = float(e["x"]) + cd.x * 13.0
			e["y"] = float(e["y"]) + cd.y * 13.0
			e["x"] = clampf(float(e["x"]), 0.0, float(W) - float(e["w"]))
			e["charge_timer"] = int(e["charge_timer"]) - 1
			_spawn_particles(float(e["x"]) + float(e["w"]) / 2.0, float(e["y"]) + float(e["h"]) / 2.0, e["color"] as Color, 2)
		elif dist < float(e["aggro_range"]):
			var sp2: float = float(e["speed"]) + float(level) * 0.08
			e["vx"] = dx / dist * sp2 * (0.8 + sin(float(e["wobble"])) * 0.3)
			e["vy"] = dy / dist * sp2 * (0.8 + cos(float(e["wobble"])) * 0.3)
		else:
			e["vx"] = float(e["vx"]) * 0.95
			e["vy"] = float(e["vy"]) * 0.95

		if int(e["charge_timer"]) <= 0:
			e["x"] = float(e["x"]) + float(e["vx"])
			e["y"] = float(e["y"]) + float(e["vy"])
			e["x"] = clampf(float(e["x"]), 0.0, float(W) - float(e["w"]))

		e["shoot_cool"] = float(e["shoot_cool"]) - 1.0
		if float(e["shoot_cool"]) <= 0.0 and dist < float(e["aggro_range"]) * 0.85:
			var bs: float = 4.0 + float(level) * 0.15
			var bt: String = "enemy_normal"
			match str(e["ability"]):
				"invert":      bt = "spray"
				"laser_split": bt = "laser_shot"
				"void_curse":  bt = "void_bolt"
				"freeze":      bt = "freeze"
				"ink_blind":   bt = "ink_blind"
			bullets.append({
				"x": float(e["x"]) + float(e["w"]) / 2.0,
				"y": float(e["y"]) + float(e["h"]) / 2.0,
				"vx": dx / dist * bs,
				"vy": dy / dist * bs,
				"owner": "enemy",
				"color": e["color"],
				"dmg": float(e["dmg"]),
				"life": 90.0,
				"type": bt,
				"ability": str(e["ability"])
			})
			e["shoot_cool"] = 32.0 + randf() * 38.0

		e["ability_cool"] = float(e["ability_cool"]) - 1.0
		if float(e["ability_cool"]) <= 0.0 and dist < float(e["aggro_range"]):
			_do_ability(e, dx, dy, dist, ld, to_add)
			e["ability_cool"] = 160.0 + randf() * 120.0

	for ne in to_add:
		enemies.append(ne)

func _do_ability(e: Dictionary, dx: float, dy: float, dist: float, ld: Dictionary, _to_add: Array) -> void:
	var ex: float = float(e["x"]) + float(e["w"]) / 2.0
	var ey: float = float(e["y"]) + float(e["h"]) / 2.0
	var px: float = float(player["x"]) + float(player["w"]) / 2.0
	var py: float = float(player["y"]) + float(player["h"]) / 2.0

	match str(e["ability"]):
		"invert":
			for s in range(-2, 3):
				var a: float = atan2(dy, dx) + float(s) * 0.28
				bullets.append({
					"x": ex, "y": ey,
					"vx": cos(a) * 5.5, "vy": sin(a) * 5.5,
					"owner": "enemy", "color": Color(0.53, 0.27, 0.0),
					"dmg": float(e["dmg"]) * 0.4, "life": 75.0, "type": "spray", "ability": "invert"
				})
			_spawn_particles(ex, ey, Color(0.53, 0.27, 0.0), 16)

		"laser_split":
			e["laser_active"] = 40
			e["laser_target"] = Vector2(px, py)
			e["has_laser_target"] = true
			_apply_status("stunned", 100)
			_spawn_particles(px, py, Color(0.0, 1.0, 0.67), 20)
			play_sound("laser")

		"freeze":
			for ai in range(8):
				var ang: float = float(ai) * TAU / 8.0
				bullets.append({
					"x": ex, "y": ey,
					"vx": cos(ang) * 4.0, "vy": sin(ang) * 4.0,
					"owner": "enemy", "color": Color(0.53, 0.80, 1.0),
					"dmg": float(e["dmg"]) * 0.25, "life": 65.0, "type": "freeze", "ability": "freeze"
				})

		"charge":
			e["charge_timer"] = 18
			e["charge_dir"] = Vector2(dx / dist, dy / dist)
			_spawn_particles(ex, ey, e["color"] as Color, 12)

		"ink_blind":
			bullets.append({
				"x": ex, "y": ey,
				"vx": dx / dist * 7.5, "vy": dy / dist * 7.5,
				"owner": "enemy", "color": Color(0.13, 0.0, 0.27),
				"dmg": float(e["dmg"]), "life": 60.0, "type": "ink_blind", "ability": "ink_blind"
			})

		"pull":
			_apply_status("pulled", 130, Vector2(ex, ey))
			_spawn_particles(ex, ey, Color(1.0, 0.53, 0.0), 12)

		"acid":
			hazards.append({
				"type": "acid", "x": ex, "y": float(e["y"]) + float(e["h"]) + 10.0,
				"r": 55.0, "life": 220.0, "max_life": 220.0, "dmg": 0.07
			})
			_spawn_particles(ex, ey, Color(0.4, 1.0, 0.13), 14)
			play_sound("burn")

		"swallow":
			e["swallow_count"] = int(e.get("swallow_count", 0)) + 1
			e["speed"] = minf(float(e["speed"]) + 0.25, 5.5)
			var new_hp: float = minf(float(e["hp"]) + 3.0, float(e.get("max_hp", e["hp"])) + 8.0)
			e["hp"] = int(new_hp)
			e["max_hp"] = maxi(int(e.get("max_hp", e["hp"])), e["hp"])
			_spawn_particles(ex, ey, e["color"] as Color, 10)

		"drain":
			if dist < 130.0 and int(player["invincible"]) <= 0:
				hp -= 14.0
				player["invincible"] = 12
				_spawn_particles(px, py, Color(1.0, 0.0, 0.67), 10)
				_apply_status("drained", 70)
				play_sound("hit")
				_update_ui()
				_check_player_death()

		"firewall":
			hazards.append({
				"type": "firewall", "x": ex, "y": ey,
				"r": 90.0, "life": 160.0, "max_life": 160.0, "dmg": 0.38
			})
			_spawn_particles(ex, ey, Color(1.0, 0.27, 0.0), 22)

		"tentacle_grab":
			_apply_status("grabbed", 120)
			_spawn_particles(px, py, Color(1.0, 0.0, 1.0), 18)

		"void_curse":
			_apply_status("cursed", 200)
			_apply_status("gravReverse", 160)
			_spawn_particles(px, py, Color.WHITE, 28)

# ─── Bullets ──────────────────────────────────────────────────────────────────
func _update_bullets() -> void:
	var alive: Array = []
	for b in bullets:
		b["x"] = float(b["x"]) + float(b["vx"])
		b["y"] = float(b["y"]) + float(b["vy"])
		b["life"] = float(b["life"]) - 1.0
		if float(b["life"]) > 0.0 \
		and float(b["x"]) > -40.0 and float(b["x"]) < float(W) + 40.0 \
		and float(b["y"]) > camera_y - 200.0 and float(b["y"]) < camera_y + float(H) + 200.0:
			alive.append(b)
	bullets = alive

# ─── Collisions ───────────────────────────────────────────────────────────────
func _check_collisions() -> void:
	if player.is_empty():
		return
	var ld: Dictionary = GameData.LEVEL_DATA[level]

	# Player bullets → enemies
	for b in bullets:
		if str(b["owner"]) != "player":
			continue
		if float(b["life"]) <= 0.0:
			continue
		var bx: float = float(b["x"])
		var by: float = float(b["y"])
		for e in enemies:
			if int(e["hp"]) <= 0:
				continue
			if bx > float(e["x"]) and bx < float(e["x"]) + float(e["w"]) \
			and by > float(e["y"]) and by < float(e["y"]) + float(e["h"]):
				if str(e["ability"]) == "crystal":
					b["vx"] = float(b["vx"]) * -1.1
					b["vy"] = float(b["vy"]) * (randf() - 0.5)
					b["owner"] = "reflected"
					b["color"] = e["color"]
					b["dmg"] = float(e["dmg"])
					b["life"] = 50.0
					_spawn_particles(bx, by, e["color"] as Color, 8)
					break
				e["hp"] = int(e["hp"]) - 1
				b["life"] = 0.0
				_spawn_particles(bx, by, e["color"] as Color, 6)
				play_sound("enemyhit")
				if int(e["hp"]) <= 0:
					_spawn_particles(float(e["x"]) + float(e["w"]) / 2.0, float(e["y"]) + float(e["h"]) / 2.0, e["color"] as Color, 26)
					score += int(e["score_val"])
					play_sound("fahhh")
					if str(e["ability"]) == "laser_split" and not bool(e.get("reanimated", false)):
						for s in range(3):
							_spawn_enemy(ld, 0, float(e["x"]) + float(s - 1) * 35.0, float(e["y"]) + (randf() - 0.5) * 25.0, true)
						play_sound("split")
					if str(e["ability"]) == "reanimate" and not bool(e.get("reanimated", false)):
						var ne: Dictionary = e.duplicate()
						ne["hp"] = int(ceil(float(e["max_hp"]) / 2.0))
						ne["max_hp"] = ne["hp"]
						ne["reanimated"] = true
						ne["color"] = Color(0.53, 1.0, 0.53)
						enemies.append(ne)
						_spawn_particles(float(e["x"]) + float(e["w"]) / 2.0, float(e["y"]) + float(e["h"]) / 2.0, Color(0.53, 1.0, 0.53), 18)
					e["hp"] = -999
					_update_ui()
				break

	# Remove dead enemies
	var alive_e: Array = []
	for e in enemies:
		if int(e["hp"]) > 0:
			alive_e.append(e)
	enemies = alive_e

	# Reflected → player
	if int(player["invincible"]) <= 0:
		for b in bullets:
			if str(b["owner"]) != "reflected":
				continue
			if float(b["life"]) <= 0.0:
				continue
			var bx: float = float(b["x"])
			var by: float = float(b["y"])
			if bx > float(player["x"]) and bx < float(player["x"]) + float(player["w"]) \
			and by > float(player["y"]) and by < float(player["y"]) + float(player["h"]):
				b["life"] = 0.0
				hp -= float(b.get("dmg", 22.0))
				player["invincible"] = 55
				_spawn_particles(float(player["x"]) + float(player["w"]) / 2.0, float(player["y"]) + float(player["h"]) / 2.0, Color.CYAN, 12)
				play_sound("hit")
				_check_player_death()

	# Enemy bullets → player
	if int(player["invincible"]) <= 0:
		for b in bullets:
			if str(b["owner"]) != "enemy":
				continue
			if float(b["life"]) <= 0.0:
				continue
			var bx: float = float(b["x"])
			var by: float = float(b["y"])
			if bx > float(player["x"]) and bx < float(player["x"]) + float(player["w"]) \
			and by > float(player["y"]) and by < float(player["y"]) + float(player["h"]):
				b["life"] = 0.0
				hp -= float(b.get("dmg", 15.0))
				player["invincible"] = 55
				_spawn_particles(float(player["x"]) + float(player["w"]) / 2.0, float(player["y"]) + float(player["h"]) / 2.0, Color(1.0, 0.27, 0.27), 12)
				play_sound("hit")
				_update_ui()
				match str(b.get("type", "")):
					"spray":     _apply_status("invert", 240)
					"laser_shot": _apply_status("stunned", 110)
					"freeze":    _apply_status("frozen", 110)
					"ink_blind": _apply_status("blinded", 110)
					"void_bolt":
						_apply_status("cursed", 220)
						_apply_status("gravReverse", 180)
				_check_player_death()

		# Melee
		for e in enemies:
			if int(e["hp"]) <= 0:
				continue
			if float(player["x"]) < float(e["x"]) + float(e["w"]) \
			and float(player["x"]) + float(player["w"]) > float(e["x"]) \
			and float(player["y"]) < float(e["y"]) + float(e["h"]) \
			and float(player["y"]) + float(player["h"]) > float(e["y"]):
				hp -= float(e["dmg"]) * 0.06
				player["invincible"] = 20
				_spawn_particles(float(player["x"]) + float(player["w"]) / 2.0, float(player["y"]) + float(player["h"]) / 2.0, Color(1.0, 0.4, 0.4), 5)
				play_sound("hit")
				_update_ui()
				_check_player_death()

func _check_player_death() -> void:
	if hp <= 0.0 and state == GameState.PLAYING:
		hp = 0.0
		_update_ui()
		play_sound("death")
		state = GameState.DEAD
		get_tree().create_timer(0.4).timeout.connect(func(): _show_overlay_result(false))

# ─── Hazards ──────────────────────────────────────────────────────────────────
func _update_hazards() -> void:
	if player.is_empty():
		return
	var px: float = float(player["x"]) + float(player["w"]) / 2.0
	var py: float = float(player["y"]) + float(player["h"]) / 2.0
	var alive: Array = []
	for hz in hazards:
		hz["life"] = float(hz["life"]) - 1.0
		var dx: float = px - float(hz["x"])
		var dy: float = py - float(hz["y"])
		var dist: float = sqrt(dx * dx + dy * dy)
		if str(hz["type"]) == "acid" and dist < float(hz["r"]):
			hp -= float(hz["dmg"])
			_apply_status("burning", 45)
			_update_ui()
			if randf() < 0.08:
				play_sound("burn")
			_check_player_death()
		elif str(hz["type"]) == "firewall" and absf(dx) < float(hz["r"]) and py > float(hz["y"]) - 70.0 and py < float(hz["y"]) + 70.0:
			hp -= float(hz["dmg"])
			_apply_status("burning", 45)
			_update_ui()
			_check_player_death()
		if float(hz["life"]) > 0.0:
			alive.append(hz)
	hazards = alive

func _spawn_particles(x: float, y: float, color: Color, n: int) -> void:
	for _i in range(n):
		particles.append({
			"x": x, "y": y,
			"vx": (randf() - 0.5) * 6.0,
			"vy": (randf() - 0.5) * 6.0,
			"r":  randf() * 5.0 + 2.0,
			"color": color,
			"life":     28.0 + randf() * 22.0,
			"max_life": 50.0
		})

# ─── Drawing ──────────────────────────────────────────────────────────────────
func _draw() -> void:
	if state == GameState.MENU:
		return
	if level < 0 or level >= GameData.LEVEL_DATA.size():
		return
	var ld: Dictionary = GameData.LEVEL_DATA[level]
	_draw_bg(ld)
	_draw_goal()
	_draw_hazards_gfx()
	_draw_particles_gfx()
	_draw_enemies_gfx()
	_draw_bullets_gfx()
	if not player.is_empty():
		_draw_player()

func _draw_bg(ld: Dictionary) -> void:
	for i in range(H):
		var t: float = float(i) / float(H)
		var col: Color = (ld["bg_top"] as Color).lerp(ld["bg_bot"] as Color, t)
		draw_line(Vector2(0.0, float(i)), Vector2(float(W), float(i)), col, 1.0)
	for s in bg_stars:
		var sy: float = fmod(float(s["y"]) - camera_y, 2000.0)
		if sy < 0.0:
			sy += 2000.0
		sy -= 200.0
		if sy > -10.0 and sy < float(H) + 10.0:
			draw_circle(Vector2(float(s["x"]), sy), float(s["s"]), Color(0.39, 0.78, 1.0, float(s["a"]) * 0.35))
	if _has("blinded"):
		var al: float = minf(1.0, float(status_effects["blinded"]["timer"]) / 20.0) * 0.88
		draw_rect(Rect2(0.0, 0.0, float(W), float(H)), Color(0.0, 0.0, 0.0, al))

func _draw_goal() -> void:
	var gy: float = GOAL_Y - camera_y
	if gy > float(H) + 20.0 or gy < -20.0:
		return
	var alpha: float = 0.7 + sin(time_acc * 3.0) * 0.3
	draw_line(Vector2(0.0, gy), Vector2(float(W), gy), Color(0.0, 1.0, 0.53, alpha), 3.0)
	if gy < float(H):
		draw_rect(Rect2(0.0, gy, float(W), float(H) - gy), Color(0.0, 1.0, 0.53, 0.06))

func _draw_hazards_gfx() -> void:
	for hz in hazards:
		var sy: float = float(hz["y"]) - camera_y
		if sy < -100.0 or sy > float(H) + 100.0:
			continue
		var alpha: float = float(hz["life"]) / float(hz["max_life"]) * 0.55
		if str(hz["type"]) == "acid":
			var r: float = float(hz["r"])
			_draw_filled_ellipse(float(hz["x"]), sy, r, r * 0.38, Color(0.27, 1.0, 0.13, alpha))
		elif str(hz["type"]) == "firewall":
			draw_rect(Rect2(float(hz["x"]) - float(hz["r"]), sy - 60.0, float(hz["r"]) * 2.0, 120.0), Color(1.0, 0.2, 0.0, alpha * 0.3))

func _draw_filled_ellipse(cx: float, cy: float, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(33):
		var a: float = float(i) / 32.0 * TAU
		pts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	draw_colored_polygon(pts, color)

func _draw_particles_gfx() -> void:
	for p in particles:
		var sy: float = float(p["y"]) - camera_y
		var alpha: float = float(p["life"]) / float(p["max_life"])
		var c := p["color"] as Color
		draw_circle(Vector2(float(p["x"]), sy), maxf(float(p["r"]), 0.5), Color(c.r, c.g, c.b, alpha))

func _draw_enemies_gfx() -> void:
	for e in enemies:
		if int(e["hp"]) <= 0:
			continue
		var sy: float = float(e["y"]) - camera_y
		if sy < -100.0 or sy > float(H) + 100.0:
			continue

		# HP bar
		var bw: float = float(e["w"]) + 10.0
		var bar_x: float = float(e["x"]) + float(e["w"]) / 2.0 - bw / 2.0
		var bar_y: float = sy - float(e["h"]) / 2.0 - 8.0
		draw_rect(Rect2(bar_x, bar_y, bw, 5.0), Color(0.2, 0.0, 0.0))
		var hp_frac: float = clampf(float(e["hp"]) / float(e["max_hp"]), 0.0, 1.0)
		if hp_frac > 0.0:
			draw_rect(Rect2(bar_x, bar_y, bw * hp_frac, 5.0), Color.RED)

		# Laser beam
		if int(e["laser_active"]) > 0 and bool(e.get("has_laser_target", false)):
			var lx: float = float(e["x"]) + float(e["w"]) / 2.0
			var ly: float = sy + float(e["h"]) / 2.0
			var lt := e["laser_target"] as Vector2
			var lty: float = lt.y - camera_y
			var la: float = float(e["laser_active"]) / 40.0
			draw_line(Vector2(lx, ly), Vector2(lt.x, lty), Color(0.0, 1.0, 0.67, la), 5.0)
			e["laser_active"] = int(e["laser_active"]) - 1

		_draw_enemy_shape(e, time_acc, sy)

func _draw_enemy_shape(e: Dictionary, t: float, sy: float) -> void:
	var c := e["color"] as Color
	var hw: float = float(e["w"]) / 2.0
	var hh: float = float(e["h"]) / 2.0
	var cx: float = float(e["x"]) + hw
	var cy: float = sy + hh
	var sc: float = float(e.get("scale", 1.0))

	match str(e["shape"]):
		"jelly":
			var pts := PackedVector2Array()
			for i in range(17):
				var a: float = float(i) / 16.0 * PI
				pts.append(Vector2(cx + cos(a + PI) * hw * sc, cy - hh * 0.3 * sc + sin(a) * hh * 0.8 * sc))
			draw_colored_polygon(pts, Color(c.r, c.g, c.b, 0.33))
			draw_polyline(pts, c, 2.0)
			for i in range(-2, 3):
				var fi := float(i)
				var tx: float = cx + fi * hw * 0.4 * sc
				var ty: float = cy + hh * 0.4 * sc
				var bx2: float = cx + (fi * hw * 0.4 + sin(t * 4.0 + fi) * 10.0) * sc
				var by2: float = cy + hh * 1.6 * sc
				draw_line(Vector2(tx, ty), Vector2(bx2, by2), Color(c.r, c.g, c.b, 0.6), 1.5)

		"fish", "zombie":
			var fill_c: Color = Color(0.0, 0.67, 0.0, 0.8) if str(e["shape"]) == "zombie" else Color(c.r, c.g, c.b, 0.53)
			_draw_ellipse_outline(cx, cy, hw * sc, hh * sc, fill_c, c, 2.0)
			var tail := PackedVector2Array([
				Vector2(cx - hw * sc, cy),
				Vector2(cx - hw * sc - 12.0 * sc, cy - hh * 1.2 * sc),
				Vector2(cx - hw * sc - 12.0 * sc, cy + hh * 1.2 * sc)
			])
			draw_colored_polygon(tail, c)
			draw_circle(Vector2(cx + hw * 0.4 * sc, cy - hh * 0.2 * sc), 4.0 * sc, Color.WHITE)
			var eye_c: Color = Color(0.0, 1.0, 0.0) if str(e["shape"]) == "zombie" else Color.BLACK
			draw_circle(Vector2(cx + hw * 0.4 * sc, cy - hh * 0.2 * sc), 2.0 * sc, eye_c)

		"eel", "worm":
			var prev := Vector2.ZERO
			var first := true
			for i in range(7):
				var fi := float(i)
				var epx: float = cx - hw * sc + fi * (float(e["w"]) / 3.0) * sc
				var epy: float = cy + sin(t * 3.0 + fi * 0.8 + float(e["phase"])) * hh * 0.6 * sc
				if not first:
					draw_line(prev, Vector2(epx, epy), c, float(e["h"]) * sc)
				prev = Vector2(epx, epy)
				first = false
			var hx: float = cx + hw * sc
			var hy: float = cy + sin(t * 3.0 + float(e["phase"])) * hh * 0.4 * sc
			draw_circle(Vector2(hx, hy), hh * 0.7 * sc, c)
			if str(e["ability"]) == "laser_split":
				draw_circle(Vector2(hx + 3.0 * sc, hy), 5.0 * sc, Color(0.0, 1.0, 0.67))

		"ray":
			_draw_ellipse_outline(cx, cy, hw * sc, hh * 0.5 * sc, Color(c.r, c.g, c.b, 0.33), c, 2.0)
			var wing_l := PackedVector2Array([
				Vector2(cx, cy - hh * 0.3 * sc),
				Vector2(cx - hw * 1.5 * sc, cy),
				Vector2(cx, cy + hh * 0.3 * sc)
			])
			var wing_r := PackedVector2Array([
				Vector2(cx, cy - hh * 0.3 * sc),
				Vector2(cx + hw * 1.5 * sc, cy),
				Vector2(cx, cy + hh * 0.3 * sc)
			])
			draw_colored_polygon(wing_l, Color(c.r, c.g, c.b, 0.33))
			draw_colored_polygon(wing_r, Color(c.r, c.g, c.b, 0.33))
			draw_polyline(wing_l, c, 2.0)
			draw_polyline(wing_r, c, 2.0)

		"shark":
			var body_c: Color = Color(c.r, c.g, c.b, 0.8 if int(e["charge_timer"]) > 0 else 0.4)
			_draw_ellipse_outline(cx, cy, hw * sc, hh * sc, body_c, c, 2.0)
			var fin := PackedVector2Array([
				Vector2(cx - hw * 0.1 * sc, cy - hh * 0.3 * sc),
				Vector2(cx + hw * 0.2 * sc, cy - hh * 1.6 * sc),
				Vector2(cx + hw * 0.5 * sc, cy - hh * 0.3 * sc)
			])
			draw_colored_polygon(fin, c)
			if int(e["charge_timer"]) > 0:
				draw_circle(Vector2(cx + hw * 0.5 * sc, cy - hh * 0.2 * sc), 5.0 * sc, Color.RED)

		"squid":
			_draw_ellipse_outline(cx, cy - hh * 0.3 * sc, hw * 0.7 * sc, hh * 0.7 * sc, Color(c.r, c.g, c.b, 0.4), c, 2.0)
			for i in range(8):
				var a: float = float(i) * PI / 4.0
				var tend_x: float = cx + cos(a) * hw * 0.8 * sc
				var tend_y: float = cy + hh + sin(a) * hh * 0.5 * sc
				draw_line(Vector2(cx, cy + hh * 0.3 * sc), Vector2(tend_x, tend_y), c, 2.0)

		"angler":
			draw_circle(Vector2(cx, cy), hw * 0.9 * sc, Color(c.r, c.g, c.b, 0.27))
			draw_arc(Vector2(cx, cy), hw * 0.9 * sc, 0.0, TAU, 32, c, 2.0)
			draw_line(Vector2(cx, cy - hh * sc), Vector2(cx + hw * 0.5 * sc, cy - hh * 0.8 * sc), c, 2.0)
			var lr: float = maxf(6.0 + sin(t * 5.0) * 3.0, 1.0)
			draw_circle(Vector2(cx + hw * 0.5 * sc, cy - hh * 0.8 * sc), lr * sc, Color(1.0, 1.0, 0.0))
			for i in range(-3, 4):
				var fi := float(i)
				draw_rect(Rect2(cx + fi * hw * 0.3 * sc - 2.0 * sc, cy + hh * 0.2 * sc, 4.0 * sc, hh * 0.4 * sc), Color.WHITE)

		"drake":
			_draw_ellipse_outline(cx, cy, hw * sc, hh * sc, Color(c.r, c.g, c.b, 0.33), c, 2.0)
			draw_arc(Vector2(cx, cy), hw * (1.3 + sin(t * 2.0) * 0.05) * sc, 0.0, TAU, 32, Color(c.r, c.g, c.b, 0.53), 2.0)
			for i in range(6):
				var a: float = float(i) * PI / 3.0 + t * 0.5
				var dx2: float = cx + cos(a) * hw * 0.8 * sc
				var dy2: float = cy + sin(a) * hh * 0.8 * sc
				var crystal_pts := PackedVector2Array([
					Vector2(dx2, dy2 - 9.0 * sc),
					Vector2(dx2 - 5.0 * sc, dy2 + 5.0 * sc),
					Vector2(dx2 + 5.0 * sc, dy2 + 5.0 * sc)
				])
				draw_colored_polygon(crystal_pts, Color(c.r, c.g, c.b, 0.67))

		"leech":
			draw_circle(Vector2(cx, cy), hw * 0.9 * sc, Color(c.r, c.g, c.b, 0.33))
			draw_arc(Vector2(cx, cy), hw * 0.9 * sc, 0.0, TAU, 32, c, 2.0)
			var rr: float = hw * 0.3 * sc
			var rr_limit: float = hw * 0.9 * sc
			while rr < rr_limit:
				draw_arc(Vector2(cx, cy), rr, 0.0, TAU, 32, c, 1.0)
				rr += maxf(8.0 * sc, 1.0)
			draw_circle(Vector2(cx, cy), (hw * 1.5 + absf(sin(t * 4.0)) * 18.0) * sc, Color(c.r, c.g, c.b, 0.1))

		"wyrm":
			var prev2 := Vector2.ZERO
			var first2 := true
			for i in range(9):
				var fi := float(i)
				var epx2: float = cx - hw * sc + fi * (float(e["w"]) / 4.0) * sc
				var epy2: float = cy + sin(t * 4.0 + fi * 0.7) * hh * 0.8 * sc
				if not first2:
					draw_line(prev2, Vector2(epx2, epy2), c, float(e["h"]) * 0.8 * sc)
				prev2 = Vector2(epx2, epy2)
				first2 = false
			draw_circle(Vector2(cx + hw * sc, cy + sin(t * 4.0) * hh * 0.8 * sc), hh * 0.9 * sc, c)

		"horror":
			for i in range(12):
				var a: float = float(i) * PI / 6.0 + t * 0.3
				var tx2: float = cx + cos(a) * hw * 1.8 * sc
				var ty2: float = cy + sin(a) * hh * 1.8 * sc
				draw_line(Vector2(cx, cy), Vector2(tx2, ty2), Color(c.r, c.g, c.b, 0.67), 4.0)
			draw_circle(Vector2(cx, cy), hw * 0.7 * sc, Color(c.r, c.g, c.b, 0.2))
			draw_arc(Vector2(cx, cy), hw * 0.7 * sc, 0.0, TAU, 32, c, 3.0)
			draw_circle(Vector2(cx, cy), (10.0 + sin(t * 6.0) * 3.0) * sc, Color.RED)

		"void":
			var void_pts := PackedVector2Array()
			for i in range(33):
				var a: float = float(i) / 32.0 * TAU
				void_pts.append(Vector2(cx + cos(a) * hw * sc, cy + sin(a) * hh * sc))
			draw_colored_polygon(void_pts, Color(1.0, 1.0, 1.0, 0.8))
			for ring in range(4):
				var rot: float = t * (1.0 if ring % 2 == 0 else -1.0) * (0.5 + float(ring) * 0.2)
				var rx2: float = hw * (0.5 + float(ring) * 0.15) * sc
				var ry2: float = hh * (0.3 + float(ring) * 0.12) * sc
				var ring_pts := PackedVector2Array()
				for i in range(33):
					var a: float = float(i) / 32.0 * TAU + rot
					ring_pts.append(Vector2(cx + cos(a) * rx2, cy + sin(a) * ry2))
				draw_polyline(ring_pts, c, 2.0)
			for i in range(5):
				var a: float = float(i) * TAU / 5.0 + t
				draw_circle(Vector2(cx + cos(a) * hw * 0.4 * sc, cy + sin(a) * hh * 0.4 * sc), 5.0 * sc, Color.RED)

func _draw_ellipse_outline(cx: float, cy: float, rx: float, ry: float, fill_c: Color, stroke_c: Color, lw: float) -> void:
	var pts := PackedVector2Array()
	for i in range(33):
		var a: float = float(i) / 32.0 * TAU
		pts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	draw_colored_polygon(pts, fill_c)
	draw_polyline(pts, stroke_c, lw)

func _draw_player() -> void:
	var p := player
	var sy: float = float(p["y"]) - camera_y
	if sy < -60.0 or sy > float(H) + 60.0:
		return
	# Blink when invincible
	if int(p["invincible"]) > 0 and (int(p["invincible"]) / 4) % 2 == 1:
		return

	var px: float = float(p["x"]) + float(p["w"]) / 2.0
	var mid_y: float = sy + float(p["h"]) / 2.0

	# Body
	draw_rect(Rect2(px - 12.0, mid_y - 18.0, 24.0, 28.0), Color(0.13, 0.4, 0.67))
	# Helmet
	draw_circle(Vector2(px, mid_y - 14.0), 11.0, Color(0.53, 0.80, 1.0))
	draw_arc(Vector2(px, mid_y - 14.0), 11.0, 0.0, TAU, 32, Color(0.27, 0.60, 0.87), 2.0)
	# Visor glint
	draw_circle(Vector2(px + 2.0, mid_y - 14.0), 7.0, Color(1.0, 1.0, 1.0, 0.27))
	# Gun (facing right = 1, left = -1)
	var gun_dir: int = int(p["facing"])
	var gun_x: float = px + float(gun_dir) * 10.0 + (0.0 if gun_dir > 0 else -6.0)
	draw_rect(Rect2(gun_x, mid_y - 14.0, 6.0, 20.0), Color(0.67, 0.67, 0.67))
	# Legs
	draw_rect(Rect2(px - 10.0, mid_y + 10.0, 8.0, 12.0), Color(0.10, 0.27, 0.53))
	draw_rect(Rect2(px + 2.0,  mid_y + 10.0, 8.0, 12.0), Color(0.10, 0.27, 0.53))
	# Fins
	draw_rect(Rect2(px - 14.0, mid_y + 16.0, 5.0, 6.0), Color(1.0, 0.53, 0.0))
	draw_rect(Rect2(px + 9.0,  mid_y + 16.0, 5.0, 6.0), Color(1.0, 0.53, 0.0))
	# Harpoon barrel
	var barrel_w: float = float(gun_dir) * 18.0
	if absf(barrel_w) > 0.0:
		draw_rect(Rect2(px + float(gun_dir) * 10.0, mid_y - 4.0, barrel_w, 6.0), Color(0.80, 0.27, 0.0))

func _draw_bullets_gfx() -> void:
	for b in bullets:
		var bx: float = float(b["x"])
		var sy: float = float(b["y"]) - camera_y
		match str(b.get("type", "enemy_normal")):
			"spray":
				draw_circle(Vector2(bx, sy), 5.0, Color(0.27, 0.07, 0.0))
			"laser_shot":
				draw_line(Vector2(bx, sy), Vector2(bx - float(b["vx"]) * 5.0, sy - float(b["vy"]) * 5.0), Color(0.0, 1.0, 0.67), 3.0)
			"void_bolt":
				draw_circle(Vector2(bx, sy), 7.0, Color.WHITE)
				draw_circle(Vector2(bx, sy), 4.0, Color(1.0, 0.0, 1.0))
			"freeze":
				draw_circle(Vector2(bx, sy), 5.0, Color(0.67, 0.93, 1.0))
			"ink_blind":
				draw_circle(Vector2(bx, sy), 7.0, Color(0.13, 0.0, 0.2))
			"player_shot":
				draw_circle(Vector2(bx, sy), 5.0, Color.CYAN)
			_:
				if str(b.get("owner", "")) == "reflected":
					draw_circle(Vector2(bx, sy), 5.0, Color.CYAN)
					draw_arc(Vector2(bx, sy), 7.0, 0.0, TAU, 16, Color.RED, 2.0)
				elif str(b.get("owner", "")) == "player":
					draw_circle(Vector2(bx, sy), 5.0, Color.CYAN)
				else:
					var col: Color = b.get("color", Color(1.0, 0.27, 0.27))
					draw_circle(Vector2(bx, sy), 4.0, col)
