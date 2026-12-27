extends Node2D
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Mode Lindungi Tower: satu tower ber-HP di tengah, musuh datang bergelombang
## menuju tower. Pemain bergerak bebas kiri/kanan/atas/bawah (analog) di lantai arena.

const FighterScript = preload("res://scripts/fighter.gd")
const HudScript = preload("res://scripts/hud.gd")
const Game = preload("res://scripts/game.gd")
const TowerScript = preload("res://modes/tower/tower.gd")
const AnimIconScript = preload("res://scripts/anim_icon.gd")
const CardView = preload("res://scripts/card_view.gd")

const MAP_PATH := "res://modes/tower/images/map.png"
const POTION_HP_FRAC := 0.4        # satu potion HP memulihkan 40% HP maks
const POTION_CH_FRAC := 0.5        # satu potion chakra memulihkan 50% chakra maks
const POTION_HP_BELOW := 0.4       # dipakai otomatis saat HP di bawah 40%
const POTION_CH_BELOW := 0.2       # dipakai otomatis saat chakra di bawah 20%
const ArenaScript = preload("res://modes/tower/arena_root.gd")
const MAP2_BOSS_PATH := "res://modes/tower/images/map2_boss.jpg"
const MAP2_PATH := "res://modes/tower/images/map2.jpg"
const TOWER2_PATH := "res://modes/tower/images/tower2.png"
const MAP2_MIN_LEVEL := Game.MAP2_LEVEL         # peta 2 terbuka di level akun ini
const SLIDE_SPEED := 3.2           # kecepatan geser antar peta (peta per detik)
const MAP_BOSS_PATH := "res://modes/tower/images/map_boss.jpg"
const LANE_MIN := 590.0
const LANE_MAX := 700.0

const CoinScript = preload("res://modes/tower/coin_drop.gd")
const MONSTER_DIR := "res://modes/tower/monsters"
const MONSTER_COUNT := 6
const MAX_MONSTERS := 5
const SPAWN_STEP := 0.88          # pengali jeda spawn per kelipatan 10 level akun
const SPAWN_MIN_FACTOR := 0.4
const BOSS_MIN_LEVEL := 10
const RESPAWN_TIME := 8.0       # detik sebelum pahlawan bangkit lagi
const TOWER_REBUILD_TIME := 15.0 # detik sebelum tower yang hancur dibangun ulang
const XP_MONSTER := 5            # XP dasar monster; monster level N memberi XP_MONSTER + 0,6 x (N-1)
const BOSS_BURN := 0.006         # tower terbakar: 0,6% HP maks per detik selama bos hidup
const BossAuraScript = preload("res://modes/tower/boss_aura.gd")
const XP_BOSS := 50
# Jenis bos. HP dan pengali serangan bos TETAP (tidak naik mengikuti level pemain).
# Madara lebih berat dari Deidara (HP 2400 vs 1500); angka dasar serangannya sama dengan versi pemain.
const BOSS_TYPES := [
	{"id": "deidara", "json": "res://characters/_deidara/deidara.json", "gd": "res://characters/_deidara/deidara.gd", "hp": 1500.0, "dmg": 0.55},
	{"id": "madara", "json": "res://characters/madara/madara.json", "gd": "res://characters/madara/madara.gd", "hp": 2400.0, "dmg": 0.5},
]
const BOSS_DUO_CHANCE := 0.04    # peluang dua bos (Deidara + Madara) muncul bersamaan: jarang sekali

# Peluang drop (persen). Tiap koin diundi sendiri-sendiri.
const MONSTER_ATK_PER_LEVEL := 0.065   # ATK monster kecil naik 8% tiap level pemain
const DROP_MONSTER := {"shadow": 94.3, "jounin": 2.2, "kage": 0.03}
const DROP_BOSS := {"shadow": 100.0, "jounin": 100.0, "kage": 0.5}   # bos: JouninCoin pasti jatuh, 5-10 keping

var player = null
var kills := 0            # jumlah musuh dikalahkan di sesi ini
var spawn_ts := [1.0, 2.5]         # jeda munculnya monster per medan
var arena_roots: Array = []        # [Node2D, Node2D]: medan peta 1 dan peta 2
var towers_arr: Array = [null, null]
var tower2 = null
var view := 0                      # medan yang sedang dilihat (= tempat pahlawan berada)
var view_pos := 0.0                # posisi geser layar (animasi)
var map2_open := false
var map2_enabled: bool = Game.MAP2_ENABLED   # false = peta 2 dimatikan (arena tidak digambar/diproses)
var tw_respawn := [0.0, 0.0]
var bosses: Array = [null, null]
var boss_names: Array = ["", ""]
var _boss_side := 1230.0
var bosses2: Array = [null, null]       # bos kedua per peta (hanya saat dua bos muncul bersamaan)
var boss_names2: Array = ["", ""]
var boss_timers: Array = [60.0, 90.0]
var tap_starts := {}               # indeks sentuhan -> posisi awal (untuk geser peta / ketuk tower)
var save_t := 0.0
var paused_menu := false
var upgrade_open := false
var upgrade_rect := Rect2(320, 60, 640, 390)
var guard_nodes := [null, null, null]
var guard_respawn := [0.0, 0.0, 0.0]
var guard2_nodes := [null, null, null]   # penjaga peta 2
var guard2_respawn := [0.0, 0.0, 0.0]
var panel_layer: CanvasLayer = null
var hud_node = null
var upgrade_panel = null
var game_over := false
var banner_t := 0.0
var tower = null
var over_msg := ""
var map_tex: Texture2D = null
var map_boss_tex: Texture2D = null
var respawn_t := 0.0
var hero_id := ""                  # karakter utama sesi ini
var slot_char2 := ["", "", ""]     # sama, untuk penjaga peta 2
var slot_char := ["", "", ""]      # id karakter yang sekarang menjaga slot (bila hasil ganti POV)
var pov_cd := 0.0
var potion_cd := {"hp": 0.0, "chakra": 0.0}
var boss = null
var boss_name := ""
var boss2 = null          # bos kedua (hanya saat dua bos bersamaan)
var boss_name2 := ""
var banner_msg := ""
var monster_entries: Array = []
var _base_hp := 100.0
var _shown_level := 0


