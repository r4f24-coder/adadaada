extends Node2D
## Mode Lindungi Tower: satu tower ber-HP di tengah, musuh datang bergelombang
## menuju tower. Pemain bergerak bebas kiri/kanan/atas/bawah (analog) di lantai arena.

const FighterScript = preload("res://scripts/fighter.gd")
const HudScript = preload("res://scripts/hud.gd")
const Game = preload("res://scripts/game.gd")
const TowerScript = preload("res://modes/tower/tower.gd")
const AnimIconScript = preload("res://scripts/anim_icon.gd")

const MAP_PATH := "res://modes/tower/images/map.png"
const POTION_HP_FRAC := 0.4        # satu potion HP memulihkan 40% HP maks
const POTION_CH_FRAC := 0.5        # satu potion chakra memulihkan 50% chakra maks
const POTION_HP_BELOW := 0.4       # dipakai otomatis saat HP di bawah 40%
const POTION_CH_BELOW := 0.2       # dipakai otomatis saat chakra di bawah 20%
const MAP_BOSS_PATH := "res://modes/tower/images/map_boss.jpg"
const LANE_MIN := 590.0
const LANE_MAX := 700.0

const CoinScript = preload("res://modes/tower/coin_drop.gd")
const MONSTER_DIR := "res://modes/tower/monsters"
const MONSTER_COUNT := 6
const MAX_MONSTERS := 7
const BOSS_MIN_LEVEL := 10
const RESPAWN_TIME := 8.0       # detik sebelum pahlawan bangkit lagi
const TOWER_REBUILD_TIME := 15.0 # detik sebelum tower yang hancur dibangun ulang
const XP_MONSTER := 5            # XP dasar monster; monster level N memberi XP_MONSTER + 0,6 x (N-1)
const BOSS_HP_BASE := 1200.0     # HP bos (dikali 1 + 6% per level pemain)
const BOSS_BURN := 0.006         # tower terbakar: 0,6% HP maks per detik selama bos hidup
const BossAuraScript = preload("res://modes/tower/boss_aura.gd")
const XP_BOSS := 50
const BOSS_JSON := "res://characters/_deidara/deidara.json"
const BOSS_GD := "res://characters/_deidara/deidara.gd"

# Peluang drop (persen). Tiap koin diundi sendiri-sendiri.
const MONSTER_ATK_PER_LEVEL := 0.08   # ATK monster kecil naik 8% tiap level pemain
const DROP_MONSTER := {"shadow": 94.3, "jounin": 2.2, "kage": 0.2}
const DROP_BOSS := {"shadow": 100.0, "jounin": 10.0, "kage": 1.0}

var player = null
var kills := 0            # jumlah musuh dikalahkan di sesi ini
var spawn_t := 1.0
var save_t := 0.0
var paused_menu := false
var upgrade_open := false
var dbg := ""                    # teks diagnosa kecil di pojok kiri bawah (sementara)
var upgrade_rect := Rect2(320, 60, 640, 390)
var guard_nodes := [null, null, null]
var guard_respawn := [0.0, 0.0, 0.0]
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
var slot_char := ["", "", ""]      # id karakter yang sekarang menjaga slot (bila hasil ganti POV)
var pov_cd := 0.0
var tower_respawn_t := 0.0
var potion_cd := {"hp": 0.0, "chakra": 0.0}
var boss_blend := 0.0          # 0 = peta biasa, 1 = peta bos
var boss = null
var boss_name := ""
var boss_timer := 0.0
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
	tower = TowerScript.new()
	tower.destroyed.connect(_on_tower_destroyed)
	add_child(tower)
	tower.apply_upgrades(true)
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
	_reset_boss_timer()
	sync_guards()
	banner_msg = "SELAMAT DATANG, %s" % Game.nick.to_upper()
	banner_t = 2.5


## Bos muncul di waktu acak, paling lama 2,5 menit setelah bos sebelumnya.
func _reset_boss_timer() -> void:
	boss_timer = randf_range(30.0, 150.0)   # bos muncul tiap 30-150 detik (tidak ada lagi jeda sampai 10 menit)