func _ready() -> void:
	Game.setup_input()
	if ResourceLoader.exists(MAP_PATH):
		map_tex = load(MAP_PATH)
	if ResourceLoader.exists(MAP_BOSS_PATH):
		map_boss_tex = load(MAP_BOSS_PATH)
	for a in 2:
		var ar = ArenaScript.new()
		ar.arena_id = a
		ar.map_tex = map_tex if (a == 0 or not Game.MAP2_ENABLED) else (load(MAP2_PATH) as Texture2D if ResourceLoader.exists(MAP2_PATH) else map_tex)
		ar.boss_tex = map_boss_tex if (a == 0 or not Game.MAP2_ENABLED) else (load(MAP2_BOSS_PATH) as Texture2D if ResourceLoader.exists(MAP2_BOSS_PATH) else map_boss_tex)
		ar.boss_src_y = 45.0 if a == 0 else 0.0
		ar.position.x = float(a) * 1280.0
		add_child(ar)
		arena_roots.append(ar)
	tower = TowerScript.new()
	tower.destroyed.connect(_on_tower_destroyed.bind(0))
	arena_roots[0].add_child(tower)
	tower.apply_upgrades(true)
	towers_arr[0] = tower
	tower2 = TowerScript.new()
	tower2.arena = 1
	tower2.tex_path = TOWER2_PATH
	tower2.sprite_scale = 0.49
	tower2.half_width = 150.0
	tower2.destroyed.connect(_on_tower_destroyed.bind(1))
	arena_roots[1].add_child(tower2)
	tower2.apply_upgrades(true)
	towers_arr[1] = tower2
	map2_open = Game.MAP2_ENABLED and Game.level() >= MAP2_MIN_LEVEL
	tower2.visible = map2_open
	if not Game.MAP2_ENABLED:
		arena_roots[1].visible = false
		arena_roots[1].process_mode = Node.PROCESS_MODE_DISABLED
	player = _spawn(0, Vector2(430, 650), true, Color("3b6ea5"), Color("f2c14e"))
	player.no_regen = true
	# survival: satu karakter pilihan (tanpa ganti karakter), tanpa GIF cut-in
	Game.cutins_enabled = false
	var ci := Game.char_index_by_id(Game.char_id)
	player.set_team([maxi(ci, 0)])
	hero_id = Game.char_id
	_apply_char_mods(player, hero_id)
	_base_hp = player.max_hp
	player.auto_attack = Game.auto_attack
	player.ai_mult = 1.5
	_apply_level(true)

	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := HudScript.new()
	hud.main = self
	layer.add_child(hud)
	hud_node = hud
	panel_layer = CanvasLayer.new()
	panel_layer.layer = 5
	add_child(panel_layer)

	for i in range(1, MONSTER_COUNT + 1):
		var dir := "%s/monster_%d" % [MONSTER_DIR, i]
		monster_entries.append(Game.load_entry("monster_%d" % i, "%s/monster_%d.json" % [dir, i]))
	_reset_boss_timer(0)
	_reset_boss_timer(1)
	sync_guards()
	banner_msg = "SELAMAT DATANG, %s" % Game.nick.to_upper()
	if Game.save_warning != "":
		banner_msg = Game.save_warning
		Game.save_warning = ""
	banner_t = 2.5


## Bos muncul di waktu acak, paling lama 2,5 menit setelah bos sebelumnya.
func _reset_boss_timer(a: int) -> void:
	boss_timers[a] = randf_range(30.0, 150.0)   # bos muncul tiap 30-150 detik (tidak ada lagi jeda sampai 10 menit)


func _process(delta: float) -> void:
	banner_t = maxf(0.0, banner_t - delta)
	_auto_potions(delta)
	pov_cd = maxf(0.0, pov_cd - delta)
	if Input.is_action_just_pressed("swap"):
		cycle_control()
	_update_slide(delta)
	for a in 2:
		var tw = towers_arr[a]
		if tw != null and float(tw_respawn[a]) > 0.0:
			tw_respawn[a] = float(tw_respawn[a]) - delta
			if float(tw_respawn[a]) <= 0.0:
				tw.rebuild()
				banner_msg = "TOWER %s DIBANGUN ULANG" % ("PETA 2" if a == 1 else "")
				banner_t = 2.5
	if respawn_t > 0.0 and not game_over:
		respawn_t -= delta
		if respawn_t <= 0.0 and player != null and is_instance_valid(player):
			var rt = towers_arr[player.arena]
			player.position = Vector2(rt.position.x - 150.0, 650.0)
			player.ground_y = 650.0
			player.revive()
	# bos, api tower, dan peta bos per medan
	for a in 2:
		var bs = bosses[a]
		if bs != null and not is_instance_valid(bs):
			bosses[a] = null
			bs = null
		var b2 = bosses2[a]
		if b2 != null and not is_instance_valid(b2):
			bosses2[a] = null
			b2 = null
		if bs == null and b2 != null:   # bos pertama sudah tumbang: bos kedua jadi bos utama (bar HP, peringatan)
			bosses[a] = b2
			boss_names[a] = boss_names2[a]
			bosses2[a] = null
			bs = b2
			b2 = null
		var alive: bool = (bs != null and not bs.is_dead()) or (b2 != null and not b2.is_dead())
		var ar = arena_roots[a]
		ar.set_blend(move_toward(ar.blend, 1.0 if alive else 0.0, delta * 0.8))
		var tw = towers_arr[a]
		if tw != null and not tw.is_dead() and (a == 0 or map2_open):
			tw.burning = alive and not game_over
			if tw.burning:
				tw.take_damage(tw.max_hp * BOSS_BURN * delta)
	boss = bosses[view]
	boss_name = str(boss_names[view])
	boss2 = bosses2[view]
	boss_name2 = str(boss_names2[view])
	if game_over:
		return
	# simpan otomatis tiap 10 detik
	save_t += delta
	if save_t >= 10.0:
		save_t = 0.0
		Game.save_profile()
	# penjaga yang gugur muncul lagi setelah 15 detik
	for i in 3:
		var g = guard_nodes[i]
		if g != null and is_instance_valid(g) and g.is_dead():
			guard_respawn[i] = float(guard_respawn[i]) + delta
			if float(guard_respawn[i]) >= 15.0:
				guard_respawn[i] = 0.0
				g.queue_free()
				guard_nodes[i] = null
				sync_guards()
	for i in 3:
		var g2 = guard2_nodes[i]
		if g2 != null and is_instance_valid(g2) and g2.is_dead():
			guard2_respawn[i] = float(guard2_respawn[i]) + delta
			if float(guard2_respawn[i]) >= 15.0:
				guard2_respawn[i] = 0.0
				g2.queue_free()
				guard2_nodes[i] = null
				sync_guards()
	# musuh muncul terus-menerus di tiap medan yang aktif (tanpa wave), jumlah di lapangan dibatasi
	for a in 2:
		if a == 1 and not map2_open:
			continue
		spawn_ts[a] = float(spawn_ts[a]) - delta
		if float(spawn_ts[a]) <= 0.0:
			spawn_ts[a] = randf_range(3.0, 5.5) * _spawn_factor()
			if _alive_monsters(a) < _max_monsters():
				var x := 1230.0 if randf() < 0.5 else 50.0
				_spawn_monster(Vector2(x, randf_range(LANE_MIN, LANE_MAX)), a)
		if bosses[a] == null and bosses2[a] == null and Game.level() >= BOSS_MIN_LEVEL:
			boss_timers[a] = float(boss_timers[a]) - delta
			if float(boss_timers[a]) <= 0.0:
				_spawn_boss(a)


## Geser layar antar peta: posisi medan = (nomor medan - posisi geser) x 1280.
func _update_slide(delta: float) -> void:
	view_pos = move_toward(view_pos, float(view), delta * SLIDE_SPEED)
	for a in arena_roots.size():
		arena_roots[a].position.x = (float(a) - view_pos) * 1280.0


func sliding() -> bool:
	return not is_equal_approx(view_pos, float(view))


## Pindah pahlawan ke peta lain (geser layar). Peta 2 terkunci sampai level tertentu.
func slide_to(a: int) -> void:
	if a == view or a < 0 or a > 1 or game_over or upgrade_open or paused_menu or sliding():
		return
	if player == null or not is_instance_valid(player) or player.is_dead() or respawn_t > 0.0:
		return
	if a == 1 and not Game.MAP2_ENABLED:
		return   # peta 2 dimatikan sementara
	if a == 1 and not map2_open:
		banner_msg = "PETA 2 TERBUKA DI LEVEL %d" % MAP2_MIN_LEVEL
		banner_t = 2.0
		return
	_swap_back()
	if a == 1 and not map1_guarded():
		banner_msg = "PASANG PENJAGA DI PETA 1 DULU (SLOT 2/3)"
		banner_t = 2.5
		return
	player.set_arena(a)
	player.reparent(arena_roots[a], false)
	player.position.x = 70.0 if a == 1 else 1210.0
	player.forced_target = null
	view = a
	banner_msg = "PETA %d" % (a + 1)
	banner_t = 1.5


func _unlock_map2() -> void:
	map2_open = true
	tower2.visible = true
	sync_guards()
	banner_msg = "PETA 2 TERBUKA! GESER LAYAR KE KANAN"
	banner_t = 3.5