func _process(delta: float) -> void:
	banner_t = maxf(0.0, banner_t - delta)
	_auto_potions(delta)
	pov_cd = maxf(0.0, pov_cd - delta)
	if Input.is_action_just_pressed("swap"):
		cycle_control()
	if tower_respawn_t > 0.0 and tower != null:
		tower_respawn_t -= delta
		if tower_respawn_t <= 0.0:
			tower.rebuild()
			banner_msg = "TOWER DIBANGUN ULANG"
			banner_t = 2.5
	if respawn_t > 0.0 and not game_over:
		respawn_t -= delta
		if respawn_t <= 0.0 and player != null and is_instance_valid(player):
			player.position = Vector2(tower.position.x - 150.0, 650.0)
			player.ground_y = 650.0
			player.revive()
	var boss_alive: bool = boss != null and is_instance_valid(boss) and not boss.is_dead()
	var target_blend: float = 1.0 if boss_alive else 0.0
	if boss_blend != target_blend:
		boss_blend = move_toward(boss_blend, target_blend, delta * 0.8)
		queue_redraw()   # peta hanya digambar ulang bila diminta
	if tower != null and not tower.is_dead():
		tower.burning = boss_alive and not game_over
		if tower.burning:
			tower.take_damage(tower.max_hp * BOSS_BURN * delta)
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
	# musuh muncul terus-menerus (tanpa wave), jumlah di lapangan dibatasi
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = randf_range(1.5, 3.5)
		if _alive_monsters() < MAX_MONSTERS:
			var x := 1230.0 if randf() < 0.5 else 50.0
			_spawn_monster(Vector2(x, randf_range(LANE_MIN, LANE_MAX)))
	if boss != null and not is_instance_valid(boss):
		boss = null
	if boss == null and Game.level() >= BOSS_MIN_LEVEL:
		boss_timer -= delta
		if boss_timer <= 0.0:
			_spawn_boss()


func _input(e: InputEvent) -> void:
	if not game_over and not paused_menu and not upgrade_open and tower != null and not tower.is_dead():
		var tap := false
		if e is InputEventScreenTouch and e.pressed:
			tap = true
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
			tap = true
		if tap and Rect2(tower.position.x - 120.0, tower.position.y - 340.0, 240.0, 400.0).has_point(e.position):
			open_upgrade()
			return
	if game_over and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventKey and e.pressed)):
		get_tree().reload_current_scene()


func _spawn(team: int, pos: Vector2, is_player: bool, col: Color, acc: Color):
	var f = FighterScript.new()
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
		f.objective = tower
	add_child(f)
	f.died.connect(_on_died)
	return f


func open_upgrade() -> void:
	open_menu("tower")


## Buka menu: tower (upgrade + penjaga), shop (trade + potion), profile (ninja + upgrade), border (bingkai), gacha.
## Skrip menu dimuat saat dibuka (bukan preload) agar galat di satu menu tidak merusak seluruh mode.
func _menu_script(sname: String) -> Script:
	return load("res://modes/tower/%s.gd" % sname) as Script


func open_menu(mode: String) -> void:
	dbg = "menu %s: buka=%s over=%s jeda=%s" % [mode, str(upgrade_open), str(game_over), str(paused_menu)]
	if upgrade_open or game_over or paused_menu:
		return
	var sid: String = "tower_menu" if mode == "tower" else ("profile_menu" if mode == "profile" else ("gacha_menu" if mode == "gacha" else "upgrade_panel"))
	if _menu_script(sid) == null:
		dbg += " | SKRIP GAGAL DIMUAT"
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
	elif mode == "gacha":
		upgrade_panel = _menu_script("gacha_menu").new()
		upgrade_rect = Rect2(0, 0, 1280, 720)
	else:
		upgrade_panel = _menu_script("upgrade_panel").new()
		upgrade_panel.mode = mode
		upgrade_rect = Rect2(320, 60, 640, 390)
	upgrade_panel.tower = tower
	upgrade_panel.closed.connect(close_upgrade)
	upgrade_panel.guards_changed.connect(_on_guards_changed)
	if upgrade_panel.has_signal("ninja_changed"):
		upgrade_panel.ninja_changed.connect(refresh_char_mods)
	panel_layer.add_child(upgrade_panel)
	dbg += " | panel dibuat"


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


## Pasang upgrade karakter (HP/ATK/chakra) dan aura bintang maksimal.
func _apply_char_mods(f, id: String) -> void:
	f.up_hp = Game.char_up_mult(id, "hp")
	f.up_atk = Game.char_up_mult(id, "atk")
	f.max_energy = 100.0 * Game.char_up_mult(id, "ch")
	f.energy = minf(f.energy, f.max_energy)
	f.aura_on = Game.star_of(id) >= Game.STAR_MAX