func _input(e: InputEvent) -> void:
	if game_over or paused_menu or upgrade_open or tower == null:
		if game_over and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventKey and e.pressed)):
			get_tree().reload_current_scene()
		return
	# ketuk tower = menu; geser horizontal di area kosong = pindah peta
	var idx := -1
	var down := false
	var up := false
	var pos := Vector2.ZERO
	if e is InputEventScreenTouch:
		idx = e.index
		down = e.pressed
		up = not e.pressed
		pos = e.position
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		idx = -1
		down = e.pressed
		up = not e.pressed
		pos = e.position
	else:
		return
	if down:
		tap_starts[idx] = pos
		return
	if not up or not tap_starts.has(idx):
		return
	var start: Vector2 = tap_starts[idx]
	tap_starts.erase(idx)
	var d: Vector2 = pos - start
	var tw = towers_arr[view]
	if d.length() < 40.0 and tw != null and not tw.is_dead() and not sliding():
		if Rect2(tw.position.x - 120.0, tw.position.y - 340.0, 240.0, 400.0).has_point(start):
			open_upgrade()
			return
	# geser: mulai dari area kosong (di luar joystick kiri-bawah dan tombol kanan)
	if absf(d.x) >= 150.0 and absf(d.x) > 2.0 * absf(d.y) and start.x > 300.0 and start.x < 1100.0 and start.y > 140.0 and start.y < 660.0:
		slide_to(1 if d.x < 0.0 else 0)


func _spawn(team: int, pos: Vector2, is_player: bool, col: Color, acc: Color, arena: int = 0):
	var f = FighterScript.new()
	f.arena = arena
	f.team = team
	f.is_player = is_player
	f.body_color = col
	f.accent = acc
	f.position = pos
	f.lane_min = LANE_MIN
	f.lane_max = LANE_MAX
	f.ground_y = clampf(pos.y, LANE_MIN, LANE_MAX)
	f.position.y = f.ground_y
	if team == 1:
		f.objective = towers_arr[arena]
	arena_roots[arena].add_child(f)
	f.died.connect(_on_died)
	return f


func open_upgrade() -> void:
	open_menu("tower")


## Buka menu: tower (upgrade + penjaga), shop (trade + potion), profile (ninja + upgrade), border (bingkai), gacha, rank (peringkat KageCoin).
## Skrip menu dimuat saat dibuka (bukan preload) agar galat di satu menu tidak merusak seluruh mode.
func _menu_script(sname: String) -> Script:
	return load("res://modes/tower/%s.gd" % sname) as Script


func open_menu(mode: String) -> void:
	if upgrade_open or game_over or paused_menu:
		return
	var sid: String = "tower_menu" if mode == "tower" else ("profile_menu" if mode == "profile" else ("gacha_menu" if mode == "gacha" else ("rank_menu" if mode == "rank" else "upgrade_panel")))
	if _menu_script(sid) == null:
		return   # skrip menu gagal dimuat: jangan kunci layar
	upgrade_open = true
	if hud_node != null and hud_node.has_method("_release_all"):
		hud_node._release_all()
	if mode == "tower":
		upgrade_panel = _menu_script("tower_menu").new()
		upgrade_rect = Rect2(100, 50, 1080, 580)
	elif mode == "profile":
		upgrade_panel = _menu_script("profile_menu").new()
		upgrade_rect = Rect2(100, 50, 1080, 580)
	elif mode == "rank":
		upgrade_panel = _menu_script("rank_menu").new()
		upgrade_rect = Rect2(100, 50, 1080, 580)
	elif mode == "gacha":
		upgrade_panel = _menu_script("gacha_menu").new()
		upgrade_rect = Rect2(0, 0, 1280, 720)
	else:
		upgrade_panel = _menu_script("upgrade_panel").new()
		upgrade_panel.mode = mode
		upgrade_rect = Rect2(320, 60, 640, 390)
	upgrade_panel.tower = tower
	if "map_sel" in upgrade_panel:
		upgrade_panel.map_sel = view
		upgrade_panel.tower2 = tower2
	upgrade_panel.closed.connect(close_upgrade)
	upgrade_panel.guards_changed.connect(_on_guards_changed)
	if upgrade_panel.has_signal("ninja_changed"):
		upgrade_panel.ninja_changed.connect(refresh_char_mods)
	panel_layer.add_child(upgrade_panel)


func close_upgrade() -> void:
	upgrade_open = false
	if upgrade_panel != null and is_instance_valid(upgrade_panel):
		upgrade_panel.queue_free()
	upgrade_panel = null
	Game.save_profile()


## Pasang/lepas penjaga sesuai profil dan level (maksimal 3, slot dibuka di level 0 / 20 / 30).
func sync_guards() -> void:
	for i in range(1, 3):   # slot 1 (indeks 0) = karakter yang dikendalikan, bukan penjaga
		var want: String = str(slot_char[i]) if str(slot_char[i]) != "" else str(Game.guards[i])
		var ci: int = Game.char_index_by_id(want) if want != "" else -1
		var ok: bool = ci >= 0 and Game.guard_unlocked(i) and (Game.owned_chars().has(want) or want == hero_id)
		var g = guard_nodes[i]
		if g != null and not is_instance_valid(g):
			g = null
			guard_nodes[i] = null
		if g != null and (not ok or g.char_idx != ci):
			g.queue_free()
			guard_nodes[i] = null
			g = null
		if ok and g == null:
			_spawn_guard(i, ci)
	# penjaga peta 2: 3 slot CPU, terbuka bersama peta 2
	for i in 3:
		var want2: String = str(slot_char2[i]) if str(slot_char2[i]) != "" else str(Game.guards2[i])
		var ci2: int = Game.char_index_by_id(want2) if want2 != "" else -1
		var ok2: bool = ci2 >= 0 and map2_open and (Game.owned_chars().has(want2) or want2 == hero_id)
		var g2 = guard2_nodes[i]
		if g2 != null and not is_instance_valid(g2):
			g2 = null
			guard2_nodes[i] = null
		if g2 != null and (not ok2 or g2.char_idx != ci2):
			g2.queue_free()
			guard2_nodes[i] = null
			g2 = null
		if ok2 and g2 == null:
			_spawn_guard(i, ci2, 1)