## Level ninja berubah (dibeli di menu): pasang ulang pengali HP/ATK/chakra pada pahlawan dan penjaga.
func refresh_char_mods() -> void:
	if player != null and is_instance_valid(player):
		_apply_char_mods(player, _char_id_of(player))
		_apply_level(false)
	for g in guard_nodes:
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
func pov_node(i: int):
	if i < 0 or i > 2:
		return null
	var g = guard_nodes[i]
	if g != null and is_instance_valid(g):
		return g
	return null


## Pindah kendali ke penjaga di slot `i`.
func pov_to(i: int) -> void:
	var g = pov_node(i)
	if g == null or g.is_dead() or pov_cd > 0.0 or game_over or respawn_t > 0.0 or player == null or not is_instance_valid(player) or player.is_dead():
		return
	_swap_roles(i)


func has_guards() -> bool:
	for g in guard_nodes:
		if g != null and is_instance_valid(g):
			return true
	return false


func _char_id_of(f) -> String:
	return str(Game.chars()[f.char_idx].id)


## Ganti sudut pandang: kendali pindah ke penjaga berikutnya, karakter lama jadi penjaga di slot itu.
func cycle_control() -> void:
	if pov_cd > 0.0 or game_over or respawn_t > 0.0 or player == null or not is_instance_valid(player) or player.is_dead():
		return
	var start: int = 0
	for i in 3:
		if guard_nodes[i] != null and is_instance_valid(guard_nodes[i]) and guard_nodes[i].has_meta("pov_last"):
			start = i + 1
	for k in 3:
		var i: int = (start + k) % 3
		var g = guard_nodes[i]
		if g != null and is_instance_valid(g) and not g.is_dead():
			_swap_roles(i)
			return


func _swap_roles(i: int) -> void:
	var a = player
	var b = guard_nodes[i]
	if b == null or not is_instance_valid(b):
		return
	for n in guard_nodes:
		if n != null and is_instance_valid(n) and n.has_meta("pov_last"):
			n.remove_meta("pov_last")
	# pemain lama -> penjaga
	a.set_meta("base_hp", _base_hp)
	a.set_meta("pov_last", true)
	a.is_player = false
	a.no_regen = false
	a.auto_attack = false
	a.guard_tower = tower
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
	slot_char[i] = _char_id_of(a)
	guard_nodes[i] = a
	player = b
	Game.char_id = _char_id_of(b)
	pov_cd = 1.0
	banner_msg = "KENDALI: %s" % str(Game.chars()[b.char_idx].name).to_upper()
	banner_t = 1.5
	_apply_level(false)


func _swap_back() -> void:
	if player == null or not is_instance_valid(player) or _char_id_of(player) == hero_id:
		return
	for i in 3:
		if str(slot_char[i]) == hero_id and guard_nodes[i] != null and is_instance_valid(guard_nodes[i]):
			_swap_roles(i)
			return


func _spawn_guard(i: int, ci: int) -> void:
	var g = _spawn(0, Vector2(tower.position.x + (-190.0 if i != 1 else 190.0), 640.0), false, Color("3b6ea5"), Color("4cc9f0"))
	g.set_team([ci])
	g.guard_tower = tower
	g.guard_slot = i
	g.set_meta("base_hp", g.max_hp)
	_apply_char_mods(g, str(Game.chars()[ci].id))
	g.max_hp = g.max_hp * g.up_hp
	g.ai_mult = 1.3
	g.dmg_mult = g.up_atk
	g.hp = g.max_hp
	guard_nodes[i] = g


## ATK monster mengikuti level monster itu sendiri (acak 1 .. level pemain).
func _monster_dmg(mlv: int = 1) -> float:
	return 0.7 * (1.0 + MONSTER_ATK_PER_LEVEL * float(mlv))


func _spawn_monster(pos: Vector2):
	var f = _spawn(1, pos, false, Color("a23b3b"), Color("dddddd"))
	var c: Dictionary = monster_entries[randi() % monster_entries.size()]
	Game.apply_entry(f, c)
	var mlv: int = randi_range(1, maxi(1, Game.level()))   # level acak: 1 sampai level akun
	f.set_meta("mlv", mlv)
	f.level_tag = mlv
	f.max_hp = 45.0 * (1.0 + 0.05 * float(mlv - 1))
	f.hp = f.max_hp
	f.speed = randf_range(110.0, 160.0)
	f.dmg_mult = _monster_dmg(mlv)
	return f