## Pasang upgrade karakter (HP/ATK/chakra) dan aura bintang maksimal.
func _apply_char_mods(f, id: String) -> void:
	f.up_hp = Game.char_up_mult(id, "hp")
	f.up_atk = Game.char_up_mult(id, "atk")
	f.max_energy = 100.0 * Game.char_up_mult(id, "ch")
	f.energy = minf(f.energy, f.max_energy)
	f.aura_on = Game.star_of(id) >= Game.STAR_MAX
	f.set_kind = Game.card_set_of(id)
	f.chain_on = f.set_kind != ""
	var cr: Vector2 = Game.char_crit(id)
	f.crit_chance = cr.x
	f.crit_mult = cr.y


## Level ninja berubah (dibeli di menu): pasang ulang pengali HP/ATK/chakra pada pahlawan dan penjaga.
func refresh_char_mods() -> void:
	if player != null and is_instance_valid(player):
		_apply_char_mods(player, _char_id_of(player))
		_apply_level(false)
	for g in guard_nodes + guard2_nodes:
		if g != null and is_instance_valid(g):
			var ratio: float = g.hp / maxf(g.max_hp, 1.0)
			_apply_char_mods(g, _char_id_of(g))
			g.max_hp = float(g.get_meta("base_hp", g.max_hp)) * g.up_hp
			g.hp = g.max_hp * ratio
			g.dmg_mult = g.up_atk


func _on_guards_changed() -> void:
	# susunan penjaga diubah lewat menu: kembalikan kendali ke karakter utama dulu
	_swap_back()
	slot_char = ["", "", ""]
	slot_char2 = ["", "", ""]
	if str(Game.guards[0]) != "" and str(Game.guards[0]) != hero_id:
		_set_hero(str(Game.guards[0]))
	sync_guards()


## Ganti karakter yang dikendalikan (slot 1 di menu tower).
func _set_hero(id: String) -> void:
	var ci: int = Game.char_index_by_id(id)
	if ci < 0 or player == null or not is_instance_valid(player):
		return
	if player.skin != null:
		player.skin.queue_free()
		player.skin = null
	player.set_team([ci])
	_base_hp = player.max_hp
	hero_id = id
	Game.char_id = id
	_apply_char_mods(player, id)
	_apply_level(false)
	player.hp = player.max_hp
	player.skill_cds = [0.0, 0.0, 0.0, 0.0]


## Penjaga di slot `i` (null bila kosong); dipakai tombol ganti hero di HUD.
func _cur_arena() -> int:
	return int(player.arena) if player != null and is_instance_valid(player) else 0


func _gnodes(a: int) -> Array:
	return guard_nodes if a == 0 else guard2_nodes


func _slots(a: int) -> Array:
	return slot_char if a == 0 else slot_char2


func pov_node(i: int):
	if i < 0 or i > 2:
		return null
	var g = _gnodes(_cur_arena())[i]
	if g != null and is_instance_valid(g):
		return g
	return null


## Pindah kendali ke penjaga di slot `i` pada peta tempat pahlawan berada.
func pov_to(i: int) -> void:
	var g = pov_node(i)
	if g == null or g.is_dead() or pov_cd > 0.0 or game_over or respawn_t > 0.0 or player == null or not is_instance_valid(player) or player.is_dead():
		return
	_swap_roles(i)


func has_guards() -> bool:
	for g in _gnodes(_cur_arena()):
		if g != null and is_instance_valid(g):
			return true
	return false


## Peta 1 punya penjaga hidup (syarat untuk meninggalkan peta 1).
func map1_guarded() -> bool:
	for g in guard_nodes:
		if g != null and is_instance_valid(g) and not g.is_dead():
			return true
	return false


func _char_id_of(f) -> String:
	return str(Game.chars()[f.char_idx].id)


## Ganti sudut pandang: kendali pindah ke penjaga berikutnya di peta ini, karakter lama jadi penjaga di slot itu.
func cycle_control() -> void:
	if pov_cd > 0.0 or game_over or respawn_t > 0.0 or player == null or not is_instance_valid(player) or player.is_dead():
		return
	var arr: Array = _gnodes(_cur_arena())
	var start: int = 0
	for i in 3:
		if arr[i] != null and is_instance_valid(arr[i]) and arr[i].has_meta("pov_last"):
			start = i + 1
	for k in 3:
		var i: int = (start + k) % 3
		var g = arr[i]
		if g != null and is_instance_valid(g) and not g.is_dead():
			_swap_roles(i)
			return


func _swap_roles(i: int) -> void:
	var ar: int = _cur_arena()
	var arr: Array = _gnodes(ar)
	var sc: Array = _slots(ar)
	var a = player
	var b = arr[i]
	if b == null or not is_instance_valid(b):
		return
	for n in arr:
		if n != null and is_instance_valid(n) and n.has_meta("pov_last"):
			n.remove_meta("pov_last")
	# pemain lama -> penjaga
	a.set_meta("base_hp", _base_hp)
	a.set_meta("pov_last", true)
	a.is_player = false
	a.no_regen = false
	a.auto_attack = false
	a.guard_tower = towers_arr[ar]
	a.guard_slot = i
	a.ai_mult = 1.3
	a.forced_target = null
	# penjaga -> pemain
	b.is_player = true
	b.no_regen = true
	b.auto_attack = Game.auto_attack
	b.guard_tower = null
	b.ai_mult = 1.5
	b.forced_target = null
	b.auto_recover = false
	_base_hp = float(b.get_meta("base_hp", b.max_hp))
	sc[i] = _char_id_of(a)
	arr[i] = a
	player = b
	Game.char_id = _char_id_of(b)
	pov_cd = 1.0
	banner_msg = "KENDALI: %s" % str(Game.chars()[b.char_idx].name).to_upper()
	banner_t = 1.5
	_apply_level(false)


func _swap_back() -> void:
	if player == null or not is_instance_valid(player) or _char_id_of(player) == hero_id:
		return
	var ar: int = _cur_arena()
	var arr: Array = _gnodes(ar)
	var sc: Array = _slots(ar)
	for i in 3:
		if str(sc[i]) == hero_id and arr[i] != null and is_instance_valid(arr[i]):
			_swap_roles(i)
			return


func _spawn_guard(i: int, ci: int, a: int = 0) -> void:
	var gx: float = [-190.0, 190.0, -290.0][i]
	var g = _spawn(0, Vector2(towers_arr[a].position.x + gx, 640.0), false, Color("3b6ea5"), Color("4cc9f0"), a)
	g.set_team([ci])
	g.guard_tower = towers_arr[a]
	g.guard_slot = i
	g.set_meta("base_hp", g.max_hp)
	_apply_char_mods(g, str(Game.chars()[ci].id))
	g.max_hp = g.max_hp * g.up_hp
	g.ai_mult = 1.3
	g.dmg_mult = g.up_atk
	g.hp = g.max_hp
	if a == 0:
		guard_nodes[i] = g
	else:
		guard2_nodes[i] = g


## ATK monster mengikuti level monster itu sendiri (acak 1 .. level pemain).
func _monster_dmg(mlv: int = 1) -> float:
	return 0.6 * (1.0 + MONSTER_ATK_PER_LEVEL * float(mlv))


func _spawn_monster(pos: Vector2, arena: int = 0):
	var f = _spawn(1, pos, false, Color("a23b3b"), Color("dddddd"), arena)
	var c: Dictionary = monster_entries[randi() % monster_entries.size()]
	Game.apply_entry(f, c)
	var mlv: int = randi_range(1, maxi(1, Game.level()))   # level acak: 1 sampai level akun
	f.set_meta("mlv", mlv)
	f.level_tag = mlv
	f.max_hp = 40.0 * (1.0 + 0.045 * float(mlv - 1))
	f.hp = f.max_hp
	f.speed = randf_range(110.0, 160.0)
	f.dmg_mult = _monster_dmg(mlv)
	return f


func _spawn_boss(a: int) -> void:
	_reset_boss_timer(a)
	# bos acak: Deidara atau Madara; jarang sekali keduanya sekaligus
	if randf() < BOSS_DUO_CHANCE:
		var first: int = randi() % BOSS_TYPES.size()
		_spawn_boss_type(a, first, false)
		_spawn_boss_type(a, 1 - first, true)
		banner_msg = "DUA BOS MUNCUL BERSAMAAN%s!" % [" DI PETA 2" if a == 1 else ""]
		banner_t = 3.0
	else:
		_spawn_boss_type(a, randi() % BOSS_TYPES.size(), false)


func _spawn_boss_type(a: int, type_i: int, second: bool) -> void:
	var t: Dictionary = BOSS_TYPES[type_i]
	var e: Dictionary = Game.load_entry("boss", str(t.json), str(t.gd))
	var side := 1230.0 if randf() < 0.5 else 50.0
	if second:
		side = 50.0 if _boss_side > 640.0 else 1230.0   # bos kedua muncul dari sisi seberang
	_boss_side = side
	var b = _spawn(1, Vector2(side, randf_range(LANE_MIN, LANE_MAX)), false, e.color, e.accent, a)
	Game.apply_entry(b, e)
	b.max_hp = float(t.hp)
	b.hp = b.max_hp
	b.dmg_mult = float(t.dmg)
	b.ai_mult = 1.2
	b.set_meta("boss", true)
	b.set_meta("boss_name", str(e.name))
	var aura = BossAuraScript.new()
	aura.boss = b
	aura.z_index = -1
	b.add_child(aura)
	if second:
		bosses2[a] = b
		boss_names2[a] = str(e.name)
	else:
		bosses[a] = b
		boss_names[a] = str(e.name)
		banner_msg = "BOS %s MUNCUL%s!" % [str(e.name), " DI PETA 2" if a == 1 else ""]
		banner_t = 2.5


## Tambah XP; naik level otomatis tiap 100 XP. Tiap level: HP +5% dan damage +3%.
func _add_xp(n: int) -> void:
	Game.xp += n
	_apply_level(false)