func _spawn_boss() -> void:
	_reset_boss_timer()
	var e: Dictionary = Game.load_entry("boss", BOSS_JSON, BOSS_GD)
	var side := 1230.0 if randf() < 0.5 else 50.0
	var b = _spawn(1, Vector2(side, randf_range(LANE_MIN, LANE_MAX)), false, e.color, e.accent)
	Game.apply_entry(b, e)
	b.max_hp = BOSS_HP_BASE * (1.0 + 0.06 * float(Game.level()))
	b.hp = b.max_hp
	b.dmg_mult = 0.8
	b.ai_mult = 1.2
	b.set_meta("boss", true)
	var aura = BossAuraScript.new()
	aura.boss = b
	aura.z_index = -1
	b.add_child(aura)
	boss = b
	boss_name = str(e.name)
	banner_msg = "BOS %s MUNCUL!" % boss_name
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


func _alive_monsters() -> int:
	var n := 0
	for f in get_tree().get_nodes_in_group("fighters"):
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
		var c = CoinScript.new()
		c.kind = kind
		c.amount = amount
		c.picker = player
		c.ground_y = f.ground_y
		c.position = f.position + Vector2(0, -40)
		add_child(c)


func _on_tower_destroyed() -> void:
	if tower_respawn_t <= 0.0:
		tower_respawn_t = TOWER_REBUILD_TIME
		banner_msg = "TOWER HANCUR! DIBANGUN ULANG %d DETIK" % int(TOWER_REBUILD_TIME)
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
	if is_boss:
		banner_msg = "BOS %s TUMBANG!" % boss_name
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


func _draw() -> void:
	if map_tex != null:
		# gambar peta menutupi layar 1280x720 (dipotong sedikit di kiri-kanan)
		var h := 720.0
		var w := map_tex.get_size().x * h / map_tex.get_size().y
		draw_texture_rect(map_tex, Rect2((1280.0 - w) * 0.5, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, 1280, 720), Color("3d2c2e"))
	if map_boss_tex != null and boss_blend > 0.0:
		# ukuran & posisi sama dengan peta biasa (tinggi 720, lebar 1440, dipotong kiri-kanan)
		draw_texture_rect_region(map_boss_tex, Rect2(-80, 0, 1440, 720), Rect2(0, 45, 1440, 720), Color(1, 1, 1, boss_blend))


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
	for k in potion_cd:
		potion_cd[k] = maxf(0.0, float(potion_cd[k]) - delta)
	if game_over or player == null or not is_instance_valid(player) or player.is_dead():
		return
	if float(potion_cd["hp"]) <= 0.0 and player.hp / maxf(player.max_hp, 1.0) < POTION_HP_BELOW and Game.use_potion("hp"):
		player.hp = minf(player.max_hp, player.hp + player.max_hp * POTION_HP_FRAC)
		potion_cd["hp"] = 2.0
		_potion_text("+HP", Color("ff6b7a"))
	if float(potion_cd["chakra"]) <= 0.0 and player.energy / maxf(player.max_energy, 1.0) < POTION_CH_BELOW and Game.use_potion("chakra"):
		player.energy = minf(player.max_energy, player.energy + player.max_energy * POTION_CH_FRAC)
		potion_cd["chakra"] = 2.0
		_potion_text("+CHAKRA", Color("6ec6ff"))


func _potion_text(msg: String, col: Color) -> void:
	var lab := Label.new()
	lab.text = msg
	lab.add_theme_font_size_override("font_size", 24)
	lab.add_theme_color_override("font_color", col)
	lab.add_theme_constant_override("outline_size", 6)
	lab.add_theme_color_override("font_outline_color", Color.BLACK)
	lab.position = player.position + Vector2(-40.0 + (30.0 if msg == "+CHAKRA" else 0.0), -190.0)
	lab.z_index = 30
	add_child(lab)
	var tw := lab.create_tween()
	tw.tween_property(lab, "position:y", lab.position.y - 50.0, 0.9)
	tw.tween_callback(lab.queue_free)