func _apply_level(first: bool) -> void:
	var lv := Game.level()
	if player == null or not is_instance_valid(player):
		return
	var ratio: float = player.hp / maxf(player.max_hp, 1.0)
	player.max_hp = _base_hp * player.up_hp
	player.dmg_mult = player.up_atk
	if first:
		player.hp = player.max_hp
		_shown_level = lv
		return
	if lv > _shown_level:
		_shown_level = lv
		player.hp = player.max_hp   # naik level = HP penuh
		player.energy = player.max_energy
		banner_msg = "LEVEL %d! MONSTER LEBIH KUAT" % lv
		if lv == BOSS_MIN_LEVEL:
			banner_msg = "LEVEL %d! BOS MULAI MUNCUL, MONSTER LEBIH KUAT" % lv
		banner_t = 2.5
		if Game.MAP2_ENABLED and lv >= MAP2_MIN_LEVEL and not map2_open:
			_unlock_map2()
		Game.save_profile()
		for i in 3:
			if lv == int(Game.GUARD_UNLOCK[i]) and i > 0:
				banner_msg = "LEVEL %d! SLOT PENJAGA %d TERBUKA" % [lv, i + 1]
		sync_guards()
	else:
		player.hp = player.max_hp * ratio


func toggle_auto() -> void:
	Game.auto_attack = not Game.auto_attack
	if player != null and is_instance_valid(player):
		player.auto_attack = Game.auto_attack


func nick_label() -> String:
	return Game.nick


## Tingkat kecepatan muncul monster mengikuti level akun: LV 1-10 = dasar, tiap kelipatan 10 level naik satu tingkat.
func _spawn_tier() -> int:
	return maxi(0, (Game.level() - 1) / 10)


## Pengali jeda spawn (makin kecil = makin cepat): turun 12% per tingkat, batas bawah 0,4.
func _spawn_factor() -> float:
	return maxf(SPAWN_MIN_FACTOR, pow(SPAWN_STEP, float(_spawn_tier())))


## Batas monster di lapangan: 5, naik 1 tiap 3 tingkat (maks 8) supaya spawn cepat benar-benar terasa.
func _max_monsters() -> int:
	return MAX_MONSTERS + mini(3, _spawn_tier() / 3)


func _alive_monsters(a: int) -> int:
	var n := 0
	for f in get_tree().get_nodes_in_group("fighters_%d" % a):
		if f.team == 1 and not f.is_dead() and not f.has_meta("boss"):
			n += 1
	return n


## Undi drop koin: tiap jenis diundi sendiri sesuai persentasenya.
func _drop_coins(f, is_boss: bool) -> void:
	var table: Dictionary = DROP_BOSS if is_boss else DROP_MONSTER
	for kind in table:
		if randf() * 100.0 >= float(table[kind]):
			continue
		var amount := 1
		if kind == "shadow":
			amount = 10000 if is_boss else randi_range(100, 1000)
		elif kind == "jounin" and is_boss:
			amount = randi_range(5, 10)
		var c = CoinScript.new()
		c.kind = kind
		c.amount = amount
		c.picker = player
		c.arena = f.arena
		c.ground_y = f.ground_y
		c.position = f.position + Vector2(0, -40)
		f.get_parent().add_child(c)


## Undi drop kartu equip (monster kecil jarang, bos lebih sering).
func _drop_card(is_boss: bool) -> void:
	var c: Dictionary = Game.roll_card_drop(is_boss)
	if c.is_empty():
		return
	if int(c["r"]) != 2:
		return   # info dapat kartu hanya untuk Legenda; kartu Biasa masuk TAS tanpa pemberitahuan
	show_card_popup(c)
	banner_msg = "KARTU %s DAPAT: %s" % [str(Game.CARD_RARITY[int(c["r"])]), Game.card_text(c).replace("\n", ", ")]
	banner_t = 3.5


func _on_tower_destroyed(a: int) -> void:
	if float(tw_respawn[a]) <= 0.0:
		tw_respawn[a] = TOWER_REBUILD_TIME
		banner_msg = "TOWER %sHANCUR! DIBANGUN ULANG %d DETIK" % ["PETA 2 " if a == 1 else "", int(TOWER_REBUILD_TIME)]
		banner_t = 3.0


func _on_died(f) -> void:
	if f == player or f.is_player:
		if not game_over:
			respawn_t = RESPAWN_TIME   # tanpa layar game over: bangkit lagi di dekat tower
			banner_msg = "PAHLAWAN GUGUR, BANGKIT %d DETIK LAGI" % int(RESPAWN_TIME)
			banner_t = 3.0
			Game.save_profile()
		return
	if f.team != 1 or game_over:
		return  # hanya musuh yang menjatuhkan koin
	var is_boss: bool = f.has_meta("boss")
	kills += 1
	Game.kills += 1
	_add_xp(XP_BOSS if is_boss else XP_MONSTER + int(round(0.6 * float(int(f.get_meta("mlv", 1)) - 1))))
	_drop_coins(f, is_boss)
	_drop_card(is_boss)
	if is_boss:
		banner_msg = "BOS %s TUMBANG!" % str(f.get_meta("boss_name", boss_name))
		banner_t = 2.0


## Menu jeda: Esc / tombol II. Game dihentikan, data disimpan.
func set_pause(on: bool) -> void:
	paused_menu = on
	get_tree().paused = on
	if on:
		Game.save_profile()


func exit_to_menu() -> void:
	Game.save_profile()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://mode_select.tscn")


func _notification(what: int) -> void:
	# simpan otomatis saat aplikasi ditutup / dipindah ke latar belakang (Android)
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_PREDELETE:
		Game.save_profile()


## Popup besar saat mendapat kartu Legenda (kartu bergerak + daftar stat).
func show_card_popup(c: Dictionary) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 25
	add_child(layer)
	var root := Control.new()
	root.size = Vector2(1280, 720)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.85)
	bg.position = Vector2(440, 110)
	bg.size = Vector2(400, 500)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var frame := ReferenceRect.new()
	frame.position = bg.position
	frame.size = bg.size
	frame.border_color = Game.CARD_COL[2]
	frame.border_width = 3.0
	frame.editor_only = false
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	var title := Label.new()
	title.text = "DAPAT KARTU LEGENDA!"
	title.position = Vector2(440, 122)
	title.size = Vector2(400, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Game.CARD_COL[2])
	root.add_child(title)
	var cv = CardView.new()
	cv.position = Vector2(550, 172)
	cv.size = Vector2(180, 252)
	root.add_child(cv)
	cv.setup(c)
	var sub := Label.new()
	sub.text = Game.card_text(c)
	sub.position = Vector2(440, 436)
	sub.size = Vector2(400, 120)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 26)
	sub.add_theme_color_override("font_color", Color.WHITE)
	root.add_child(sub)
	root.modulate.a = 0.0
	var tw := root.create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.25)
	tw.tween_interval(3.0)
	tw.tween_property(root, "modulate:a", 0.0, 0.5)
	tw.tween_callback(layer.queue_free)


## Popup besar saat mendapat KageCoin.
func show_kage_popup(amount: int) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 25
	add_child(layer)
	var root := Control.new()
	root.size = Vector2(1280, 720)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.82)
	bg.position = Vector2(440, 200)
	bg.size = Vector2(400, 250)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var frame := ReferenceRect.new()
	frame.position = bg.position
	frame.size = bg.size
	frame.border_color = Color("ffd166")
	frame.border_width = 3.0
	frame.editor_only = false
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	var icon = AnimIconScript.new()
	if icon.setup("res://modes/tower/images/kagecoin_anim.png", 8.0 / 9.0):
		icon.position = Vector2(550, 228)
		icon.size = Vector2(180, 202)
		root.add_child(icon)
	else:
		icon.free()
	var title := Label.new()
	title.text = "DAPAT KAGECOIN!"
	title.position = Vector2(440, 214)
	title.size = Vector2(400, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("ffd166"))
	root.add_child(title)
	var sub := Label.new()
	sub.text = "+%d KageCoin" % amount
	sub.position = Vector2(440, 394)
	sub.size = Vector2(400, 40)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 28)
	sub.add_theme_color_override("font_color", Color.WHITE)
	root.add_child(sub)
	root.modulate.a = 0.0
	var tw := root.create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.25)
	tw.tween_interval(2.2)
	tw.tween_property(root, "modulate:a", 0.0, 0.5)
	tw.tween_callback(layer.queue_free)


## Potion dipakai otomatis: HP < 40% atau chakra < 20% (jeda 2 detik per jenis).
func _auto_potions(delta: float) -> void:
	if game_over:
		return
	# satu stok potion untuk semua: pahlawan dan ninja penjaga memakainya otomatis saat HP/chakra rendah
	var who: Array = [player]
	for g in guard_nodes + guard2_nodes:
		who.append(g)
	for f in who:
		if f == null or not is_instance_valid(f) or f.is_dead():
			continue
		var cd_hp: float = maxf(0.0, float(f.get_meta("pcd_hp", 0.0)) - delta)
		var cd_ch: float = maxf(0.0, float(f.get_meta("pcd_ch", 0.0)) - delta)
		if cd_hp <= 0.0 and f.hp / maxf(f.max_hp, 1.0) < POTION_HP_BELOW and Game.use_potion("hp"):
			f.hp = minf(f.max_hp, f.hp + f.max_hp * POTION_HP_FRAC)
			cd_hp = 2.0
			_potion_text("+HP", Color("ff6b7a"), f)
		if cd_ch <= 0.0 and f.energy / maxf(f.max_energy, 1.0) < POTION_CH_BELOW and Game.use_potion("chakra"):
			f.energy = minf(f.max_energy, f.energy + f.max_energy * POTION_CH_FRAC)
			cd_ch = 2.0
			_potion_text("+CHAKRA", Color("6ec6ff"), f)
		f.set_meta("pcd_hp", cd_hp)
		f.set_meta("pcd_ch", cd_ch)


func _potion_text(msg: String, col: Color, f = null) -> void:
	var at = f if f != null else player
	var lab := Label.new()
	lab.text = msg
	lab.add_theme_font_size_override("font_size", 24)
	lab.add_theme_color_override("font_color", col)
	lab.add_theme_constant_override("outline_size", 6)
	lab.add_theme_color_override("font_outline_color", Color.BLACK)
	lab.position = at.position + Vector2(-40.0 + (30.0 if msg == "+CHAKRA" else 0.0), -190.0)
	lab.z_index = 30
	at.get_parent().add_child(lab)
	var tw := lab.create_tween()
	tw.tween_property(lab, "position:y", lab.position.y - 50.0, 0.9)
	tw.tween_callback(lab.queue_free)
